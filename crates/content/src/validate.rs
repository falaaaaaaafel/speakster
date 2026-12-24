use std::collections::BTreeSet;

use crate::{
    Dialog, Exercise, Kind, LanguagePack, Match, Mood, Object, Place, Source, Story, Unit, compare,
};

/// Returns every problem found, so an author can fix them in one pass.
pub fn validate(unit: &Unit) -> Vec<String> {
    let mut problems = Vec::new();
    let pack = unit.language.pack();
    let items = unique(
        "item",
        unit.items.iter().map(|i| i.id.as_str()),
        &mut problems,
    );
    unique(
        "exercise",
        unit.exercises.iter().map(|e| e.id.as_str()),
        &mut problems,
    );

    for item in &unit.items {
        if item.words.is_empty() {
            problems.push(format!("item {} names no dictionary words", item.id));
        }
        if pack.needs_reading && item.reading.is_none() {
            problems.push(format!("item {} needs a reading", item.id));
        }
        if !item.text.chars().any(pack.in_script) {
            problems.push(format!(
                "item {} is not in the script of the language",
                item.id
            ));
        }
        if !unit.exercises.iter().any(|e| e.item == item.id) {
            problems.push(format!("item {} is never practised", item.id));
        }
    }
    for exercise in &unit.exercises {
        if !items.contains(exercise.item.as_str()) {
            problems.push(format!(
                "exercise {} uses unknown item {}",
                exercise.id, exercise.item
            ));
        }
        check_exercise(exercise, &mut problems);
    }
    if !items.contains(unit.note.item.as_str()) {
        problems.push(format!("the note explains unknown item {}", unit.note.item));
    }
    check_story(&unit.story, &mut problems);
    check_place(&unit.place, &pack, &mut problems);
    check_dialog(&unit.dialog, &pack, &mut problems);
    check_city(unit, &pack, &mut problems);
    check_moods(unit, &mut problems);
    problems
}

fn web(url: &str) -> bool {
    url.starts_with("https://")
}

fn sourced(sources: &[Source]) -> bool {
    !sources.is_empty() && sources.iter().all(|s| web(&s.url))
}

fn check_place(place: &Place, pack: &LanguagePack, problems: &mut Vec<String>) {
    let facts = || place.sights.iter().chain(&place.secrets);
    unique("place", facts().map(|f| f.id.as_str()), problems);
    unique(
        "object",
        place.objects.iter().map(|o| o.id.as_str()),
        problems,
    );
    if place.sights.is_empty() || place.secrets.is_empty() || place.objects.is_empty() {
        problems.push("the place needs sights, secrets and objects".into());
    }
    for fact in facts().filter(|f| !sourced(&f.sources)) {
        problems.push(format!("{} needs sources with a web address", fact.id));
    }
    check_objects(&place.objects, pack, problems);
}

fn check_objects(objects: &[Object], pack: &LanguagePack, problems: &mut Vec<String>) {
    for o in objects {
        let readable = o.reading.is_some() || !pack.needs_reading;
        if o.words.is_empty() || !readable || !o.text.chars().any(pack.in_script) {
            problems.push(format!(
                "object {} needs dictionary words, a reading and the right script",
                o.id
            ));
        }
    }
}

fn check_story(story: &Story, problems: &mut Vec<String>) {
    if story.text.is_empty() {
        problems.push("the story has no text".into());
    }
    if !sourced(&story.sources) {
        problems.push("the story needs sources with a web address".into());
    }
    if let Some(p) = &story.photo {
        let named = [&p.file, &p.alt, &p.author, &p.license];
        if named.iter().any(|s| s.trim().is_empty()) || !web(&p.source) || !web(&p.license_url) {
            problems.push("the story photo needs a description and full credit".into());
        }
    }
    let q = &story.question;
    let right = q.options.iter().filter(|o| **o == q.answer).count();
    if q.options.len() < 3 || right != 1 {
        problems.push("the story question needs three options and one right answer".into());
    }
    if q.hint.to_lowercase().contains(&q.answer.to_lowercase()) {
        problems.push("the story hint gives the answer away".into());
    }
}

