//! Connects the learning core to Godot. It holds no learning rules of its own: the game asks,
//! the core decides, and structured answers travel as JSON.

use content::{Language, Unit, heard, without_harakat};
use godot::prelude::*;
use learning::{Exercise, Learner, SHOP, SessionPlan, Step};
use serde::Serialize;

mod hearing;

struct Speakster;

#[gdextension]
unsafe impl ExtensionLibrary for Speakster {}

fn json(value: &impl Serialize) -> GString {
    match serde_json::to_string(value) {
        Ok(text) => GString::from(text.as_str()),
        Err(e) => {
            godot_error!("cannot write JSON: {e}");
            GString::new()
        }
    }
}

fn strings(list: &PackedStringArray) -> Vec<String> {
    list.as_slice().iter().map(GString::to_string).collect()
}

fn step(step: Step) -> GString {
    GString::from(match step {
        Step::Solved => "solved",
        Step::Hint => "hint",
        Step::Reveal => "reveal",
    })
}

/// One question on the screen.
#[derive(GodotClass)]
#[class(init)]
struct Question {
    inner: Exercise,
}

#[godot_api]
impl Question {
    #[func]
    fn of(accepted: PackedStringArray) -> Gd<Self> {
        let inner = Exercise::new(strings(&accepted));
        Gd::from_object(Self { inner })
    }

    #[func]
    fn answer(&mut self, typed: String) -> GString {
        step(self.inner.answer(&typed))
    }

    #[func]
    fn choose(&mut self, id: String) -> GString {
        step(self.inner.choose(&id))
    }

    #[func]
    fn help(&mut self) -> GString {
        step(self.inner.help())
    }

    #[func]
    fn correct(&self) -> bool {
        self.inner.correct()
    }

    #[func]
    fn helped(&self) -> bool {
        self.inner.helped()
    }

    #[func]
    fn marks_missing(&self) -> bool {
        self.inner.marks_missing()
    }
}

/// The learner. Every day number is the time since 1970 in days, with the local midnight at `.0`.
#[derive(GodotClass)]
#[class(init)]
struct Progress {
    learner: Option<Learner>,
}

#[godot_api]
impl Progress {
    /// Reads the saved log and the units. Returns an empty text, or what went wrong.
    #[func]
    fn open(
        &mut self,
        saved: String,
        units: PackedStringArray,
        audible: PackedStringArray,
    ) -> GString {
        let read = || -> Result<Learner, Box<dyn std::error::Error>> {
            let units: Result<Vec<_>, _> = strings(&units).iter().map(|u| Unit::parse(u)).collect();
            let audible = strings(&audible).into_iter().collect();
            Ok(Learner::new(&saved, units?, audible)?)
        };
        match read() {
            Ok(learner) => {
                self.learner = Some(learner);
                GString::new()
            }
            Err(e) => GString::from(e.to_string().as_str()),
        }
    }

    fn with(&self, run: impl FnOnce(&Learner) -> GString) -> GString {
        self.learner.as_ref().map(run).unwrap_or_default()
    }

    /// Every unit of a language, with what the screens need to know about the language.
    #[func]
    fn units(&self, language: String) -> GString {
        self.with(|l| {
            let units = l
                .units()
                .iter()
                .filter(|u| Some(u.language) == named(&language));
            let shown = units.map(|u| {
                serde_json::json!({"pack": u.language.pack(), "pace": u.level.pace(), "unit": u})
            });
            json(&shown.collect::<Vec<_>>())
        })
    }

    #[func]
    fn today(&self, language: String, now: f64) -> GString {
        self.with(|l| named(&language).map_or_else(GString::new, |x| json(&l.today(x, now))))
    }

    /// `kind` is lesson, review, glint, talk or shift; `name` says which talk, or which unit to work in.
    #[func]
    fn start(&mut self, language: String, kind: String, name: String, now: f64) -> bool {
        let plan = match kind.as_str() {
            "lesson" => SessionPlan::Lesson,
            "review" => SessionPlan::Review,
            "glint" => SessionPlan::Glint,
            "talk" => SessionPlan::Talk(&name),
            "shift" => SessionPlan::Shift(&name),
            _ => return false,
        };
        match (self.learner.as_mut(), named(&language)) {
            (Some(l), Some(language)) => l.start(language, plan, now),
            _ => false,
        }
    }

    /// The screen to show now as JSON, or an empty text when the session is over.
    #[func]
    fn screen(&self) -> GString {
        self.with(|l| l.screen().map_or_else(GString::new, json))
    }

    /// Screens done and in all.
    #[func]
    fn position(&self) -> Vector2i {
        let (at, all) = self.learner.as_ref().map_or((0, 0), Learner::position);
        let whole = |n| i32::try_from(n).unwrap_or(i32::MAX);
        Vector2i::new(whole(at), whole(all))
    }

    #[func]
    fn finish(&mut self, id: String, now: f64, correct: bool, helped: bool, said: bool) {
        if let Some(l) = &mut self.learner
            && let Err(e) = l.finish(id, now, correct, helped, said)
        {
            godot_error!("the answer was not saved: {e}");
        }
    }

