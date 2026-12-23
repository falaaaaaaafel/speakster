use serde::{Deserialize, Serialize};

/// CEFR level of a unit, in teaching order.
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Serialize, Deserialize)]
pub enum Level {
    A1,
    A2,
    B1,
}

/// How a recorded line is adapted to a level. Every level uses the same recording, so the learner
/// hears the same performance at each speed. `B1` is the recording itself.
#[derive(Debug, Clone, Copy, PartialEq, Serialize)]
pub struct Pace {
    /// Length of the speech compared with the natural recording.
    pub stretch: f64,
    /// Shortest silence between sentences; 0 keeps the speaker's own pauses.
    pub pause_ms: u32,
}

impl Level {
    /// HYPOTHESIS: pauses carry most of the help and speech slows only a little (SPEC section 8).
    pub fn pace(self) -> Pace {
        let (stretch, pause_ms) = match self {
            Self::A1 => (1.2, 500),
            Self::A2 => (1.1, 350),
            Self::B1 => (1.0, 0),
        };
        Pace { stretch, pause_ms }
    }
}

/// What the speaker feels in a line. A word taught on its own has no mood and is read neutrally.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Mood {
    Friendly,
    Happy,
    Surprised,
    Sorry,
    Hesitant,
    Disappointed,
    Excited,
    Teasing,
    Joking,
    Reserved,
}

impl Mood {
    pub const ALL: [Self; 10] = [
        Self::Friendly,
        Self::Happy,
        Self::Surprised,
        Self::Sorry,
        Self::Hesitant,
        Self::Disappointed,
        Self::Excited,
        Self::Teasing,
        Self::Joking,
        Self::Reserved,
    ];

    /// First level where learners meet this mood.
    pub fn level(self) -> Level {
        match self {
            Self::Friendly | Self::Happy | Self::Surprised | Self::Sorry => Level::A1,
            Self::Hesitant | Self::Disappointed | Self::Excited => Level::A2,
            Self::Teasing | Self::Joking | Self::Reserved => Level::B1,
        }
    }

    /// Indonesian name shown to people.
    pub fn label(self) -> &'static str {
        match self {
            Self::Friendly => "Ramah",
            Self::Happy => "Senang",
            Self::Surprised => "Kaget",
            Self::Sorry => "Minta maaf",
            Self::Hesitant => "Ragu",
            Self::Disappointed => "Kecewa",
            Self::Excited => "Antusias",
            Self::Teasing => "Menyindir",
            Self::Joking => "Bercanda",
            Self::Reserved => "Sungkan",
        }
    }

    /// Style direction for the speech model. It must not contain brackets, which end the direction.
    pub fn direction(self) -> &'static str {
        match self {
            Self::Friendly => "warm and friendly, clear and unhurried, with a light smile",
            Self::Happy => "overjoyed, very cheerful and excited, with a big smile",
            Self::Surprised => "shocked and amazed, voice suddenly rising",
            Self::Sorry => "sad and deeply sorry, close to tears, quiet and slow",
            Self::Hesitant => "hesitant and unsure",
            Self::Disappointed => "disappointed, low energy, falling tone",
            Self::Excited => "enthusiastic, fast, high energy",
            Self::Teasing => "ironic and playful, meaning the opposite",
            Self::Joking => "amused and joking, close to laughing",
            Self::Reserved => "polite and reserved, reluctant to impose, soft",
        }
    }
}

/// Direction for words taught on their own.
pub const NEUTRAL: &str = "neutral, clear and careful pronunciation";
