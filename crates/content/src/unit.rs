use serde::{Deserialize, Serialize};
use thiserror::Error;

use crate::{Level, Mood};

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Language {
    English,
    Arabic,
    German,
    French,
    Mandarin,
}

#[derive(Debug, Clone, Copy, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Speaker {
    #[default]
    Persona,
    Companion,
}

/// `Draft` never ships. `PublishedAi` has passed every gate in SPEC section 6.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Status {
    Draft,
    PublishedAi,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Unit {
    pub id: String,
    pub language: Language,
    pub status: Status,
    pub level: Level,
    pub title: String,
    /// What the learner can do afterwards.
    pub goal: String,
    /// Fixed fictional speaker of this language.
    pub persona: String,
    /// Second fixed voice. It plays the learner's part, so replies can be heard as well.
    pub companion: String,
    pub items: Vec<Item>,
    pub note: Note,
    pub story: Story,
    pub place: Place,
    pub exercises: Vec<Exercise>,
    pub dialog: Dialog,
    /// People of the city who speak in `talks` and `job`.
    #[serde(default)]
    pub citizens: Vec<Citizen>,
    /// Short conversations that open something in the city.
    #[serde(default)]
    pub talks: Vec<Talk>,
    pub job: Option<Job>,
    /// The chapter: what there is to do in the city, in order.
    #[serde(default)]
    pub quests: Vec<Quest>,
    /// Phrases that can be played in a duel once they are mastered.
    #[serde(default)]
    pub cards: Vec<Card>,
    /// The big conversation that closes the chapter.
    pub duel: Option<Duel>,
    /// What the persona calls out while walking along.
    #[serde(default)]
    pub calls: Vec<Call>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum QuestKind {
    /// The part of the unit's lessons with the number `part`.
    Lesson,
    /// The talk with the name `target`.
    Talk,
    /// One shift of the unit's job.
    Shift,
    Duel,
}

/// One entry of the journal. Doing it brings the colours back to `place`.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Quest {
    pub id: String,
    pub kind: QuestKind,
    #[serde(default)]
    pub target: String,
    #[serde(default)]
    pub part: usize,
    pub title: String,
    /// Indonesian: what to do and why it matters in the story.
    pub text: String,
    pub place: String,
    /// Quests that have to be done before.
    #[serde(default)]
    pub needs: Vec<String>,
    /// Not needed to finish the chapter.
    #[serde(default)]
    pub optional: bool,
}

/// What someone does with a phrase. A card only helps in the moment that it is made for.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Moment {
    Greet,
    Name,
    Origin,
    Ask,
    Request,
    Thank,
    Leave,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Card {
    pub id: String,
    pub text: String,
    pub reading: Option<String>,
    pub meaning: String,
    pub moment: Moment,
    /// Indonesian: when to use the phrase.
    pub tip: String,
    /// Mastering any one of these, by its name in the log, gives the card.
    pub from: Vec<String>,
}

/// A conversation with somebody whose heart has to be opened. Its sentences are new, so it shows
/// what the learner can do without having practised them (E6).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Duel {
    pub citizen: String,
    pub title: String,
    pub goal: String,
    pub scene: String,
    /// How much of the heart has to open.
    pub heart: u32,
    /// Said when an answer does not fit, and when one does.
    pub puzzled: Call,
    pub pleased: Call,
    /// Indonesian: what happens after winning, and after not quite winning.
    pub won: String,
    pub lost: String,
    pub turns: Vec<DuelTurn>,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct DuelTurn {
    pub id: String,
    pub text: String,
    pub reading: Option<String>,
    pub meaning: String,
    /// Absent while the speaker keeps their distance.
    pub mood: Option<Mood>,
    pub moment: Option<Moment>,
    pub hint: String,
    /// Exactly one of them fits. The others say why they do not.
    pub replies: Vec<DuelReply>,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct DuelReply {
    pub text: String,
    pub reading: Option<String>,
    pub meaning: String,
    pub slip: Option<String>,
}

/// A short line without an answer.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Call {
    pub id: String,
    pub text: String,
    pub reading: Option<String>,
    pub meaning: String,
    pub mood: Mood,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Citizen {
    pub id: String,
    pub name: String,
    /// Indonesian, for example "penjual roti".
    pub role: String,
    /// Recorded voice in `content/voices`.
    pub voice: String,
    /// How that voice was described to the speech model.
    pub sounds: String,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Talk {
    pub id: String,
    pub citizen: String,
    /// Indonesian name of the errand.
    pub title: String,
    /// Indonesian: what the learner wants to reach.
    pub goal: String,
    /// What the city gives afterwards, for example "bike".
    pub gives: Option<String>,
    pub dialog: Dialog,
}

/// Work in the city: customers order, the learner listens and brings it (E3).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Job {
    pub title: String,
    /// Indonesian explanation.
    pub text: String,
    pub goods: Vec<Object>,
    pub orders: Vec<Order>,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Order {
    pub id: String,
    pub citizen: String,
    pub text: String,
    pub reading: Option<String>,
    pub meaning: String,
    pub mood: Mood,
    /// Ids of the goods to bring.
    pub wants: Vec<String>,
}

/// One short grammar or usage explanation.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Note {
    /// Shown right after this item is met for the first time.
    pub item: String,
    pub title: String,
    pub body: String,
}

/// A short true story about the place or its customs, followed by one question.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Story {
    pub title: String,
    /// Indonesian paragraphs.
    pub text: Vec<String>,
    /// A real photograph. Without one the page shows its own scene.
    pub photo: Option<Photo>,
    /// Pages that support what the text claims.
    pub sources: Vec<Source>,
    pub question: Question,
}