    /// Level, skills and words of the character.
    #[func]
    fn hero(&self, language: String) -> GString {
        self.with(|l| named(&language).map_or_else(GString::new, |x| json(&l.hero(x))))
    }

    /// How much the city helps: gentle, steady or bold.
    #[func]
    fn ease(&self, language: String) -> GString {
        self.with(|l| {
            named(&language)
                .and_then(|x| {
                    serde_json::to_value(l.ease(x))
                        .ok()?
                        .as_str()
                        .map(GString::from)
                })
                .unwrap_or_default()
        })
    }

    /// Quests of a unit with their state, as pairs.
    #[func]
    fn chapter(&self, unit: String) -> GString {
        self.with(|l| json(&l.chapter(&unit)))
    }

    #[func]
    fn cards(&self, unit: String) -> PackedStringArray {
        let cards = self.learner.as_ref().map(|l| l.cards(&unit));
        cards
            .unwrap_or_default()
            .iter()
            .map(GString::from)
            .collect()
    }

    #[func]
    fn challenge(&mut self, unit: String, hand: PackedStringArray, now: f64) -> bool {
        self.learner
            .as_mut()
            .is_some_and(|l| l.challenge(&unit, &strings(&hand), now))
    }

    /// Everything the duel screen shows.
    #[func]
    fn duel(&self) -> GString {
        self.with(|l| {
            l.duel().map_or_else(GString::new, |d| {
                let ((heart, goal), (at, all)) = (d.heart(), d.position());
                json(&serde_json::json!({
                    "turn": d.turn(), "order": d.order(), "hand": d.hand(), "heart": heart,
                    "goal": goal, "at": at, "all": all, "over": d.over(), "won": d.won(),
                }))
            })
        })
    }

    /// Plays a card: 1 when it fits, 0 when it does not, -1 when it cannot be played now.
    #[func]
    fn duel_card(&mut self, card: String) -> i64 {
        let duel = self.learner.as_mut().and_then(Learner::duel_mut);
        duel.and_then(|d| d.play(&card)).map_or(-1, i64::from)
    }

    #[func]
    fn duel_reply(&mut self, reply: i64) -> GString {
        let duel = self.learner.as_mut().and_then(Learner::duel_mut);
        duel.map_or_else(GString::new, |d| {
            step(d.reply(usize::try_from(reply).unwrap_or(usize::MAX)))
        })
    }

    #[func]
    fn duel_help(&mut self) -> GString {
        let duel = self.learner.as_mut().and_then(Learner::duel_mut);
        duel.map_or_else(GString::new, |d| step(d.help()))
    }

    #[func]
    fn duel_next(&mut self, id: String, now: f64, said: bool) {
        if let Some(l) = &mut self.learner
            && let Err(e) = l.duel_next(id, now, said)
        {
            godot_error!("the answer was not saved: {e}");
        }
    }

    #[func]
    fn known(&self, language: String, now: f64) -> GString {
        self.with(|l| named(&language).map_or_else(GString::new, |x| json(&l.progress(x, now))))
    }

    #[func]
    fn journey(&self, language: String) -> GString {
        self.with(|l| named(&language).map_or_else(GString::new, |x| json(&l.journey(x))))
    }

    #[func]
    fn did(&self, name: String) -> bool {
        self.learner.as_ref().is_some_and(|l| l.did(&name))
    }

    #[func]
    fn coins(&self) -> i64 {
        self.learner.as_ref().map_or(0, |l| l.coins().into())
    }

    #[func]
    fn shop() -> GString {
        json(&SHOP)
    }

    #[func]
    fn keepsakes(&self) -> GString {
        self.with(|l| json(&l.keepsakes()))
    }

    #[func]
    fn buy(&mut self, id: String, now: f64) -> bool {
        self.learner
            .as_mut()
            .is_some_and(|l| l.buy(&id, now).is_ok())
    }

    #[func]
    fn find(&mut self, id: String, now: f64) {
        if let Some(l) = &mut self.learner {
            l.find(&id, now);
        }
    }

    #[func]
    fn export(&self) -> GString {
        self.with(|l| match l.export() {
            Ok(log) => GString::from(log.as_str()),
            Err(e) => {
                godot_error!("cannot write the progress: {e}");
                GString::new()
            }
        })
    }

    /// Which sentence was said, going by the text of a speech recogniser; -1 for none of them.
    #[func]
    fn heard(spoken: String, sentences: PackedStringArray) -> i64 {
        heard(&spoken, &strings(&sentences))
            .and_then(|n| i64::try_from(n).ok())
            .unwrap_or(-1)
    }

    #[func]
    fn hide_harakat(text: String) -> GString {
        GString::from(without_harakat(&text).as_str())
    }
}

pub(crate) fn named(language: &str) -> Option<Language> {
    serde_json::from_value(language.into()).ok()
}
