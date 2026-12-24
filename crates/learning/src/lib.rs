//! Learning core: scheduler, append-only event log and daily planning.
//! No I/O and no clock: callers pass the time in as fractional days.

mod attempt;
mod duel;
mod event;
mod game;
mod hero;
mod learner;
mod plan;
mod scheduler;
mod session;

pub use attempt::{Attempt, Step};
pub use duel::{Duel, HAND};
pub use event::{Event, EventLog, ItemProgress, State};
pub use game::{Keepsake, SHOP, ShopError};
pub use hero::{Ease, Hero, QuestState, Skill};
pub use learner::{Exercise, Known, Learner, LearnerError, Plan as SessionPlan};
pub use plan::{Plan, PlanConfig, plan_day};
pub use scheduler::{FsrsScheduler, Memory, Rating, Review, ScheduleError, Scheduler};
pub use session::{
    Course, DIALOG, DUEL, Lesson, Next, Purpose, STORY, Screen, Session, Stop, StopKind, Strength,
    Today, key,
};
