use std::collections::{BTreeMap, BTreeSet};

use serde::{Deserialize, Serialize};

use crate::{Keepsake, Memory, Rating, ScheduleError, Scheduler, Skill};

/// One answered exercise. Events are never edited or removed.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Event {
    /// Globally unique, so two devices can merge logs without losing progress.
    pub id: String,
    pub item: String,
    /// Fractional days since the Unix epoch on the learner's own clock, so that a day ends at
    /// their midnight.
    pub at_day: f64,
    pub correct: bool,
    pub helped: bool,
    /// Absent in logs written before the character had skills.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub skill: Option<Skill>,
}

#[derive(Debug, Clone, Default, PartialEq, Serialize, Deserialize)]
pub struct EventLog {
    events: Vec<Event>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    keepsakes: Vec<Keepsake>,
}

#[derive(Debug, Clone, Copy, PartialEq)]
pub struct ItemProgress {
    pub memory: Memory,
    pub first_day: f64,
    pub last_day: f64,
    pub due_day: f64,
    pub reviews: u32,
}

pub type State = BTreeMap<String, ItemProgress>;

impl EventLog {
    pub fn push(&mut self, event: Event) {
        self.events.push(event);
    }

    pub fn events(&self) -> &[Event] {
        &self.events
    }

    pub fn keepsakes(&self) -> &[Keepsake] {
        &self.keepsakes
    }

    pub(crate) fn keep(&mut self, keepsake: Keepsake) {
        self.keepsakes.push(keepsake);
    }

    /// Adds an answer and brings `state` up to date without replaying years of history. Items do
    /// not influence each other, so only a late or simultaneous answer needs the full replay.
    pub fn record(
        &mut self,
        event: Event,
        state: &mut State,
        scheduler: &impl Scheduler,
    ) -> Result<(), ScheduleError> {
        let newest = state
            .get(&event.item)
            .is_none_or(|p| p.last_day < event.at_day);
        if newest {
            apply(state, &event, scheduler)?;
            self.push(event);
        } else {
            self.push(event);
            *state = self.replay(scheduler)?;
        }
        Ok(())
    }

    /// Union of both logs. Duplicated ids are kept once, and so is a thing that both devices own.
    pub fn merge(&mut self, other: Self) {
        let known: BTreeSet<String> = self.events.iter().map(|e| e.id.clone()).collect();
        self.events
            .extend(other.events.into_iter().filter(|e| !known.contains(&e.id)));
        for keepsake in other.keepsakes {
            if !self.owns(&keepsake.id) {
                self.keep(keepsake);
            }
        }
    }

    /// Rebuilds the state from scratch. The result does not depend on insertion order.
    pub fn replay(&self, scheduler: &impl Scheduler) -> Result<State, ScheduleError> {
        let mut ordered: Vec<&Event> = self.events.iter().collect();
        ordered.sort_by(|a, b| a.at_day.total_cmp(&b.at_day).then_with(|| a.id.cmp(&b.id)));
        ordered.dedup_by(|a, b| a.id == b.id);
        let mut state = State::new();
        for event in ordered {
            apply(&mut state, event, scheduler)?;
        }
        Ok(state)
    }
}

/// Applies one event that is not older than anything already in `state`.
pub(crate) fn apply(
    state: &mut State,
    event: &Event,
    scheduler: &impl Scheduler,
) -> Result<(), ScheduleError> {
    let previous = state.get(&event.item).copied();
    let elapsed = previous.map_or(0.0, |p| (event.at_day - p.last_day).max(0.0)) as f32;
    let rating = Rating::from_answer(event.correct, event.helped);
    let review = scheduler.review(previous.map(|p| p.memory), elapsed, rating)?;
    state.insert(
        event.item.clone(),
        ItemProgress {
            memory: review.memory,
            first_day: previous.map_or(event.at_day, |p| p.first_day),
            last_day: event.at_day,
            due_day: event.at_day + f64::from(review.interval_days),
            reviews: previous.map_or(0, |p| p.reviews) + 1,
        },
    );
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::FsrsScheduler;

    fn event(id: &str, item: &str, at_day: f64, correct: bool) -> Event {
        Event {
            id: id.into(),
            item: item.into(),
            at_day,
            correct,
            helped: false,
            skill: None,
        }
    }

    #[test]
    fn replay_ignores_insertion_order() {
        let s = FsrsScheduler::new(0.9).unwrap();
        let events = [
            event("a", "x", 1.0, true),
            event("b", "x", 4.0, false),
            event("c", "y", 4.0, true),
            event("d", "x", 6.0, true),
        ];
        let forward = EventLog {
            events: events.to_vec(),
            ..EventLog::default()
        };
        let backward = EventLog {
            events: events.iter().rev().cloned().collect(),
            ..EventLog::default()
        };
        assert_eq!(forward.replay(&s).unwrap(), backward.replay(&s).unwrap());
    }

    #[test]
    fn recording_gives_the_same_state_as_a_replay() {
        let s = FsrsScheduler::new(0.9).unwrap();
        let (mut log, mut state) = (EventLog::default(), State::new());
        let answers = [
            ("a", "x", 1.0, true),
            ("b", "y", 1.0, false),
            ("d", "x", 4.0, true),
            ("c", "x", 4.0, false), // same moment
            ("e", "y", 0.5, true),  // the clock was set back
            ("f", "x", 9.0, true),
        ];
        for (id, item, day, correct) in answers {
            log.record(event(id, item, day, correct), &mut state, &s)
                .unwrap();
            assert_eq!(state, log.replay(&s).unwrap(), "after {id}");
        }
        assert_eq!(log.events().len(), 6);
    }

    #[test]
    fn two_devices_keep_each_others_progress() {
        let s = FsrsScheduler::new(0.9).unwrap();
        let shared = event("a", "x", 1.0, true);
        let phone = EventLog {
            events: vec![shared.clone(), event("p", "x", 3.0, true)],
            ..EventLog::default()
        };
        let laptop = EventLog {
            events: vec![shared, event("l", "y", 2.0, true)],
            ..EventLog::default()
        };
        let (mut one, mut two) = (phone.clone(), laptop.clone());
        one.merge(laptop);
        two.merge(phone);
        assert_eq!(one.events().len(), 3);
        assert_eq!(one.replay(&s).unwrap(), two.replay(&s).unwrap());
        assert_eq!(one.replay(&s).unwrap().len(), 2);
    }
}