fn check_moods(unit: &Unit, problems: &mut Vec<String>) {
    let mut early = |place: &str, mood: Mood| {
        if mood.level() > unit.level {
            problems.push(format!(
                "{place} sounds {mood:?}, which starts at {:?}",
                mood.level()
            ));
        }
    };
    for node in dialogs(unit).flat_map(|d| &d.nodes) {
        early(&format!("dialog node {}", node.id), node.mood);
        for reply in &node.replies {
            early(&format!("a reply to {}", node.id), reply.mood);
        }
    }
    for order in unit.job.iter().flat_map(|j| &j.orders) {
        early(&format!("order {}", order.id), order.mood);
    }
    for item in &unit.items {
        if let Some(mood) = item.mood {
            early(&format!("item {}", item.id), mood);
        }
    }
    for item in &unit.items {
        let sentence = item.text.ends_with(['.', '?', '؟', '。', '？']);
        if sentence != item.mood.is_some() {
            problems.push(format!(
                "item {}: sentences need a mood, single words must not have one",
                item.id
            ));
        }
    }
}

fn unique<'a>(
    what: &str,
    ids: impl Iterator<Item = &'a str>,
    problems: &mut Vec<String>,
) -> BTreeSet<&'a str> {
    let mut seen = BTreeSet::new();
    for id in ids {
        if !seen.insert(id) {
            problems.push(format!("{what} {id} appears twice"));
        }
    }
    seen
}

fn check_exercise(e: &Exercise, problems: &mut Vec<String>) {
    let Some(first) = e.answers.first() else {
        problems.push(format!("exercise {} has no answer", e.id));
        return;
    };
    match e.kind {
        Kind::Choose => {
            let right = e
                .options
                .iter()
                .filter(|o| compare(o, &e.answers) == Match::Exact)
                .count();
            if right != 1 {
                problems.push(format!("exercise {} has {right} correct options", e.id));
            }
            if e.options.len() < 3 {
                problems.push(format!("exercise {} needs at least three options", e.id));
            }
        }
        Kind::Order => {
            // Joined without spaces, so the same rule works for Mandarin.
            let letters = |s: &str| {
                let mut v: Vec<char> = s.chars().filter(|c| c.is_alphabetic()).collect();
                v.sort_unstable();
                v
            };
            let tiles = letters(&e.options.concat().to_lowercase());
            if e.answers
                .iter()
                .any(|a| letters(&a.to_lowercase()) != tiles)
            {
                problems.push(format!(
                    "exercise {}: tiles do not build every answer",
                    e.id
                ));
            }
        }
        Kind::Type => {
            if !e.options.is_empty() {
                problems.push(format!("exercise {} is typed but has options", e.id));
            }
        }
    }
    if e.prompt.contains("___") {
        problems.push(format!(
            "exercise {}: put the gap in `context`, not in the prompt",
            e.id
        ));
    }
    let hint = e.hint.to_lowercase();
    if first.chars().count() > 3 && hint.contains(&first.to_lowercase()) {
        problems.push(format!("exercise {}: the hint gives the answer away", e.id));
    }
}

/// Every conversation of the unit: with the persona first, then with the citizens.
fn dialogs(unit: &Unit) -> impl Iterator<Item = &Dialog> {
    std::iter::once(&unit.dialog).chain(unit.talks.iter().map(|t| &t.dialog))
}

fn check_city(unit: &Unit, pack: &LanguagePack, problems: &mut Vec<String>) {
    let people = unique(
        "citizen",
        unit.citizens.iter().map(|c| c.id.as_str()),
        problems,
    );
    unique("talk", unit.talks.iter().map(|t| t.id.as_str()), problems);
    for talk in &unit.talks {
        if !people.contains(talk.citizen.as_str()) {
            problems.push(format!("talk {} is with nobody we know", talk.id));
        }
        check_dialog(&talk.dialog, pack, problems);
    }
    let Some(job) = &unit.job else { return };
    let goods = unique("good", job.goods.iter().map(|g| g.id.as_str()), problems);
    unique("order", job.orders.iter().map(|o| o.id.as_str()), problems);
    for order in &job.orders {
        let known = order.wants.iter().all(|w| goods.contains(w.as_str()));
        if order.wants.is_empty() || !known || !people.contains(order.citizen.as_str()) {
            problems.push(format!(
                "order {} needs known goods and a known citizen",
                order.id
            ));
        }
        if pack.needs_reading && order.reading.is_none() {
            problems.push(format!("order {} needs a reading", order.id));
        }
    }
    check_objects(&job.goods, pack, problems);
}

