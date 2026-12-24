//! Hears what the learner says, on the learner's own computer. Nothing is sent anywhere and
//! nothing is kept: the sound is gone as soon as it is text.

use whisper_rs::{FullParams, SamplingStrategy, WhisperContext, WhisperContextParameters};

/// The model wants this many samples a second.
pub const RATE: usize = 16_000;
/// The model's own window: 30 seconds are 1500 steps. Short sentences need far fewer.
const STEPS_PER_SECOND: usize = 50;

pub struct Ear(WhisperContext);

impl Ear {
    /// None when the file is not there, or this computer is too old for the recogniser.
    pub fn open(model: &str) -> Option<Self> {
        if !Self::possible(model) {
            return None;
        }
        whisper_rs::install_logging_hooks();
        WhisperContext::new_with_params(model, WhisperContextParameters::default())
            .ok()
            .map(Self)
    }

    pub fn possible(model: &str) -> bool {
        able() && std::path::Path::new(model).is_file()
    }

    /// What was said, as text. `language` is a two-letter code.
    pub fn hear(&self, samples: &[f32], language: &str) -> Option<String> {
        let mut params = FullParams::new(SamplingStrategy::Greedy { best_of: 1 });
        params.set_language(Some(language));
        params.set_no_context(true);
        params.set_single_segment(true);
        params.set_suppress_nst(true);
        params.set_print_special(false);
        params.set_print_progress(false);
        params.set_print_realtime(false);
        params.set_print_timestamps(false);
        // Threads wait for each other, so it is slower with more of them than there are free cores;
        // the game itself needs one or two.
        let threads = std::thread::available_parallelism().map_or(1, |n| (n.get() / 2).clamp(1, 4));
        params.set_n_threads(i32::try_from(threads).ok()?);
        let steps = (samples.len() * STEPS_PER_SECOND / RATE + 128).min(1500);
        params.set_audio_ctx(i32::try_from(steps).ok()?);
        // Anything shorter than a second is refused, so silence is added.
        let mut sound = samples.to_vec();
        sound.resize(samples.len().max(RATE) + RATE / 4, 0.0);
        let mut state = self.0.create_state().ok()?;
        state.full(params, &sound).ok()?;
        let text: String = (0..state.full_n_segments())
            .filter_map(|n| Some(state.get_segment(n)?.to_str_lossy().ok()?.into_owned()))
            .collect();
        Some(text.trim().to_owned())
    }
}

