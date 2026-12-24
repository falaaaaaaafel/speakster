//! The microphone for Godot: the game pushes sound in, and asks later what was said.

use std::sync::mpsc::{Receiver, TryRecvError, channel};
use std::sync::{Arc, OnceLock};

use ears::{Ear, Listener, Moment};
use godot::prelude::*;

use crate::named;

#[derive(GodotClass)]
#[class(init)]
struct Hearing {
    model: String,
    /// Reading the model takes a moment, so it happens once and beside the game.
    ear: Arc<OnceLock<Option<Ear>>>,
    listener: Option<Listener>,
    answer: Option<Receiver<String>>,
}

#[godot_api]
impl Hearing {
    /// Whether speech can be recognised on this computer with this model.
    #[func]
    fn open(&mut self, model: String) -> bool {
        let there = Ear::possible(&model);
        self.model = model;
        there
    }

    /// Begins a new sentence. `rate` is how many samples a second will be pushed.
    #[func]
    fn start(&mut self, rate: i64) {
        self.listener = Some(Listener::new(usize::try_from(rate).unwrap_or(48_000)));
        self.answer = None;
        let (ear, model) = (Arc::clone(&self.ear), self.model.clone());
        std::thread::spawn(move || {
            ear.get_or_init(|| Ear::open(&model));
        });
    }

    /// Takes in sound. Says "waiting", "speaking", "done" or "silent".
    #[func]
    fn push(&mut self, frames: PackedVector2Array) -> GString {
        let mono: Vec<f32> = frames
            .as_slice()
            .iter()
            .map(|f| (f.x + f.y) / 2.0)
            .collect();
        let moment = self.listener.as_mut().map(|l| l.push(&mono));
        GString::from(match moment {
            Some(Moment::Speaking) => "speaking",
            Some(Moment::Done) => "done",
            Some(Moment::Silent) => "silent",
            _ => "waiting",
        })
    }

    #[func]
    fn level(&self) -> f32 {
        self.listener.as_ref().map_or(0.0, Listener::level)
    }

    /// Turns the sentence into text, beside the game. The sound itself is let go.
    #[func]
    fn think(&mut self, language: String) {
        let (Some(listener), Some(language)) = (self.listener.take(), named(&language)) else {
            return;
        };
        let (send, receive) = channel();
        self.answer = Some(receive);
        let (ear, model) = (Arc::clone(&self.ear), self.model.clone());
        std::thread::spawn(move || {
            let code = language.pack().tag.split('-').next().unwrap_or_default();
            let ear = ear.get_or_init(|| Ear::open(&model)).as_ref();
            let text = ear.and_then(|e| e.hear(&listener.sentence(), code));
            // Nobody waits any more when the talk was left; that is fine.
            let _ = send.send(text.unwrap_or_default());
        });
    }

    /// What was said; null while it is still being worked out.
    #[func]
    fn text(&mut self) -> Variant {
        match self.answer.as_ref().map(Receiver::try_recv) {
            Some(Err(TryRecvError::Empty)) => Variant::nil(),
            Some(Ok(text)) => {
                self.answer = None;
                GString::from(text.as_str()).to_variant()
            }
            _ => GString::new().to_variant(),
        }
    }
}
