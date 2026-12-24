//! What the character in the game can do. Everything here follows from answers in the log, so
//! nothing rises by walking around or by buying things.

use std::collections::{BTreeMap, BTreeSet};

use content::{Card, Kind, Quest, QuestKind, Unit};
use serde::{Deserialize, Serialize};

use crate::{EventLog, Screen, State, key, session};

/// Skill that an answer shows. Speaking and writing are estimates and decide nothing.
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Skill {
    Listening,
    Speaking,
    Reading,
    Writing,
    Culture,
}

impl Skill {
    const ALL: [Self; 5] = [
        Self::Listening,
        Self::Speaking,
        Self::Reading,
        Self::Writing,
        Self::Culture,
    ];

    /// `said` is true when the learner answered with their voice.
    pub fn shown_by(screen: &Screen, units: &[Unit], said: bool) -> Option<Self> {
        Some(match screen {
            Screen::Meet { .. } | Screen::Note { .. } => return None,
            _ if said => Self::Speaking,
            Screen::Listen { .. } | Screen::Order { .. } => Self::Listening,
            Screen::Recall { .. } | Screen::Dialog { .. } | Screen::Talk { .. } => Self::Reading,
            Screen::Story { .. } => Self::Culture,
            Screen::Exercise { unit, exercise, .. } => {
                let unit = units.iter().find(|u| u.id == *unit)?;
                match unit.exercises.iter().find(|e| e.id == *exercise)?.kind {
                    Kind::Choose => Self::Reading,
                    Kind::Order | Kind::Type => Self::Writing,
                }
            }
        })
    }
}

/// HYPOTHESIS: one level for every so many things proven, whichever skill they belong to.
const PROOFS_PER_LEVEL: usize = 6;

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct Hero {
    pub level: usize,
    /// Proofs since the last level, and how many a level needs.
    pub step: usize,
    pub steps: usize,
    /// Different things done from memory alone, for each skill.
    pub skills: BTreeMap<Skill, usize>,
    /// Different dictionary words in the sentences that were answered from memory alone.
    pub words: usize,
}

/// HYPOTHESIS: conversations and work follow what the learner managed lately. The duel does not.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Ease {
    /// Slow speech, and the text is there from the start.
    Gentle,
    Steady,
    /// Natural speed, and listening comes before reading.
    Bold,
}

const RECENT: usize = 12;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum QuestState {
    Closed,
    Open,
    Done,
}

impl EventLog {
    /// Names of everything in `unit` that was ever answered from memory alone.
    pub fn mastered(&self, unit: &str) -> BTreeSet<&str> {
        self.events()
            .iter()
            .filter(|e| e.correct && !e.helped)
            .filter_map(|e| e.item.strip_prefix(unit)?.strip_prefix('/'))
            .collect()
    }

    pub fn hero(&self, units: &[Unit]) -> Hero {
        let mut proven: BTreeSet<(Skill, &str)> = BTreeSet::new();
        let mut words = BTreeSet::new();
        for unit in units {
            let mastered = self.mastered(&unit.id);
            let known = unit
                .items
                .iter()
                .filter(|i| mastered.contains(i.id.as_str()));
            words.extend(known.flat_map(|i| &i.words));
            let own = self
                .events()
                .iter()
                .filter(|e| e.correct && !e.helped && e.item.starts_with(&unit.id));
            proven.extend(own.filter_map(|e| Some((e.skill?, e.item.as_str()))));
        }
        let skills: BTreeMap<_, _> = Skill::ALL
            .into_iter()
            .map(|s| (s, proven.iter().filter(|p| p.0 == s).count()))
            .collect();
        Hero {
            level: 1 + proven.len() / PROOFS_PER_LEVEL,
            step: proven.len() % PROOFS_PER_LEVEL,
            steps: PROOFS_PER_LEVEL,
            skills,
            words: words.len(),
        }
    }

    pub fn ease(&self, units: &[Unit]) -> Ease {
        let ours = |item: &str| {
            units
                .iter()
                .any(|u| item.split_once('/').is_some_and(|(unit, _)| unit == u.id))
        };
        let recent = self.events().iter().rev().filter(|e| ours(&e.item));
        let (mut all, mut alone) = (0, 0);
        for event in recent.take(RECENT) {
            all += 1;
            alone += usize::from(event.correct && !event.helped);
        }
        match (all, alone) {
            (4.., _) if alone * 2 <= all => Ease::Gentle,
            (8.., _) if alone * 100 >= all * 85 => Ease::Bold,
            _ => Ease::Steady,
        }
    }

