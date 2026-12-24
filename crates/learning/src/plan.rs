use crate::{Scheduler, State};

/// HYPOTHESIS: these limits are starting points, not findings.
#[derive(Debug, Clone, Copy)]
pub struct PlanConfig {
    pub daily_reviews: usize,
    pub daily_new: usize,
}

impl Default for PlanConfig {
    fn default() -> Self {
        Self {
            daily_reviews: 60,
            daily_new: 8,
        }
    }
}

#[derive(Debug, Clone, PartialEq)]
pub struct Plan {
    /// Items to review, those closest to being forgotten first.
    pub reviews: Vec<String>,
    pub new_items: usize,
    /// Due items left for later days. Shown calmly, never as a debt.
    pub deferred: usize,
}

/// Chooses today's work. New items shrink as reviews fill the day and stop at five sixths of
/// it. The spare part absorbs bad days: without it, forgetful learners build up weeks of backlog.
pub fn plan_day(state: &State, day: f64, config: PlanConfig, scheduler: &impl Scheduler) -> Plan {
    let mut due: Vec<(f32, &String)> = state
        .iter()
        .filter(|(_, p)| p.due_day < day.floor() + 1.0)
        .map(|(id, p)| {
            (
                scheduler.recall(p.memory, (day - p.last_day).max(0.0) as f32),
                id,
            )
        })
        .collect();
    due.sort_by(|a, b| a.0.total_cmp(&b.0).then_with(|| a.1.cmp(b.1)));
    let total = due.len();
    let usable = config.daily_reviews * 5 / 6;
    let free = usable.saturating_sub(total);
    let new_items = config
        .daily_new
        .min(free * config.daily_new * 2 / usable.max(1));
    let reviews: Vec<String> = due
        .into_iter()
        .take(config.daily_reviews)
        .map(|(_, id)| id.clone())
        .collect();
    Plan {
        deferred: total - reviews.len(),
        reviews,
        new_items,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::{Event, FsrsScheduler, event::apply};

    /// Small deterministic generator, so a failure can be reproduced.
    struct Rng(u64);
    impl Rng {
        fn unit(&mut self) -> f32 {
            self.0 ^= self.0 << 13;
            self.0 ^= self.0 >> 7;
            self.0 ^= self.0 << 17;
            (self.0 >> 40) as f32 / (1u64 << 24) as f32
        }
    }

    /// Returns (deferred per day, items learned). `skill` scales the predicted recall.
    fn simulate(seed: u64, skill: f32, studies: impl Fn(u32) -> bool) -> (Vec<usize>, usize) {
        let s = FsrsScheduler::new(0.9).unwrap();
        let mut rng = Rng(seed);
        let mut state = State::new();
        let mut deferred = Vec::new();
        for day in 0..180u32 {
            let now = f64::from(day) + 0.5;
            let plan = plan_day(&state, now, PlanConfig::default(), &s);
            deferred.push(plan.deferred);
            if !studies(day) {
                continue;
            }
            for item in &plan.reviews {
                let p = state[item];
                let recall = s.recall(p.memory, (now - p.last_day) as f32) * skill;
                let correct = rng.unit() < recall;
                let e = Event {
                    id: String::new(),
                    item: item.clone(),
                    at_day: now,
                    correct,
                    helped: false,
                    skill: None,
                };
                apply(&mut state, &e, &s).unwrap();
            }
            for _ in 0..plan.new_items {
                let item = format!("i{}", state.len());
                let e = Event {
                    id: String::new(),
                    item,
                    at_day: now,
                    correct: rng.unit() < 0.8,
                    helped: false,
                    skill: None,
                };
                apply(&mut state, &e, &s).unwrap();
            }
        }
        (deferred, state.len())
    }

    /// "Under control" means: never half a day of postponed work, and gone within two weeks.
    #[test]
    fn backlog_stays_bounded_for_180_days() {
        for seed in 1..=20 {
            for skill in [1.0, 0.85] {
                let (deferred, learned) = simulate(seed, skill, |_| true);
                let peak = deferred.iter().max().copied().unwrap_or(0);
                let longest = deferred
                    .split(|d| *d == 0)
                    .map(<[usize]>::len)
                    .max()
                    .unwrap_or(0);
                println!("seed {seed} skill {skill} learned {learned} peak {peak} run {longest}");
                assert!(peak < 30 && longest <= 14, "seed {seed} skill {skill}");
                assert!(learned > 200, "seed {seed} skill {skill} learned {learned}");
            }
        }
    }

    #[test]
    fn a_three_week_break_is_absorbed_in_a_month() {
        for seed in 1..=20 {
            let (deferred, _) = simulate(seed, 1.0, |d| !(60..81).contains(&d));
            assert!(deferred[81] > 0, "the break should create a backlog");
            assert_eq!(deferred[111..].iter().max(), Some(&0), "seed {seed}");
        }
    }

    #[test]
    fn no_new_items_while_reviews_overflow() {
        let s = FsrsScheduler::new(0.9).unwrap();
        let mut state = State::new();
        for i in 0..100 {
            let e = Event {
                id: String::new(),
                item: format!("i{i}"),
                at_day: 0.0,
                correct: true,
                helped: false,
                skill: None,
            };
            apply(&mut state, &e, &s).unwrap();
        }
        let plan = plan_day(&state, 90.0, PlanConfig::default(), &s);
        assert_eq!(
            (plan.reviews.len(), plan.new_items, plan.deferred),
            (60, 0, 40)
        );
    }
}
