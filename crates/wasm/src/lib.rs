//! Thin bridge to the browser. All learning decisions stay in `learning` and `content`.

use content::{Match, compare};
use learning::{Attempt, Event, EventLog, FsrsScheduler, PlanConfig, plan_day};
use wasm_bindgen::prelude::*;

const TARGET_RETENTION: f32 = 0.9;

fn js<E: std::fmt::Display>(e: E) -> JsError {
    JsError::new(&e.to_string())
}

fn name<T: serde::Serialize>(value: T) -> Result<String, JsError> {
    let value = serde_json::to_value(value).map_err(js)?;
    value
        .as_str()
        .map(ToOwned::to_owned)
        .ok_or_else(|| JsError::new("expected a name"))
}

/// Returns "exact", "marks" or "wrong".
#[wasm_bindgen]
pub fn check_answer(typed: &str, accepted: Vec<String>) -> Result<String, JsError> {
    name(compare(typed, &accepted))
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

    pub fn help(&mut self) -> Result<String, JsError> {
        name(self.attempt.help())
    }

    #[wasm_bindgen(getter)]
    pub fn marks_missing(&self) -> bool {
        self.marks_missing
    }
}

#[wasm_bindgen]
pub struct Learner {
    log: EventLog,
    scheduler: FsrsScheduler,
}

#[wasm_bindgen]
impl Learner {
    /// `saved` is the text from `export_log`, or empty for a new learner.
    #[wasm_bindgen(constructor)]
    pub fn new(saved: &str) -> Result<Self, JsError> {
        let log = if saved.is_empty() {
            EventLog::default()
        } else {
            serde_json::from_str(saved).map_err(js)?
        };
        Ok(Self {
            log,
            scheduler: FsrsScheduler::new(TARGET_RETENTION).map_err(js)?,
        })
    }

    pub fn record(&mut self, id: String, item: String, at_day: f64, exercise: &Exercise) {
        let (correct, helped) = (exercise.attempt.correct(), exercise.attempt.helped());
        self.log.push(Event {
            id,
            item,
            at_day,
            correct,
            helped,
        });
    }

    pub fn export_log(&self) -> Result<String, JsError> {
        serde_json::to_string(&self.log).map_err(js)
    }

    /// JSON object of item id to days until its next review.
    pub fn due_in_days(&self, now: f64) -> Result<String, JsError> {
        let state = self.log.replay(&self.scheduler).map_err(js)?;
        let due: std::collections::BTreeMap<_, _> = state
            .into_iter()
            .map(|(id, p)| (id, p.due_day - now))
            .collect();
        serde_json::to_string(&due).map_err(js)
    }

    pub fn reviews_today(&self, now: f64) -> Result<Vec<String>, JsError> {
        let state = self.log.replay(&self.scheduler).map_err(js)?;
        Ok(plan_day(&state, now, PlanConfig::default(), &self.scheduler).reviews)
    }
}