/// The recogniser is built for processors from about 2013 on.
fn able() -> bool {
    #[cfg(target_arch = "x86_64")]
    return std::arch::is_x86_feature_detected!("avx2")
        && std::arch::is_x86_feature_detected!("fma")
        && std::arch::is_x86_feature_detected!("f16c");
    #[cfg(not(target_arch = "x86_64"))]
    true
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Moment {
    /// Nobody has spoken yet.
    Waiting,
    Speaking,
    /// A sentence came to its end.
    Done,
    /// Nobody spoke for a long time.
    Silent,
}

/// Collects sound from a microphone until one sentence is over.
pub struct Listener {
    rate: usize,
    sound: Vec<f32>,
    block: Vec<f32>,
    floor: f32,
    level: f32,
    spoken: usize,
    quiet: usize,
    start: usize,
}

/// Loudness is judged this often.
const BLOCKS_PER_SECOND: usize = 33;
const GIVE_UP: usize = 6 * BLOCKS_PER_SECOND;
const LONGEST: usize = 10 * BLOCKS_PER_SECOND;
/// A pause inside a sentence is shorter than this; learners search for words.
const PAUSE: usize = BLOCKS_PER_SECOND * 11 / 10;
const SHORTEST: usize = BLOCKS_PER_SECOND / 5;

impl Listener {
    pub fn new(rate: usize) -> Self {
        Self {
            rate: rate.max(RATE),
            sound: Vec::new(),
            block: Vec::new(),
            floor: 0.02,
            level: 0.0,
            spoken: 0,
            quiet: 0,
            start: 0,
        }
    }

    pub fn push(&mut self, sound: &[f32]) -> Moment {
        for s in sound {
            self.block.push(*s);
            if self.block.len() >= self.rate / BLOCKS_PER_SECOND {
                self.judge();
            }
        }
        self.moment()
    }

    fn judge(&mut self) {
        let block = std::mem::take(&mut self.block);
        let loud = (block.iter().map(|s| s * s).sum::<f32>() / block.len().max(1) as f32).sqrt();
        self.level = loud;
        if loud > (self.floor * 3.0).max(0.006) {
            self.spoken += 1;
            self.quiet = 0;
            // The room is learned slowly, so a long vowel is not taken for the room.
            self.floor = self.floor.max(1e-4) * 1.004;
        } else {
            self.quiet += 1;
            self.floor = self.floor * 0.9 + loud * 0.1;
            if self.spoken < SHORTEST {
                self.spoken = 0;
                // Half a second before the first word is kept.
                self.start = self.sound.len().saturating_sub(self.rate / 2);
            }
        }
        self.sound.extend(block);
    }

    pub fn moment(&self) -> Moment {
        let blocks = self.sound.len() * BLOCKS_PER_SECOND / self.rate;
        match self.spoken {
            n if n >= SHORTEST && (self.quiet >= PAUSE || blocks >= LONGEST) => Moment::Done,
            n if n >= SHORTEST => Moment::Speaking,
            _ if blocks >= GIVE_UP => Moment::Silent,
            _ => Moment::Waiting,
        }
    }

    /// How loud it is just now, from 0 to 1, for the picture of a microphone.
    pub fn level(&self) -> f32 {
        (self.level * 8.0).min(1.0)
    }

    /// The sentence at the model's own rate, brought to an even loudness.
    pub fn sentence(&self) -> Vec<f32> {
        let sound = self.sound.get(self.start..).unwrap_or_default();
        let step = self.rate as f64 / RATE as f64;
        let count = (sound.len() as f64 / step) as usize;
        let mut out: Vec<f32> = (0..count)
            .map(|n| {
                let from = (n as f64 * step) as usize;
                let to = (((n + 1) as f64 * step) as usize).clamp(from + 1, sound.len().max(1));
                let part = sound.get(from..to).unwrap_or_default();
                part.iter().sum::<f32>() / part.len().max(1) as f32
            })
            .collect();
        let peak = out.iter().fold(0.0_f32, |a, s| a.max(s.abs()));
        if peak > 1e-4 {
            for s in &mut out {
                *s *= 0.7 / peak;
            }
        }
        out
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Sound like a voice for `seconds`, at 48000 samples a second.
    fn tone(seconds: f64, loud: f32) -> Vec<f32> {
        (0..(seconds * 48_000.0) as usize)
            .map(|n| (n as f32 * 0.03).sin() * loud)
            .collect()
    }

    #[test]
    fn a_sentence_ends_after_a_pause_but_not_between_words() {
        let mut l = Listener::new(48_000);
        assert_eq!(l.push(&tone(0.6, 0.001)), Moment::Waiting);
        assert_eq!(l.push(&tone(0.8, 0.2)), Moment::Speaking);
        assert_eq!(l.push(&tone(0.7, 0.001)), Moment::Speaking);
        assert_eq!(l.push(&tone(0.6, 0.2)), Moment::Speaking);
        assert_eq!(l.push(&tone(1.3, 0.001)), Moment::Done);
    }

    #[test]
    fn silence_and_a_click_are_no_sentence() {
        let mut l = Listener::new(48_000);
        l.push(&tone(1.0, 0.001));
        l.push(&tone(0.05, 0.5));
        assert_eq!(l.push(&tone(2.0, 0.001)), Moment::Waiting);
        assert_eq!(l.push(&tone(4.0, 0.001)), Moment::Silent);
    }

    #[test]
    fn a_noisy_room_does_not_go_on_for_ever() {
        let mut l = Listener::new(48_000);
        assert_eq!(l.push(&tone(11.0, 0.1)), Moment::Done);
    }

    #[test]
    fn the_sentence_has_the_models_rate_and_an_even_loudness() {
        let mut l = Listener::new(48_000);
        l.push(&tone(3.0, 0.001));
        l.push(&tone(1.0, 0.05));
        l.push(&tone(1.2, 0.001));
        let s = l.sentence();
        let seconds = s.len() as f64 / RATE as f64;
        assert!((2.4..3.0).contains(&seconds), "{seconds}");
        let peak = s.iter().fold(0.0_f32, |a, x| a.max(x.abs()));
        assert!((peak - 0.7).abs() < 0.01, "{peak}");
    }

    #[test]
    fn no_model_means_no_ears() {
        assert!(Ear::open("nowhere.bin").is_none());
    }
}
