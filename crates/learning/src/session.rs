use std::collections::BTreeSet;

use content::{Item, Unit};
use serde::Serialize;

use crate::{ItemProgress, Plan, PlanConfig, Scheduler, State, plan_day};

/// HYPOTHESIS: at most this many new sentences in one sitting (SPEC section 5).
const NEW_PER_LESSON: usize = 5;
const CHOICES: usize = 3;
/// Log name of a unit's dialog. It is repeated on the same schedule as sentences (E8).
pub const DIALOG: &str = "dialog";
/// Log name of a unit's culture story. It is told once and never scheduled.
pub const STORY: &str = "story";
/// HYPOTHESIS: a shift is over before it gets dull.
pub(crate) const ORDERS_PER_SHIFT: usize = 5;
/// Log name of the duel that closes a chapter. Its turns are logged as `duel-<turn>`.
pub const DUEL: &str = "duel";
/// HYPOTHESIS: a few reviews at a time fit into a walk through the city.
const REVIEWS_PER_GLINT: usize = 3;

/// One screen of a session. Choices are item ids; the page shows their text or meaning.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
#[serde(tag = "screen", rename_all = "snake_case")]
pub enum Screen {
    /// See and hear a new sentence (E2).
    Meet { unit: String, item: String },
    /// Short explanation, used right away (E4).
    Note { unit: String },
    /// Hear a sentence and choose its meaning (E3, E13).
    Listen {
        unit: String,
        item: String,
        choices: Vec<String>,
    },
    /// Read a meaning and choose the sentence (E2).
    Recall {
        unit: String,
        item: String,
        choices: Vec<String>,
    },
    /// Exercise written for the unit.
    Exercise {
        unit: String,
        item: String,
        exercise: String,
    },
    /// Culture story with one question. HYPOTHESIS: it keeps people coming back.
    Story { unit: String },
    /// Conversation with a goal (E6).
    Dialog { unit: String },
    /// Conversation with a citizen who has something to give (E6).
    Talk { unit: String, talk: String },
    /// A customer orders by ear and the learner brings it (E3, E13).
    Order { unit: String, order: String },
}

impl Screen {
    /// Name in the event log, or `None` when nothing is asked.
    pub fn key(&self) -> Option<String> {
        match self {
            Self::Meet { .. } | Self::Note { .. } => None,
            Self::Listen { unit, item, .. }
            | Self::Recall { unit, item, .. }
            | Self::Exercise { unit, item, .. } => Some(key(unit, item)),
            Self::Story { unit } => Some(key(unit, STORY)),
            Self::Dialog { unit } => Some(key(unit, DIALOG)),
            Self::Talk { unit, talk } => Some(key(unit, &format!("talk-{talk}"))),
            Self::Order { unit, order } => Some(key(unit, &format!("order-{order}"))),
        }
    }
}

