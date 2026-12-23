use serde::{Deserialize, Serialize};
use thiserror::Error;

/// Target recall is only configurable inside this range.
pub const RETENTION_RANGE: std::ops::RangeInclusive<f32> = 0.80..=0.95;
/// Same-day repetition is handled inside a session, so the schedule never goes below one day.
const MIN_INTERVAL_DAYS: f32 = 1.0;
const MAX_INTERVAL_DAYS: f32 = 365.0;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Rating {
    Again,
    Hard,
    Good,
}

impl Rating {
    /// Easy is never produced: a correct answer alone does not show that an item was easy.
    /// Help with an answer never counts as independent recall (E9).
    pub fn from_answer(correct: bool, helped: bool) -> Self {
        match (correct, helped) {
            (true, false) => Self::Good,
            (true, true) => Self::Hard,
            (false, _) => Self::Again,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct Memory {
    pub stability: f32,
    pub difficulty: f32,
    pub stability_fast: f32,
}

#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Review {
    pub memory: Memory,
    pub interval_days: f32,
}

#[derive(Debug, Error, PartialEq)]
pub enum ScheduleError {
    #[error("target retention {0} is outside the safe range")]
    Retention(f32),
    #[error("elapsed days must be finite and not negative, got {0}")]
    Elapsed(f32),
    #[error("scheduler failed: {0}")]
    Model(String),
}

pub trait Scheduler {
    fn review(
        &self,
        memory: Option<Memory>,
        elapsed_days: f32,
        rating: Rating,
    ) -> Result<Review, ScheduleError>;
    fn recall(&self, memory: Memory, elapsed_days: f32) -> f32;
}

pub struct FsrsScheduler {
    model: fsrs::FSRS,
    retention: f32,
}

impl FsrsScheduler {
    pub fn new(retention: f32) -> Result<Self, ScheduleError> {
        if !RETENTION_RANGE.contains(&retention) {
            return Err(ScheduleError::Retention(retention));
        }
        Ok(Self {
            model: fsrs::FSRS::default(),
            retention,
        })
    }
}

impl Scheduler for FsrsScheduler {
    fn review(
        &self,
        memory: Option<Memory>,
        elapsed_days: f32,
        rating: Rating,
    ) -> Result<Review, ScheduleError> {
        if !elapsed_days.is_finite() || elapsed_days < 0.0 {
            return Err(ScheduleError::Elapsed(elapsed_days));
        }
        let next = self
            .model
            .next_states_with_elapsed_days(memory.map(Into::into), self.retention, elapsed_days)
            .map_err(|e| ScheduleError::Model(e.to_string()))?;
        let chosen = match rating {
            Rating::Again => next.again,
            Rating::Hard => next.hard,
            Rating::Good => next.good,
        };
        Ok(Review {
            memory: chosen.memory.into(),
            interval_days: chosen.interval.clamp(MIN_INTERVAL_DAYS, MAX_INTERVAL_DAYS),
        })
    }

    fn recall(&self, memory: Memory, elapsed_days: f32) -> f32 {
        self.model
            .current_retrievability(memory.into(), elapsed_days)
    }
}

impl From<Memory> for fsrs::MemoryState {
    fn from(m: Memory) -> Self {
        Self {
            stability: m.stability,
            difficulty: m.difficulty,
            stability_fast: m.stability_fast,
        }
    }
}

impl From<fsrs::MemoryState> for Memory {
    fn from(m: fsrs::MemoryState) -> Self {
        Self {
            stability: m.stability,
            difficulty: m.difficulty,
            stability_fast: m.stability_fast,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn success_spaces_reviews_further_apart() {
        let s = FsrsScheduler::new(0.9).unwrap();
        let mut r = s.review(None, 0.0, Rating::Good).unwrap();
        for _ in 0..5 {
            let next = s
                .review(Some(r.memory), r.interval_days, Rating::Good)
                .unwrap();
            assert!(next.interval_days >= r.interval_days);
            r = next;
        }
        assert!(r.interval_days > 30.0);
    }

    #[test]
    fn failure_comes_back_sooner_than_success() {
        let s = FsrsScheduler::new(0.9).unwrap();
        let first = s.review(None, 0.0, Rating::Good).unwrap();
        let ok = s.review(Some(first.memory), 5.0, Rating::Good).unwrap();
        let bad = s.review(Some(first.memory), 5.0, Rating::Again).unwrap();
        assert!(bad.interval_days < ok.interval_days);
    }

    #[test]
    fn help_is_not_independent_recall() {
        assert_eq!(Rating::from_answer(true, true), Rating::Hard);
        assert_eq!(Rating::from_answer(false, true), Rating::Again);
    }

    #[test]
    fn rejects_unsafe_input() {
        assert!(FsrsScheduler::new(0.99).is_err());
        let s = FsrsScheduler::new(0.9).unwrap();
        assert!(s.review(None, f32::NAN, Rating::Good).is_err());
        assert!(s.review(None, -1.0, Rating::Good).is_err());
    }
}