/// The part of the city that a unit opens.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Place {
    pub district: String,
    /// Famous buildings that can be seen from far away.
    pub sights: Vec<Fact>,
    /// Small things to discover.
    pub secrets: Vec<Fact>,
    /// Things in the rooms that say their own name when they are touched.
    pub objects: Vec<Object>,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Fact {
    pub id: String,
    pub name: String,
    pub text: String,
    /// Pages that support what the text claims.
    pub sources: Vec<Source>,
}

/// HYPOTHESIS: meeting a few words in passing helps later units. They are never tested or counted.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Object {
    pub id: String,
    pub text: String,
    pub reading: Option<String>,
    pub meaning: String,
    /// Dictionary forms that evals/check_sources.py looks up.
    pub words: Vec<String>,
}

/// Everything a free licence asks to be named next to the picture.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Photo {
    pub file: String,
    pub alt: String,
    pub author: String,
    pub license: String,
    pub license_url: String,
    pub source: String,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Source {
    pub name: String,
    pub url: String,
}

/// Multiple choice in Indonesian.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Question {
    pub prompt: String,
    pub options: Vec<String>,
    pub answer: String,
    pub hint: String,
    pub why: String,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Item {
    pub id: String,
    pub text: String,
    /// Pinyin or transliteration.
    pub reading: Option<String>,
    pub meaning: String,
    /// Named in words, for example "Fusha", "Levant", "santai", "resmi".
    pub variety: String,
    /// Sentences the learner says about themselves are not spoken by the persona.
    #[serde(default)]
    pub speaker: Speaker,
    /// Set for example sentences, absent for words taught on their own.
    pub mood: Option<Mood>,
    /// Dictionary forms that evals/check_sources.py looks up.
    pub words: Vec<String>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Kind {
    Choose,
    Order,
    Type,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Exercise {
    pub id: String,
    pub item: String,
    pub kind: Kind,
    /// Indonesian instruction.
    pub prompt: String,
    /// Sentence in the target language, shown on its own line so that right-to-left text and
    /// gaps keep their order. `___` marks the gap.
    pub context: Option<String>,
    /// Choices for `Choose`, tiles for `Order`, empty for `Type`.
    #[serde(default)]
    pub options: Vec<String>,
    /// The options are Indonesian instead of the target language.
    #[serde(default)]
    pub options_indonesian: bool,
    /// Every accepted answer; the first one is shown.
    pub answers: Vec<String>,
    pub hint: String,
    pub why: String,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Dialog {
    pub scene: String,
    pub start: String,
    pub nodes: Vec<Node>,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Node {
    pub id: String,
    pub text: String,
    pub reading: Option<String>,
    pub meaning: String,
    pub mood: Mood,
    /// Empty when the conversation ends here.
    #[serde(default)]
    pub replies: Vec<Reply>,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Reply {
    pub text: String,
    pub reading: Option<String>,
    pub meaning: String,
    pub mood: Mood,
    pub next: String,
    /// Indonesian: why this does not fit here. The conversation goes on all the same.
    pub slip: Option<String>,
}

#[derive(Debug, Error)]
pub enum UnitError {
    #[error("cannot read unit: {0}")]
    Parse(#[from] toml::de::Error),
    #[error("{unit}: {problems}", problems = problems.join("; "))]
    Invalid { unit: String, problems: Vec<String> },
}

impl Unit {
    pub fn parse(source: &str) -> Result<Self, UnitError> {
        let unit: Self = toml::from_str(source)?;
        let problems = crate::validate(&unit);
        if problems.is_empty() {
            Ok(unit)
        } else {
            Err(UnitError::Invalid {
                unit: unit.id,
                problems,
            })
        }
    }
}