pub fn key(unit: &str, item: &str) -> String {
    format!("{unit}/{item}")
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Purpose {
    Lesson,
    Review,
}

/// A running session. Something missed comes back once at the end, without being counted again.
#[derive(Debug, Clone)]
pub struct Session {
    screens: Vec<Screen>,
    at: usize,
    first_pass: usize,
    purpose: Purpose,
}

impl Session {
    pub fn new(purpose: Purpose, screens: Vec<Screen>) -> Self {
        Self {
            first_pass: screens.len(),
            screens,
            at: 0,
            purpose,
        }
    }

    pub fn current(&self) -> Option<&Screen> {
        self.screens.get(self.at)
    }

    pub fn position(&self) -> (usize, usize) {
        (self.at, self.screens.len())
    }

    /// Whether the answer on this screen goes into the log. Listening right after meeting a
    /// sentence is practice and says nothing about memory.
    pub fn counts(&self) -> bool {
        let asked = match self.current() {
            None | Some(Screen::Meet { .. } | Screen::Note { .. }) => false,
            Some(Screen::Listen { .. } | Screen::Recall { .. }) => self.purpose == Purpose::Review,
            Some(
                Screen::Exercise { .. }
                | Screen::Story { .. }
                | Screen::Dialog { .. }
                | Screen::Talk { .. }
                | Screen::Order { .. },
            ) => true,
        };
        asked && self.at < self.first_pass
    }

    pub fn advance(&mut self, solved: bool) {
        if !solved && self.at < self.first_pass {
            self.screens.extend(self.current().cloned());
        }
        self.at += 1;
    }
}

/// Everything a session needs to know besides the learner's state.
#[derive(Debug, Clone, Copy)]
pub struct Course<'a> {
    /// Units of one language in teaching order.
    pub units: &'a [Unit],
    /// Keys of the lines that have a recording.
    pub audible: &'a BTreeSet<String>,
    /// Changes the order of choices from day to day.
    pub seed: u64,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct Lesson {
    pub unit: String,
    pub part: usize,
    pub parts: usize,
    pub new_items: usize,
    pub story: bool,
    pub dialog: bool,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum StopKind {
    Sentences,
    Story,
    Dialog,
}

/// One place on the journey map.
#[derive(Debug, Clone, PartialEq, Serialize)]
pub struct Stop {
    pub unit: String,
    pub kind: StopKind,
    pub done: usize,
    pub total: usize,
    /// Day on which this stop was finished.
    pub finished: Option<f64>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Next {
    Review,
    Lesson,
    /// Enough for today. Going on stays possible.
    Rest,
}

#[derive(Debug, Clone, PartialEq, Serialize)]
pub struct Today {
    pub next: Next,
    pub due: usize,
    pub deferred: usize,
    pub lesson: Option<Lesson>,
    /// Days until the next review when nothing is due.
    pub wait_days: Option<f64>,
}

/// How well a sentence is expected to last, judged by the time until its next review.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Strength {
    New,
    Growing,
    /// Expected to survive a month, which is what the product is measured by (SPEC section 13).
    Lasting,
}

impl Strength {
    pub fn of(progress: &ItemProgress) -> Self {
        match progress.due_day - progress.last_day {
            days if days >= 30.0 => Self::Lasting,
            days if days >= 7.0 => Self::Growing,
            _ => Self::New,
        }
    }
}

impl Course<'_> {
    /// The learner's state for this language only.
    pub fn own(&self, state: &State) -> State {
        state
            .iter()
            .filter(|(k, _)| self.find(k).is_some())
            .map(|(k, p)| (k.clone(), *p))
            .collect()
    }

    fn find(&self, key: &str) -> Option<(&Unit, Option<&Item>)> {
        let (unit, item) = key.split_once('/')?;
        let unit = self.units.iter().find(|u| u.id == unit)?;
        match item {
            DIALOG => Some((unit, None)),
            _ => unit
                .items
                .iter()
                .find(|i| i.id == item)
                .map(|i| (unit, Some(i))),
        }
    }

    fn plan(&self, state: &State, day: f64, scheduler: &impl Scheduler) -> Plan {
        plan_day(&self.own(state), day, PlanConfig::default(), scheduler)
    }

    pub fn today(&self, state: &State, day: f64, scheduler: &impl Scheduler) -> Today {
        let own = self.own(state);
        let plan = self.plan(state, day, scheduler);
        let lesson = self.next_lesson(state).map(|(lesson, _)| lesson);
        let started_today = own
            .iter()
            .filter(|(k, p)| !k.ends_with("/dialog") && p.first_day >= day.floor())
            .count();
        let room = lesson.as_ref().is_some_and(|l| {
            started_today == 0 || started_today + l.new_items <= PlanConfig::default().daily_new
        }) && plan.new_items > 0;
        Today {
            next: match (plan.reviews.is_empty(), room) {
                (false, _) => Next::Review,
                (true, true) => Next::Lesson,
                (true, false) => Next::Rest,
            },
            due: plan.reviews.len(),
            deferred: plan.deferred,
            wait_days: own
                .values()
                .map(|p| (p.due_day.floor() - day.floor()).max(0.0))
                .min_by(f64::total_cmp),
            lesson,
        }
    }

    /// The first unit part that still has something new, and its new items.
    fn next_lesson(&self, state: &State) -> Option<(Lesson, Vec<&Item>)> {
        for unit in self.units {
            let missing = |name: &str| !state.contains_key(&key(&unit.id, name));
            let parts = parts(unit);
            for (n, part) in parts.iter().enumerate() {
                let new: Vec<&Item> = part.iter().filter(|i| missing(&i.id)).collect();
                let lesson = Lesson {
                    unit: unit.id.clone(),
                    part: n + 1,
                    parts: parts.len(),
                    new_items: new.len(),
                    story: n == 0 && missing(STORY),
                    dialog: n + 1 == parts.len() && missing(DIALOG),
                };
                if !new.is_empty() || lesson.story || lesson.dialog {
                    return Some((lesson, new));
                }
            }
        }
        None
    }

    /// Every stop of the language in the order of the lessons.
    pub fn journey(&self, state: &State) -> Vec<Stop> {
        let stop = |unit: &Unit, kind: StopKind, names: &[&str]| {
            let days: Vec<f64> = names
                .iter()
                .filter_map(|n| state.get(&key(&unit.id, n)).map(|p| p.first_day))
                .collect();
            Stop {
                unit: unit.id.clone(),
                kind,
                done: days.len(),
                total: names.len(),
                finished: (days.len() == names.len())
                    .then(|| days.into_iter().fold(f64::MIN, f64::max)),
            }
        };
        let mut stops = Vec::new();
        for unit in self.units {
            for (n, part) in parts(unit).into_iter().enumerate() {
                let names: Vec<&str> = part.iter().map(|i| i.id.as_str()).collect();
                stops.push(stop(unit, StopKind::Sentences, &names));
                if n == 0 {
                    stops.push(stop(unit, StopKind::Story, &[STORY]));
                }
            }
            stops.push(stop(unit, StopKind::Dialog, &[DIALOG]));
        }
        stops
    }

    /// Two new sentences at a time: meet, recognise by ear, then use all of them (E2).
    pub fn lesson(&self, state: &State) -> Option<Session> {
        let (lesson, new) = self.next_lesson(state)?;
        let unit = self.units.iter().find(|u| u.id == lesson.unit)?;
        let mut screens = Vec::new();
        for pair in new.chunks(2) {
            for item in pair {
                screens.push(Screen::Meet {
                    unit: unit.id.clone(),
                    item: item.id.clone(),
                });
                if unit.note.item == item.id {
                    screens.push(Screen::Note {
                        unit: unit.id.clone(),
                    });
                }
            }
            // Reversed, so the answer is not simply the last sentence heard.
            screens.extend(pair.iter().rev().map(|i| self.by_ear(unit, i, state)));
        }
        for exercise in &unit.exercises {
            if new.iter().any(|i| i.id == exercise.item) {
                screens.push(Screen::Exercise {
                    unit: unit.id.clone(),
                    item: exercise.item.clone(),
                    exercise: exercise.id.clone(),
                });
            }
        }
        if lesson.story {
            screens.push(Screen::Story {
                unit: unit.id.clone(),
            });
        }
        if lesson.dialog {
            screens.push(Screen::Dialog {
                unit: unit.id.clone(),
            });
        }
        Some(Session::new(Purpose::Lesson, screens))
    }

    /// Today's due sentences, each asked in a different way than last time. Dialogs come last.
    pub fn review(&self, state: &State, day: f64, scheduler: &impl Scheduler) -> Session {
        let plan = self.plan(state, day, scheduler);
        let (mut screens, mut dialogs) = (Vec::new(), Vec::new());
        for name in &plan.reviews {
            let Some((unit, item)) = self.find(name) else {
                continue;
            };
            let Some(item) = item else {
                dialogs.push(Screen::Dialog {
                    unit: unit.id.clone(),
                });
                continue;
            };
            let times = state.get(name).map_or(0, |p| p.reviews);
            let written = unit.exercises.iter().find(|e| e.item == item.id);
            screens.push(match (times % 3, written) {
                (2, Some(e)) => Screen::Exercise {
                    unit: unit.id.clone(),
                    item: item.id.clone(),
                    exercise: e.id.clone(),
                },
                (0, _) => self.by_ear(unit, item, state),
                _ => self.recall(unit, item, state),
            });
        }
        screens.append(&mut dialogs);
        Session::new(Purpose::Review, screens)
    }

    /// The first few reviews of today, for one spot in the city that wants its colour back.
    pub fn glint(&self, state: &State, day: f64, scheduler: &impl Scheduler) -> Session {
        let mut session = self.review(state, day, scheduler);
        session.screens.truncate(REVIEWS_PER_GLINT);
        session.first_pass = session.screens.len();
        session
    }

    /// One conversation with a citizen.
    pub fn talk(&self, talk: &str) -> Option<Session> {
        let has = |u: &&Unit| u.talks.iter().any(|t| t.id == talk);
        let unit = self.units.iter().find(has)?;
        let screen = Screen::Talk {
            unit: unit.id.clone(),
            talk: talk.into(),
        };
        Some(Session::new(Purpose::Lesson, vec![screen]))
    }

    /// A shift of work: the orders answered least often come first, in an order that changes.
    pub fn shift(&self, unit: &str, state: &State) -> Option<Session> {
        let unit = self.units.iter().find(|u| u.id == unit)?;
        let mut orders: Vec<&str> = unit
            .job
            .iter()
            .flat_map(|j| &j.orders)
            .map(|o| o.id.as_str())
            .collect();
        orders.sort_by_key(|o| {
            let done = state.get(&key(&unit.id, &format!("order-{o}")));
            (
                done.map_or(0, |p| p.reviews),
                shuffle_key(self.seed, &unit.id, o),
            )
        });
        let screens = orders.into_iter().take(ORDERS_PER_SHIFT);
        let screens = screens.map(|o| Screen::Order {
            unit: unit.id.clone(),
            order: o.into(),
        });
        Some(Session::new(Purpose::Lesson, screens.collect()))
    }

    fn by_ear(&self, unit: &Unit, item: &Item, state: &State) -> Screen {
        if !self.audible.contains(&key(&unit.id, &item.id)) {
            return self.recall(unit, item, state);
        }
        Screen::Listen {
            unit: unit.id.clone(),
            item: item.id.clone(),
            choices: self.choices(unit, item, state),
        }
    }

    fn recall(&self, unit: &Unit, item: &Item, state: &State) -> Screen {
        Screen::Recall {
            unit: unit.id.clone(),
            item: item.id.clone(),
            choices: self.choices(unit, item, state),
        }
    }

    /// The right item and others from the unit, familiar ones first. Two items with one meaning,
    /// such as the Fusha and Levantine form, never stand side by side: both would be right.
    fn choices(&self, unit: &Unit, item: &Item, state: &State) -> Vec<String> {
        let order = |i: &Item, salt: u64| shuffle_key(self.seed ^ salt, &item.id, &i.id);
        let mut others: Vec<&Item> = unit.items.iter().filter(|i| i.id != item.id).collect();
        others.sort_by_key(|i| (!state.contains_key(&key(&unit.id, &i.id)), order(i, 1)));
        let mut chosen = vec![item];
        for other in others {
            if chosen.len() < CHOICES && chosen.iter().all(|c| c.meaning != other.meaning) {
                chosen.push(other);
            }
        }
        chosen.sort_by_key(|i| order(i, 2));
        chosen.into_iter().map(|i| i.id.clone()).collect()
    }
}

/// A unit is spread over sittings of about the same size.
fn parts(unit: &Unit) -> Vec<&[Item]> {
    let parts = unit.items.len().div_ceil(NEW_PER_LESSON).max(1);
    let size = unit.items.len().div_ceil(parts).max(1);
    unit.items.chunks(size).collect()
}

/// Whether everything of this part was answered, counting from one.
pub(crate) fn part_done(unit: &Unit, part: usize, state: &State) -> bool {
    let parts = parts(unit);
    let did = |name: &str| state.contains_key(&key(&unit.id, name));
    let Some(items) = part.checked_sub(1).and_then(|n| parts.get(n)) else {
        return false;
    };
    items.iter().all(|i| did(&i.id))
        && (part > 1 || did(STORY))
        && (part < parts.len() || did(DIALOG))
}

/// FNV-1a. Only used to vary an order, so that a session can be repeated in a test.
fn shuffle_key(seed: u64, a: &str, b: &str) -> u64 {
    let bytes = a.bytes().chain([0]).chain(b.bytes());
    let mixed = bytes.fold(0xcbf2_9ce4_8422_2325 ^ seed, |h, x| {
        (h ^ u64::from(x)).wrapping_mul(0x0100_0000_01b3)
    });
    mixed ^ (mixed >> 32)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::{Event, FsrsScheduler, event::apply};

    fn units(name: &str) -> Vec<Unit> {
        let source = match name {
            "arabic" => include_str!("../../../content/a1-01/arabic.toml"),
            _ => include_str!("../../../content/a1-01/german.toml"),
        };
        vec![Unit::parse(source).expect("valid unit")]
    }

    fn all_audible(units: &[Unit]) -> BTreeSet<String> {
        let of = |u: &Unit| {
            u.items
                .iter()
                .map(|i| key(&u.id, &i.id))
                .collect::<Vec<_>>()
        };
        units.iter().flat_map(of).collect()
    }

    fn scheduler() -> FsrsScheduler {
        FsrsScheduler::new(0.9).unwrap()
    }

    /// Answers a whole session and writes what counts into the state.
    fn play(session: &mut Session, state: &mut State, day: f64, correct: impl Fn(&str) -> bool) {
        while let Some(screen) = session.current() {
            let name = screen.key();
            let ok = name.as_deref().is_none_or(&correct);
            if let (true, Some(item)) = (session.counts(), name) {
                let e = Event {
                    id: String::new(),
                    item,
                    at_day: day,
                    correct: ok,
                    helped: false,
                    skill: None,
                };
                apply(state, &e, &scheduler()).unwrap();
            }
            session.advance(ok);
        }
    }

    #[test]
    fn a_unit_is_split_and_every_sentence_is_met_before_it_is_asked() {
        for name in ["german", "arabic"] {
            let units = units(name);
            let audible = all_audible(&units);
            let course = Course {
                units: &units,
                audible: &audible,
                seed: 3,
            };
            let mut state = State::new();
            let (mut lessons, mut dialogs, mut stories) = (0, 0, 0);
            while let Some(mut session) = course.lesson(&state) {
                lessons += 1;
                let mut met = BTreeSet::new();
                for screen in &session.screens {
                    match screen {
                        Screen::Meet { item, .. } => assert!(met.insert(item.clone())),
                        Screen::Listen { item, .. } | Screen::Exercise { item, .. } => {
                            assert!(met.contains(item), "{name} asks {item} too early");
                        }
                        Screen::Dialog { .. } => dialogs += 1,
                        Screen::Story { .. } => stories += 1,
                        _ => {}
                    }
                }
                assert!(met.len() <= NEW_PER_LESSON);
                play(&mut session, &mut state, 1.0, |_| true);
            }
            assert_eq!((lessons, dialogs, stories), (2, 1, 1));
            assert_eq!(state.len(), units[0].items.len() + 2);
        }
    }

    #[test]
    fn the_journey_follows_the_lessons_and_the_story_never_returns() {
        let units = units("german");
        let audible = all_audible(&units);
        let course = Course {
            units: &units,
            audible: &audible,
            seed: 3,
        };
        let kinds = |stops: &[Stop]| stops.iter().map(|s| s.kind).collect::<Vec<_>>();
        let finished = |stops: &[Stop]| stops.iter().map(|s| s.finished).collect::<Vec<_>>();
        let mut state = State::new();
        let start = course.journey(&state);
        use StopKind::{Dialog, Sentences, Story};
        assert_eq!(kinds(&start), [Sentences, Story, Sentences, Dialog]);
        assert_eq!(finished(&start), [None; 4]);
        assert_eq!((start[0].done, start[0].total), (0, 4));

        play(&mut course.lesson(&state).unwrap(), &mut state, 1.5, |_| {
            true
        });
        let half = course.journey(&state);
        assert_eq!(finished(&half), [Some(1.5), Some(1.5), None, None]);
        play(&mut course.lesson(&state).unwrap(), &mut state, 2.5, |_| {
            true
        });
        assert_eq!(course.journey(&state)[3].finished, Some(2.5));
        assert!(course.lesson(&state).is_none());
        let review = course.review(&state, 90.0, &scheduler());
        assert!(
            !review
                .screens
                .iter()
                .any(|s| matches!(s, Screen::Story { .. }))
        );
    }

    #[test]
    fn stopping_halfway_only_leaves_the_rest() {
        let units = units("german");
        let audible = all_audible(&units);
        let course = Course {
            units: &units,
            audible: &audible,
            seed: 3,
        };
        let mut state = State::new();
        let mut session = course.lesson(&state).unwrap();
        session.screens.retain(|s| match s {
            Screen::Exercise { item, .. } => *item == units[0].items[0].id,
            _ => true,
        });
        play(&mut session, &mut state, 1.0, |_| true);
        let (lesson, new) = course.next_lesson(&state).unwrap();
        assert_eq!((lesson.part, new.len()), (1, 3));
    }

    #[test]
    fn a_missed_sentence_returns_once_and_is_counted_once() {
        let units = units("german");
        let audible = all_audible(&units);
        let course = Course {
            units: &units,
            audible: &audible,
            seed: 3,
        };
        let mut state = State::new();
        while let Some(mut s) = course.lesson(&state) {
            play(&mut s, &mut state, 1.0, |_| true);
        }
        let mut session = course.review(&state, 60.0, &scheduler());
        let before = session.position().1;
        assert_eq!(before, units[0].items.len() + 1);
        assert!(matches!(
            session.screens.last(),
            Some(Screen::Dialog { .. })
        ));
        let missed = key(&units[0].id, &units[0].items[2].id);
        play(&mut session, &mut state, 60.0, |k| k != missed);
        assert_eq!(session.position(), (before + 1, before + 1));
        assert_eq!(state[&missed].reviews, 2);
    }

    #[test]
    fn choices_have_one_right_answer() {
        let units = units("arabic");
        let audible = all_audible(&units);
        let meaning = |id: &str| {
            let item = units[0].items.iter().find(|i| i.id == id);
            item.map(|i| i.meaning.clone()).unwrap()
        };
        let mut orders = BTreeSet::new();
        for seed in 0..50 {
            let course = Course {
                units: &units,
                audible: &audible,
                seed,
            };
            for item in &units[0].items {
                let choices = course.choices(&units[0], item, &State::new());
                assert_eq!(choices.len(), CHOICES);
                let same = choices
                    .iter()
                    .filter(|c| meaning(c) == item.meaning)
                    .count();
                assert_eq!(same, 1);
                if item.id == "salam" {
                    orders.insert(choices.iter().position(|c| *c == item.id));
                }
            }
        }
        assert_eq!(orders.len(), CHOICES, "the right answer never moves");
    }

    #[test]
    fn without_a_recording_nothing_has_to_be_heard() {
        let units = units("german");
        let none = BTreeSet::new();
        let course = Course {
            units: &units,
            audible: &none,
            seed: 3,
        };
        let session = course.lesson(&State::new()).unwrap();
        assert!(
            !session
                .screens
                .iter()
                .any(|s| matches!(s, Screen::Listen { .. }))
        );
    }

    #[test]
    fn today_offers_reviews_first_and_rests_when_the_day_is_full() {
        let units = units("arabic");
        let audible = all_audible(&units);
        let course = Course {
            units: &units,
            audible: &audible,
            seed: 3,
        };
        let s = scheduler();
        let mut state = State::new();
        let first = course.today(&state, 10.5, &s);
        assert_eq!((first.next, first.wait_days), (Next::Lesson, None));
        play(
            &mut course.lesson(&state).unwrap(),
            &mut state,
            10.5,
            |_| true,
        );
        // Five new sentences today; four more would pass the daily limit of eight.
        let after = course.today(&state, 10.6, &s);
        assert_eq!((after.next, after.due), (Next::Rest, 0));
        assert!(after.lesson.is_some() && after.wait_days > Some(0.0));
        let later = course.today(&state, 40.5, &s);
        assert_eq!((later.next, later.due), (Next::Review, 5));
        play(
            &mut course.review(&state, 40.5, &s),
            &mut state,
            40.5,
            |_| true,
        );
        assert_eq!(course.today(&state, 40.6, &s).next, Next::Lesson);
    }

    #[test]
    fn other_languages_do_not_mix() {
        let (german, arabic) = (units("german"), units("arabic"));
        let audible = all_audible(&german);
        let mut state = State::new();
        let course = Course {
            units: &german,
            audible: &audible,
            seed: 3,
        };
        play(&mut course.lesson(&state).unwrap(), &mut state, 1.0, |_| {
            true
        });
        let other = Course {
            units: &arabic,
            audible: &audible,
            seed: 3,
        };
        assert_eq!(other.today(&state, 50.0, &scheduler()).due, 0);
        assert!(course.today(&state, 50.0, &scheduler()).due > 0);
    }
}
