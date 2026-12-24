//! The learner, the lessons and at most one running session, for whatever shows them.

use std::collections::BTreeSet;

use content::{Language, Match, Unit, compare};
use serde::Serialize;
use thiserror::Error;

use crate::{
    Attempt, Course, DUEL, Duel, Ease, Event, EventLog, FsrsScheduler, HAND, Hero, QuestState,
    ScheduleError, Screen, Session, ShopError, Skill, State, Step, Stop, Strength, Today, key,
};

const TARGET_RETENTION: f32 = 0.9;

#[derive(Debug, Error)]
pub enum LearnerError {
    #[error("the saved progress cannot be read: {0}")]
    Log(#[from] serde_json::Error),
    #[error(transparent)]
    Schedule(#[from] ScheduleError),
}

/// One exercise. Decides which help comes next; the game only shows it.
#[derive(Debug, Clone, Default)]
pub struct Exercise {
    accepted: Vec<String>,
    attempt: Attempt,
    marks_missing: bool,
}

impl Exercise {
    pub fn new(accepted: Vec<String>) -> Self {
        Self {
            accepted,
            ..Self::default()
        }
    }

    pub fn answer(&mut self, typed: &str) -> Step {
        let result = compare(typed, &self.accepted);
        self.marks_missing = result == Match::Marks;
        self.attempt.answer(result != Match::Wrong)
    }

    /// The same for a choice between ids.
    pub fn choose(&mut self, id: &str) -> Step {
        self.attempt.answer(self.accepted.iter().any(|a| a == id))
    }

    pub fn help(&mut self) -> Step {
        self.attempt.help()
    }

    pub fn correct(&self) -> bool {
        self.attempt.correct()
    }

    pub fn helped(&self) -> bool {
        self.attempt.helped()
    }

    pub fn marks_missing(&self) -> bool {
        self.marks_missing
    }
}

#[derive(Debug, Clone, PartialEq, Serialize)]
pub struct Known {
    pub unit: String,
    pub item: String,
    pub strength: Strength,
    /// Whole days until the next review; zero when it is due.
    pub due_in: f64,
}

/// What a session is made of.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Plan<'a> {
    Lesson,
    Review,
    /// A few reviews, met while walking.
    Glint,
    Talk(&'a str),
    /// Work in the unit with this id.
    Shift(&'a str),
}

pub struct Learner {
    units: Vec<Unit>,
    audible: BTreeSet<String>,
    log: EventLog,
    state: State,
    scheduler: FsrsScheduler,
    session: Option<Session>,
    /// The running duel and the unit it belongs to.
    duel: Option<(String, Duel)>,
}

impl Learner {
    /// `saved` is the text from `export`, or empty for a new learner. `audible` names the lines
    /// that have a recording.
    pub fn new(
        saved: &str,
        units: Vec<Unit>,
        audible: BTreeSet<String>,
    ) -> Result<Self, LearnerError> {
        let scheduler = FsrsScheduler::new(TARGET_RETENTION)?;
        let log = read(saved)?;
        Ok(Self {
            units,
            audible,
            state: log.replay(&scheduler)?,
            log,
            scheduler,
            session: None,
            duel: None,
        })
    }

    pub fn units(&self) -> &[Unit] {
        &self.units
    }

    fn with_course<T>(&self, language: Language, now: f64, run: impl FnOnce(Course) -> T) -> T {
        let of_language = self.units.iter().filter(|u| u.language == language);
        let units: Vec<Unit> = of_language.cloned().collect();
        run(Course {
            units: &units,
            audible: &self.audible,
            seed: now as u64,
        })
    }

    pub fn today(&self, language: Language, now: f64) -> Today {
        self.with_course(language, now, |c| {
            c.today(&self.state, now, &self.scheduler)
        })
    }

    /// Returns false when there is nothing to do.
    pub fn start(&mut self, language: Language, plan: Plan, now: f64) -> bool {
        self.session = self.with_course(language, now, |c| match plan {
            Plan::Lesson => c.lesson(&self.state),
            Plan::Review => Some(c.review(&self.state, now, &self.scheduler)),
            Plan::Glint => Some(c.glint(&self.state, now, &self.scheduler)),
            Plan::Talk(talk) => c.talk(talk),
            Plan::Shift(unit) => c.shift(unit, &self.state),
        });
        self.screen().is_some()
    }

    pub fn screen(&self) -> Option<&Screen> {
        self.session.as_ref().and_then(Session::current)
    }

    /// Screens done and in all.
    pub fn position(&self) -> (usize, usize) {
        self.session.as_ref().map_or((0, 0), Session::position)
    }

    /// Leaves the current screen. The answer is logged when it says something about memory.
    /// `id` must be unique across devices. `said` tells whether the learner used their voice.
    pub fn finish(
        &mut self,
        id: String,
        now: f64,
        correct: bool,
        helped: bool,
        said: bool,
    ) -> Result<(), LearnerError> {
        let Some(session) = &mut self.session else {
            return Ok(());
        };
        let item = session.current().and_then(Screen::key);
        let shows = |s: &Screen| Skill::shown_by(s, &self.units, said);
        let skill = session.current().and_then(shows);
        let counts = session.counts();
        session.advance(correct);
        if let (true, Some(item)) = (counts, item) {
            let event = Event {
                id,
                item,
                at_day: now,
                correct,
                helped,
                skill,
            };
            self.log.record(event, &mut self.state, &self.scheduler)?;
        }
        Ok(())
    }

    fn unit(&self, id: &str) -> Option<&Unit> {
        self.units.iter().find(|u| u.id == id)
    }

    fn of_language(&self, language: Language) -> Vec<Unit> {
        let own = self.units.iter().filter(|u| u.language == language);
        own.cloned().collect()
    }

    /// Starts the unit's duel with up to four earned cards. Returns false when there is none.
    pub fn challenge(&mut self, unit: &str, hand: &[String], now: f64) -> bool {
        let Some(source) = self.unit(unit) else {
            return false;
        };
        let Some(duel) = source.duel.clone() else {
            return false;
        };
        let earned = self.log.cards(source);
        let hand = hand
            .iter()
            .filter_map(|id| earned.iter().find(|c| c.id == *id));
        let hand: Vec<_> = hand.take(HAND).map(|c| (c.id.clone(), c.moment)).collect();
        // Every attempt shows the replies in another order.
        let seed = (now * 1440.0) as usize;
        self.duel = Some((unit.to_owned(), Duel::new(duel, hand, seed)));
        true
    }

    pub fn duel(&self) -> Option<&Duel> {
        self.duel.as_ref().map(|(_, d)| d)
    }

    pub fn duel_mut(&mut self) -> Option<&mut Duel> {
        self.duel.as_mut().map(|(_, d)| d)
    }

    /// Goes on to the next turn and logs the answer. The end of the duel is logged as well.
    pub fn duel_next(&mut self, id: String, now: f64, said: bool) -> Result<(), LearnerError> {
        let Some((unit, duel)) = &mut self.duel else {
            return Ok(());
        };
        let Some(turn) = duel.turn().map(|t| t.id.clone()) else {
            return Ok(());
        };
        let Some((correct, helped)) = duel.go_on() else {
            return Ok(());
        };
        let skill = Some(if said {
            Skill::Speaking
        } else {
            Skill::Reading
        });
        let end = Event {
            id: format!("{id}-end"),
            item: key(unit, DUEL),
            at_day: now,
            correct: duel.won(),
            helped: duel.helped(),
            skill,
        };
        let event = Event {
            id,
            item: key(unit, &format!("{DUEL}-{turn}")),
            at_day: now,
            correct,
            helped,
            skill,
        };
        let over = duel.over();
        self.log.record(event, &mut self.state, &self.scheduler)?;
        if over {
            self.log.record(end, &mut self.state, &self.scheduler)?;
        }
        Ok(())
    }

    pub fn hero(&self, language: Language) -> Hero {
        self.log.hero(&self.of_language(language))
    }

    pub fn ease(&self, language: Language) -> Ease {
        self.log.ease(&self.of_language(language))
    }

    /// Ids of the earned cards of a unit.
    pub fn cards(&self, unit: &str) -> Vec<String> {
        let cards = self.unit(unit).map(|u| self.log.cards(u));
        cards
            .unwrap_or_default()
            .iter()
            .map(|c| c.id.clone())
            .collect()
    }

    pub fn chapter(&self, unit: &str) -> Vec<(String, QuestState)> {
        self.unit(unit)
            .map(|u| self.log.chapter(u, &self.state))
            .unwrap_or_default()
    }

    /// Everything practised in one language, in teaching order.
    pub fn progress(&self, language: Language, now: f64) -> Vec<Known> {
        let units = self.units.iter().filter(|u| u.language == language);
        let items = units.flat_map(|u| u.items.iter().map(move |i| (&u.id, &i.id)));
        items
            .filter_map(|(unit, item)| {
                let progress = self.state.get(&key(unit, item))?;
                Some(Known {
                    unit: unit.clone(),
                    item: item.clone(),
                    strength: Strength::of(progress),
                    due_in: (progress.due_day.floor() - now.floor()).max(0.0),
                })
            })
            .collect()
    }

    /// Whether this was ever answered, by its name in the log, for example `fr-a1-01/talk-bike`.
    pub fn did(&self, name: &str) -> bool {
        self.state.contains_key(name)
    }

    pub fn journey(&self, language: Language) -> Vec<Stop> {
        self.with_course(language, 0.0, |c| c.journey(&self.state))
    }

    pub fn coins(&self) -> u32 {
        self.log.coins()
    }

    /// Everything bought or found, by name.
    pub fn keepsakes(&self) -> Vec<String> {
        self.log.keepsakes().iter().map(|k| k.id.clone()).collect()
    }

    pub fn buy(&mut self, id: &str, now: f64) -> Result<(), ShopError> {
        self.log.buy(id, now)
    }

    pub fn find(&mut self, id: &str, now: f64) {
        self.log.find(id, now);
    }

    pub fn export(&self) -> Result<String, LearnerError> {
        Ok(serde_json::to_string(&self.log)?)
    }

    /// Adds progress from another device. Nothing changes when the text is not a valid log.
    /// Returns how many answers were new.
    pub fn import(&mut self, saved: &str) -> Result<usize, LearnerError> {
        let before = self.log.events().len();
        let mut merged = self.log.clone();
        merged.merge(read(saved)?);
        self.state = merged.replay(&self.scheduler)?;
        self.log = merged;
        Ok(self.log.events().len() - before)
    }
}

fn read(saved: &str) -> Result<EventLog, LearnerError> {
    if saved.is_empty() {
        return Ok(EventLog::default());
    }
    Ok(serde_json::from_str(saved)?)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn learner(saved: &str) -> Learner {
        let source = include_str!("../../../content/a1-01/french.toml");
        let units = vec![Unit::parse(source).expect("valid unit")];
        Learner::new(saved, units, BTreeSet::new()).unwrap()
    }

    /// Answers everything that comes. Every sitting needs its own time, which names its answers.
    fn play(learner: &mut Learner, plan: Plan, now: f64) -> usize {
        assert!(learner.start(Language::French, plan, now));
        let mut screens = 0;
        while learner.screen().is_some() {
            let id = format!("{now}-{screens}");
            learner.finish(id, now, true, false, false).unwrap();
            screens += 1;
        }
        screens
    }

    #[test]
    fn progress_survives_saving() {
        let mut first = learner("");
        assert!(play(&mut first, Plan::Lesson, 1.0) > 5);
        assert!(first.coins() > 0);
        let again = learner(&first.export().unwrap());
        assert_eq!(again.coins(), first.coins());
        assert_eq!(
            again.progress(Language::French, 1.0),
            first.progress(Language::French, 1.0)
        );
        assert!(learner("").progress(Language::French, 1.0).is_empty());
    }

    #[test]
    fn a_broken_save_is_refused_and_changes_nothing() {
        let units = Vec::new();
        assert!(Learner::new("{broken", units, BTreeSet::new()).is_err());
        let mut learner = learner("");
        play(&mut learner, Plan::Lesson, 1.0);
        let coins = learner.coins();
        assert!(learner.import("{broken").is_err());
        assert_eq!(learner.coins(), coins);
        assert_eq!(learner.import(&learner.export().unwrap()).unwrap(), 0);
    }

    #[test]
    fn talks_and_shifts_are_logged_under_their_own_names() {
        let mut learner = learner("");
        assert!(!learner.start(Language::French, Plan::Talk("nobody"), 1.0));
        play(&mut learner, Plan::Talk("bike"), 1.0);
        assert!(learner.did("fr-a1-01/talk-bike"));
        assert_eq!(learner.coins(), 1);
        assert_eq!(play(&mut learner, Plan::Shift("fr-a1-01"), 1.1), 5);
        assert_eq!(learner.coins(), 6);
        // The next shift brings the orders that did not come yet.
        let before = learner.state.len();
        play(&mut learner, Plan::Shift("fr-a1-01"), 1.2);
        assert!(learner.state.len() > before);
        // They are not lessons, so nothing of them is due for review.
        assert_eq!(learner.today(Language::French, 9.0).due, 0);
    }

    fn open(learner: &Learner) -> Vec<String> {
        let chapter = learner.chapter("fr-a1-01").into_iter();
        let open = chapter.filter(|q| q.1 == QuestState::Open);
        open.map(|q| q.0).collect()
    }

    fn fight(learner: &mut Learner, now: f64, right: bool) {
        assert!(learner.challenge("fr-a1-01", &learner.cards("fr-a1-01"), now));
        while let Some(turn) = learner.duel().and_then(Duel::turn).cloned() {
            let duel = learner.duel_mut().unwrap();
            if right {
                let fits = turn.replies.iter().position(|r| r.slip.is_none());
                assert_eq!(duel.reply(fits.unwrap()), Step::Solved);
            } else {
                duel.help();
                assert_eq!(duel.help(), Step::Reveal);
            }
            let id = format!("{now}-{}", turn.id);
            learner.duel_next(id, now, false).unwrap();
        }
    }

    #[test]
    fn a_whole_chapter_can_be_played_in_order() {
        let mut l = learner("");
        assert_eq!(open(&l), ["hello"]);
        play(&mut l, Plan::Lesson, 1.0);
        assert_eq!(open(&l), ["bread"]);
        play(&mut l, Plan::Talk("bread"), 1.1);
        assert_eq!(open(&l), ["class"]);
        play(&mut l, Plan::Lesson, 1.2);
        assert_eq!(open(&l), ["bike", "work", "secret"]);
        play(&mut l, Plan::Talk("bike"), 1.3);
        play(&mut l, Plan::Talk("work"), 1.4);
        play(&mut l, Plan::Shift("fr-a1-01"), 1.5);
        assert_eq!(open(&l), ["secret", "duel"]);

        // Losing takes nothing away and the duel stays open.
        let (coins, hero) = (l.coins(), l.hero(Language::French));
        fight(&mut l, 1.6, false);
        assert!(!l.duel().unwrap().won());
        assert_eq!((l.coins(), l.hero(Language::French)), (coins, hero));
        assert_eq!(open(&l), ["secret", "duel"]);

        fight(&mut l, 1.7, true);
        assert!(l.duel().unwrap().won());
        assert_eq!(open(&l), ["secret", "puppet"]);
        assert_eq!(l.cards("fr-a1-01").len(), 7);
        assert!(l.hero(Language::French).level > 3);
        let again = learner(&l.export().unwrap());
        assert_eq!(again.chapter("fr-a1-01"), l.chapter("fr-a1-01"));
        // The duel is a test, not a lesson: nothing of it comes back as a review.
        let due = l.today(Language::French, 200.0);
        assert_eq!(due.due + due.deferred, 8);
    }

    #[test]
    fn cards_must_be_earned_before_a_duel() {
        let mut l = learner("");
        assert!(l.challenge("fr-a1-01", &["svp".into()], 1.0));
        assert!(l.duel().unwrap().hand().is_empty());
        assert!(!l.challenge("de-a1-01", &[], 1.0));
    }

    #[test]
    fn a_glint_is_a_small_review() {
        let mut l = learner("");
        assert!(!l.start(Language::French, Plan::Glint, 1.0));
        play(&mut l, Plan::Lesson, 1.0);
        play(&mut l, Plan::Lesson, 1.1);
        assert_eq!(play(&mut l, Plan::Glint, 60.0), 3);
        assert_eq!(l.today(Language::French, 60.1).due, 5);
    }
}
