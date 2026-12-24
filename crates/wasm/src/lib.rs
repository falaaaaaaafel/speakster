//! Thin bridge to the browser. All learning decisions stay in `learning` and `content`.

use std::collections::BTreeSet;

use content::{Language, Match, Unit, compare};
use learning::{
    Attempt, Course, Event, EventLog, FsrsScheduler, SHOP, Screen, Session, State, Strength, key,
};
use serde::{Deserialize, Serialize};
use wasm_bindgen::prelude::*;

const TARGET_RETENTION: f32 = 0.9;

fn js<E: std::fmt::Display>(e: E) -> JsError {
    JsError::new(&e.to_string())
}

fn name<T: Serialize>(value: T) -> Result<String, JsError> {
    let value = serde_json::to_value(value).map_err(js)?;
    value
        .as_str()
        .map(ToOwned::to_owned)
        .ok_or_else(|| JsError::new("expected a name"))
}

#[wasm_bindgen]
pub fn hide_harakat(text: &str) -> String {
    content::without_harakat(text)
}

/// One exercise. Decides which help comes next; the page only shows it.
#[wasm_bindgen]
pub struct Exercise {
    accepted: Vec<String>,
    attempt: Attempt,
    marks_missing: bool,
}

#[wasm_bindgen]
impl Exercise {
    #[wasm_bindgen(constructor)]
    pub fn new(accepted: Vec<String>) -> Self {
        Self {
            accepted,
            attempt: Attempt::default(),
            marks_missing: false,
        }
    }

    /// Returns "solved", "hint" or "reveal".
    pub fn answer(&mut self, typed: &str) -> Result<String, JsError> {
        let result = compare(typed, &self.accepted);
        self.marks_missing = result == Match::Marks;
        name(self.attempt.answer(result != Match::Wrong))
    }

    /// The same for a choice between item ids.
    pub fn choose(&mut self, id: &str) -> Result<String, JsError> {
        name(self.attempt.answer(self.accepted.iter().any(|a| a == id)))
    }

    pub fn help(&mut self) -> Result<String, JsError> {
        name(self.attempt.help())
    }

    #[wasm_bindgen(getter)]
    pub fn correct(&self) -> bool {
        self.attempt.correct()
    }

    #[wasm_bindgen(getter)]
    pub fn helped(&self) -> bool {
        self.attempt.helped()
    }

    #[wasm_bindgen(getter)]
    pub fn marks_missing(&self) -> bool {
        self.marks_missing
    }
}

/// The part of an exported course that the learning core needs.
#[derive(Deserialize)]
struct Exported {
    unit: Unit,
}

#[derive(Serialize)]
struct Position<'a> {
    #[serde(flatten)]
    screen: &'a Screen,
    done: usize,
    total: usize,
}

#[derive(Serialize)]
struct Known {
    unit: String,
    item: String,
    strength: Strength,
    /// Whole days until the next review; zero when it is due.
    due_in: f64,
}

/// The learner, the lessons and at most one running session.
#[wasm_bindgen]
pub struct Learner {
    units: Vec<Unit>,
    audible: BTreeSet<String>,
    log: EventLog,
    state: State,
    scheduler: FsrsScheduler,
    session: Option<Session>,
}

#[wasm_bindgen]
impl Learner {
    /// `saved` is the text from `export_log`, or empty for a new learner. `courses` is the
    /// exported lesson file. `audible` names the lines that have a recording.
    #[wasm_bindgen(constructor)]
    pub fn new(saved: &str, courses: &str, audible: Vec<String>) -> Result<Self, JsError> {
        let scheduler = FsrsScheduler::new(TARGET_RETENTION).map_err(js)?;
        let log = read(saved)?;
        let courses: Vec<Exported> = serde_json::from_str(courses).map_err(js)?;
        Ok(Self {
            units: courses.into_iter().map(|c| c.unit).collect(),
            audible: audible.into_iter().collect(),
            state: log.replay(&scheduler).map_err(js)?,
            log,
            scheduler,
            session: None,
        })
    }

    fn with_course<T>(
        &self,
        language: &str,
        now: f64,
        run: impl FnOnce(Course) -> T,
    ) -> Result<T, JsError> {
        let language: Language = serde_json::from_value(language.into()).map_err(js)?;
        let units: Vec<Unit> = self
            .units
            .iter()
            .filter(|u| u.language == language)
            .cloned()
            .collect();
        Ok(run(Course {
            units: &units,
            audible: &self.audible,
            seed: now as u64,
        }))
    }