    /// Cards of the unit that the learner has earned.
    pub fn cards<'a>(&self, unit: &'a Unit) -> Vec<&'a Card> {
        let mastered = self.mastered(&unit.id);
        unit.cards
            .iter()
            .filter(|c| c.from.iter().any(|f| mastered.contains(f.as_str())))
            .collect()
    }

    /// Every quest of the unit's chapter.
    pub fn chapter(&self, unit: &Unit, state: &State) -> Vec<(String, QuestState)> {
        let mut done: BTreeSet<&str> = BTreeSet::new();
        let mut chapter = Vec::new();
        for quest in &unit.quests {
            let now = if self.finished(unit, quest, state) {
                done.insert(&quest.id);
                QuestState::Done
            } else if quest.needs.iter().all(|n| done.contains(n.as_str())) {
                QuestState::Open
            } else {
                QuestState::Closed
            };
            chapter.push((quest.id.clone(), now));
        }
        chapter
    }

    fn finished(&self, unit: &Unit, quest: &Quest, state: &State) -> bool {
        let did = |name: &str| state.contains_key(&key(&unit.id, name));
        match quest.kind {
            QuestKind::Lesson => session::part_done(unit, quest.part, state),
            QuestKind::Talk => did(&format!("talk-{}", quest.target)),
            QuestKind::Shift => {
                let orders = unit.job.iter().flat_map(|j| &j.orders);
                let served = orders.filter(|o| did(&format!("order-{}", o.id))).count();
                served >= session::ORDERS_PER_SHIFT
            }
            QuestKind::Duel => {
                let name = key(&unit.id, session::DUEL);
                self.events().iter().any(|e| e.item == name && e.correct)
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::Event;

    fn french() -> Vec<Unit> {
        let source = include_str!("../../../content/a1-01/french.toml");
        vec![Unit::parse(source).expect("valid unit")]
    }

    fn event(n: usize, item: &str, skill: Skill, correct: bool, helped: bool) -> Event {
        Event {
            id: n.to_string(),
            item: format!("fr-a1-01/{item}"),
            at_day: n as f64,
            correct,
            helped,
            skill: Some(skill),
        }
    }

    #[test]
    fn a_hero_only_grows_by_doing_new_things_alone() {
        let units = french();
        let mut log = EventLog::default();
        log.push(event(1, "bonjour", Skill::Reading, true, false));
        log.push(event(2, "bonjour", Skill::Reading, true, false));
        log.push(event(3, "au-revoir", Skill::Writing, true, true));
        log.push(event(4, "tu-viens-dou", Skill::Reading, false, true));
        let hero = log.hero(&units);
        assert_eq!((hero.level, hero.step, hero.words), (1, 1, 1));
        // The same sentence by ear is another ability.
        log.push(event(5, "bonjour", Skill::Listening, true, false));
        assert_eq!(log.hero(&units).step, 2);
        log.find("lyon/guignol", 6.0);
        assert_eq!(log.hero(&units).step, 2, "finding things proves nothing");
        for n in 0..4 {
            log.push(event(
                10 + n,
                &format!("order-{n}"),
                Skill::Listening,
                true,
                false,
            ));
        }
        let hero = log.hero(&units);
        assert_eq!((hero.level, hero.step), (2, 0));
        assert_eq!(hero.skills[&Skill::Listening], 5);
        assert_eq!(hero.skills[&Skill::Speaking], 0);
    }

    #[test]
    fn help_follows_the_last_answers() {
        let units = french();
        let mut log = EventLog::default();
        assert_eq!(log.ease(&units), Ease::Steady);
        for n in 0..4 {
            log.push(event(n, "bonjour", Skill::Reading, false, true));
        }
        assert_eq!(log.ease(&units), Ease::Gentle);
        for n in 4..16 {
            log.push(event(n, "bonjour", Skill::Reading, true, false));
        }
        assert_eq!(log.ease(&units), Ease::Bold);
        assert_eq!(log.ease(&[]), Ease::Steady, "other languages do not count");
    }

    #[test]
    fn a_card_is_earned_by_using_its_phrase_alone() {
        let units = french();
        let mut log = EventLog::default();
        log.push(event(1, "talk-bread", Skill::Reading, true, true));
        assert!(log.cards(&units[0]).is_empty());
        log.push(event(2, "talk-bread", Skill::Reading, true, false));
        let cards: Vec<_> = log.cards(&units[0]).iter().map(|c| c.id.as_str()).collect();
        assert_eq!(cards, ["bonjour", "svp"]);
    }
}
