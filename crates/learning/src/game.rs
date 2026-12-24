//! The game around the lessons. It never changes what is taught or when it is repeated.

use std::collections::BTreeSet;

use serde::{Deserialize, Serialize};
use thiserror::Error;

use crate::EventLog;

/// What can be bought, with its price in coins. HYPOTHESIS: a small collection keeps people coming
/// back without pushing them to hurry.
pub const SHOP: [(&str, u32); 16] = [
    ("french-scarf", 3),
    ("french-praline", 8),
    ("english-globe", 3),
    ("english-cap", 8),
    ("german-bear", 3),
    ("german-mug", 8),
    ("arabic-cup", 3),
    ("arabic-box", 8),
    ("mandarin-fan", 3),
    ("mandarin-lantern", 8),
    ("woman-kebaya", 12),
    ("woman-coat", 16),
    ("woman-songket", 20),
    ("man-beskap", 12),
    ("man-coat", 16),
    ("man-songket", 20),
];

/// Something the learner bought or found. The price is kept, so that a new price list never
/// changes an old balance.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Keepsake {
    pub id: String,
    pub price: u32,
    pub at_day: f64,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Error)]
pub enum ShopError {
    #[error("not for sale")]
    Unknown,
    #[error("already owned")]
    Owned,
    #[error("not enough coins")]
    Coins,
}

impl EventLog {
    /// One coin a day for everything that was answered from memory alone. Nothing else earns coins,
    /// and asking for the same thing again on one day earns nothing more.
    pub fn coins(&self) -> u32 {
        let own = self.events().iter().filter(|e| e.correct && !e.helped);
        let earned: BTreeSet<(&str, i64)> = own
            .map(|e| (e.item.as_str(), e.at_day.floor() as i64))
            .collect();
        let earned = earned.len();
        let spent: u32 = self.keepsakes().iter().map(|k| k.price).sum();
        // Two devices can spend the same coins before they meet.
        u32::try_from(earned)
            .unwrap_or(u32::MAX)
            .saturating_sub(spent)
    }

    pub fn owns(&self, id: &str) -> bool {
        self.keepsakes().iter().any(|k| k.id == id)
    }

    pub fn buy(&mut self, id: &str, at_day: f64) -> Result<(), ShopError> {
        let (_, price) = SHOP
            .iter()
            .find(|(name, _)| *name == id)
            .ok_or(ShopError::Unknown)?;
        if self.owns(id) {
            return Err(ShopError::Owned);
        }
        if self.coins() < *price {
            return Err(ShopError::Coins);
        }
        self.keep(Keepsake {
            id: id.into(),
            price: *price,
            at_day,
        });
        Ok(())
    }

    /// Remembers a secret of a city. It is worth reading, not worth coins.
    pub fn find(&mut self, id: &str, at_day: f64) {
        if !self.owns(id) {
            self.keep(Keepsake {
                id: id.into(),
                price: 0,
                at_day,
            });
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::Event;

    fn log(answers: &[(bool, bool)]) -> EventLog {
        let mut log = EventLog::default();
        for (n, (correct, helped)) in answers.iter().enumerate() {
            log.push(Event {
                id: format!("{n}"),
                item: format!("x/{n}"),
                at_day: 1.0,
                correct: *correct,
                helped: *helped,
                skill: None,
            });
        }
        log
    }

    #[test]
    fn only_unaided_answers_earn_coins() {
        assert_eq!(
            log(&[(true, false), (true, true), (false, false), (true, false)]).coins(),
            2
        );
    }

    #[test]
    fn repeating_one_thing_all_day_earns_one_coin() {
        let mut log = EventLog::default();
        for (n, at_day) in [1.1, 1.5, 1.9, 2.0].into_iter().enumerate() {
            log.push(Event {
                id: format!("{n}"),
                item: "x/order-coffee".into(),
                at_day,
                correct: true,
                helped: false,
                skill: None,
            });
        }
        assert_eq!(log.coins(), 2);
    }

    #[test]
    fn buying_costs_coins_once() {
        let mut log = log(&[(true, false); 4]);
        assert_eq!(log.buy("moon", 2.0), Err(ShopError::Unknown));
        assert_eq!(log.buy("french-praline", 2.0), Err(ShopError::Coins));
        assert_eq!(log.buy("french-scarf", 2.0), Ok(()));
        assert_eq!(log.coins(), 1);
        assert_eq!(log.buy("french-scarf", 3.0), Err(ShopError::Owned));
        assert_eq!(log.coins(), 1);
    }

    #[test]
    fn a_secret_is_found_once_and_is_free() {
        let mut log = log(&[(true, false)]);
        log.find("lyon/guignol", 2.0);
        log.find("lyon/guignol", 5.0);
        assert_eq!(log.keepsakes().len(), 1);
        assert_eq!(log.coins(), 1);
    }

    #[test]
    fn devices_share_keepsakes_and_never_owe_coins() {
        let shared = log(&[(true, false); 4]);
        let (mut phone, mut laptop) = (shared.clone(), shared);
        phone.buy("french-scarf", 2.0).unwrap();
        laptop.buy("french-scarf", 3.0).unwrap();
        phone.merge(laptop);
        assert_eq!((phone.keepsakes().len(), phone.coins()), (1, 1));
        let mut other = log(&[(true, false); 4]);
        other.buy("german-bear", 2.0).unwrap();
        phone.merge(other);
        assert_eq!((phone.keepsakes().len(), phone.coins()), (2, 0));
    }

    #[test]
    fn an_old_log_without_keepsakes_still_opens() {
        let log: EventLog = serde_json::from_str(r#"{"events":[]}"#).unwrap();
        assert!(log.keepsakes().is_empty());
        assert_eq!(serde_json::to_string(&log).unwrap(), r#"{"events":[]}"#);
    }

    #[test]
    fn everything_for_sale_has_its_own_name_and_price() {
        let names: std::collections::BTreeMap<_, _> = SHOP.into_iter().collect();
        assert_eq!(names.len(), SHOP.len());
        assert!(names.values().all(|price| *price > 0));
    }
}