    /// JSON of `learning::Today`.
    pub fn today(&self, language: &str, now: f64) -> Result<String, JsError> {
        let today = self.with_course(language, now, |c| {
            c.today(&self.state, now, &self.scheduler)
        })?;
        serde_json::to_string(&today).map_err(js)
    }

    /// Starts "lesson" or "review". Returns false when there is nothing to do.
    pub fn start(&mut self, language: &str, purpose: &str, now: f64) -> Result<bool, JsError> {
        self.session = self.with_course(language, now, |c| match purpose {
            "lesson" => c.lesson(&self.state),
            _ => Some(c.review(&self.state, now, &self.scheduler)),
        })?;
        Ok(self.session.as_ref().is_some_and(|s| s.current().is_some()))
    }

    /// JSON of the current screen and position, or `undefined` when the session is over.
    pub fn screen(&self) -> Result<Option<String>, JsError> {
        let Some(session) = &self.session else {
            return Ok(None);
        };
        let (done, total) = session.position();
        session
            .current()
            .map(|screen| {
                serde_json::to_string(&Position {
                    screen,
                    done,
                    total,
                })
            })
            .transpose()
            .map_err(js)
    }

    /// Leaves the current screen. The answer is logged when it says something about memory.
    /// `id` must be unique across devices.
    pub fn finish(
        &mut self,
        id: String,
        now: f64,
        correct: bool,
        helped: bool,
    ) -> Result<(), JsError> {
        let Some(session) = &mut self.session else {
            return Ok(());
        };
        let item = session.current().and_then(Screen::key);
        let counts = session.counts();
        session.advance(correct);
        if let (true, Some(item)) = (counts, item) {
            let event = Event {
                id,
                item,
                at_day: now,
                correct,
                helped,
            };
            self.log
                .record(event, &mut self.state, &self.scheduler)
                .map_err(js)?;
        }
        Ok(())
    }

    /// JSON list of everything practised in one language, in teaching order.
    pub fn progress(&self, language: &str, now: f64) -> Result<String, JsError> {
        let known = self.with_course(language, now, |c| {
            let items = c
                .units
                .iter()
                .flat_map(|u| u.items.iter().map(move |i| (&u.id, &i.id)));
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
                .collect::<Vec<_>>()
        })?;
        serde_json::to_string(&known).map_err(js)
    }

    /// JSON list of `learning::Stop`, in teaching order.
    pub fn journey(&self, language: &str) -> Result<String, JsError> {
        let stops = self.with_course(language, 0.0, |c| c.journey(&self.state))?;
        serde_json::to_string(&stops).map_err(js)
    }

    pub fn coins(&self) -> u32 {
        self.log.coins()
    }

    /// JSON list of `[name, price]`.
    pub fn shop(&self) -> Result<String, JsError> {
        serde_json::to_string(&SHOP).map_err(js)
    }

    /// Everything bought or found, by name.
    pub fn keepsakes(&self) -> Vec<String> {
        self.log.keepsakes().iter().map(|k| k.id.clone()).collect()
    }

    pub fn buy(&mut self, id: &str, now: f64) -> Result<(), JsError> {
        self.log.buy(id, now).map_err(js)
    }

    pub fn find(&mut self, id: &str, now: f64) {
        self.log.find(id, now);
    }

    pub fn export_log(&self) -> Result<String, JsError> {
        serde_json::to_string(&self.log).map_err(js)
    }

    /// Adds progress from another device. Nothing changes when the text is not a valid log.
    /// Returns how many answers were new.
    pub fn import_log(&mut self, saved: &str) -> Result<usize, JsError> {
        let before = self.log.events().len();
        let mut merged = self.log.clone();
        merged.merge(read(saved)?);
        self.state = merged.replay(&self.scheduler).map_err(js)?;
        self.log = merged;
        Ok(self.log.events().len() - before)
    }
}

fn read(saved: &str) -> Result<EventLog, JsError> {
    if saved.is_empty() {
        return Ok(EventLog::default());
    }
    serde_json::from_str(saved).map_err(js)
}