fn check_dialog(dialog: &Dialog, pack: &LanguagePack, problems: &mut Vec<String>) {
    for node in &dialog.nodes {
        let unread = node.reading.is_none() || node.replies.iter().any(|r| r.reading.is_none());
        if pack.needs_reading && unread {
            problems.push(format!(
                "dialog node {} or one of its replies needs a reading",
                node.id
            ));
        }
        if !node.replies.is_empty() && node.replies.iter().all(|r| r.slip.is_some()) {
            problems.push(format!("dialog node {} has no fitting reply", node.id));
        }
    }
    let ids = unique(
        "dialog node",
        dialog.nodes.iter().map(|n| n.id.as_str()),
        problems,
    );
    let mut reached = BTreeSet::new();
    let mut open = vec![dialog.start.as_str()];
    while let Some(id) = open.pop() {
        if !ids.contains(id) {
            problems.push(format!("dialog leads to unknown node {id}"));
        } else if reached.insert(id) {
            let node = dialog.nodes.iter().filter(|n| n.id == id);
            open.extend(node.flat_map(|n| n.replies.iter().map(|r| r.next.as_str())));
        }
    }
    for id in ids.difference(&reached) {
        problems.push(format!("dialog node {id} can never be reached"));
    }
    if !dialog.nodes.iter().any(|n| n.replies.is_empty()) {
        problems.push("dialog never ends".into());
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::Level;

    fn unit() -> Unit {
        Unit::parse(include_str!("../../../content/a1-01/german.toml")).expect("valid unit")
    }

    #[test]
    fn moods_wait_for_their_level() {
        let mut unit = unit();
        unit.dialog.nodes[0].mood = Mood::Teasing;
        unit.dialog.nodes[1].replies[0].mood = Mood::Hesitant;
        assert_eq!(validate(&unit).len(), 2);
        unit.level = Level::A2;
        assert_eq!(validate(&unit).len(), 1);
        unit.level = Level::B1;
        assert!(validate(&unit).is_empty());
    }

    #[test]
    fn a_story_needs_sources_credit_and_one_right_answer() {
        let mut unit = unit();
        unit.story.sources.clear();
        unit.story.question.answer = "none of these".into();
        unit.story.photo = Some(crate::Photo {
            file: "x.webp".into(),
            alt: "A harbour".into(),
            author: String::new(),
            license: "CC BY 4.0".into(),
            license_url: "https://creativecommons.org/licenses/by/4.0/".into(),
            source: "https://example.org/".into(),
        });
        assert_eq!(validate(&unit).len(), 3);
    }

    #[test]
    fn a_place_needs_sources_and_words() {
        let mut unit = unit();
        unit.place.secrets[0].sources[0].url = "book".into();
        unit.place.objects[1].words.clear();
        unit.place.objects[2].id = unit.place.objects[3].id.clone();
        assert_eq!(validate(&unit).len(), 3);
        unit.place.sights.clear();
        assert_eq!(validate(&unit).len(), 4);
    }

    #[test]
    fn citizens_talks_and_orders_must_fit_together() {
        let mut unit = unit();
        let citizen = crate::Citizen {
            id: "anna".into(),
            name: "Anna".into(),
            role: "penjual roti".into(),
            voice: "de_anna".into(),
            sounds: "a friendly woman of about 50".into(),
        };
        let talk = crate::Talk {
            id: "hello".into(),
            citizen: "anna".into(),
            title: "Menyapa".into(),
            goal: "Sapa dia".into(),
            gives: None,
            dialog: unit.dialog.clone(),
        };
        let order = crate::Order {
            id: "one".into(),
            citizen: "anna".into(),
            text: "Ein Brot, bitte.".into(),
            reading: None,
            meaning: "Satu roti, tolong.".into(),
            mood: Mood::Friendly,
            wants: vec![unit.place.objects[0].id.clone()],
        };
        unit.citizens = vec![citizen];
        unit.talks = vec![talk];
        unit.job = Some(crate::Job {
            title: "Kerja".into(),
            text: "Bawa pesanannya".into(),
            goods: unit.place.objects.clone(),
            orders: vec![order],
        });
        assert_eq!(validate(&unit), Vec::<String>::new());
        unit.talks[0].citizen = "nobody".into();
        for reply in &mut unit.talks[0].dialog.nodes[0].replies {
            reply.slip = Some("Terlalu santai".into());
        }
        unit.job.as_mut().unwrap().orders[0].wants[0] = "moon".into();
        assert_eq!(validate(&unit).len(), 3);
    }

    #[test]
    fn sentences_have_a_mood_and_single_words_do_not() {
        let mut unit = unit();
        let word = unit.items.iter().position(|i| i.id == "hallo").unwrap();
        let sentence = unit.items.iter().position(|i| i.id == "woher").unwrap();
        unit.items[word].mood = Some(Mood::Happy);
        unit.items[sentence].mood = None;
        assert_eq!(validate(&unit).len(), 2);
    }
}
