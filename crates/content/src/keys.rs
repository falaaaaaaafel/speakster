use std::collections::BTreeSet;

use crate::{Exercise, Kind, Unit, without_harakat};

/// Enough wrong letters that the right ones do not stand out.
const KEYS: usize = 10;

/// Letters to tap for a typed exercise, because many phones lack the keyboard for the language.
/// None are needed when an answer in Latin letters, such as pinyin, is accepted too.
pub fn keys(unit: &Unit, exercise: &Exercise) -> Vec<String> {
    let pack = unit.language.pack();
    if exercise.kind != Kind::Type {
        return Vec::new();
    }
    let answers: Vec<_> = exercise
        .answers
        .iter()
        .map(|a| script(a, pack.in_script))
        .collect();
    let mut letters: BTreeSet<char> = pack.special_letters.chars().collect();
    if pack.needs_reading && answers.iter().all(|a| !a.is_empty()) {
        letters.extend(answers.concat());
        let others = unit
            .items
            .iter()
            .flat_map(|i| script(&i.text, pack.in_script));
        for c in others {
            if letters.len() < KEYS {
                letters.insert(c);
            }
        }
    }
    // Alphabetical, so the order says nothing about the answer.
    letters.into_iter().map(String::from).collect()
}

fn script(text: &str, inside: fn(char) -> bool) -> Vec<char> {
    without_harakat(text)
        .chars()
        .filter(|c| inside(*c))
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::{Match, compare};

    #[test]
    fn tapped_letters_are_enough_for_an_arabic_answer() {
        let source = include_str!("../../../content/a1-01/arabic.toml");
        let unit = Unit::parse(source).expect("valid unit");
        let typed = unit.exercises.iter().filter(|e| e.kind == Kind::Type);
        for e in typed {
            let keys = keys(&unit, e);
            let bare = without_harakat(&e.answers[0]);
            let tapped: String = bare
                .chars()
                .filter(|c| keys.contains(&c.to_string()))
                .collect();
            assert_eq!(compare(&tapped, &e.answers), Match::Exact, "{}", e.id);
            assert_eq!(keys.len(), KEYS);
        }
    }

    #[test]
    fn pinyin_needs_no_extra_letters() {
        let source = include_str!("../../../content/a1-01/mandarin.toml");
        let unit = Unit::parse(source).expect("valid unit");
        assert!(unit.exercises.iter().all(|e| keys(&unit, e).is_empty()));
    }

    #[test]
    fn latin_languages_only_offer_their_special_letters() {
        let source = include_str!("../../../content/a1-01/german.toml");
        let unit = Unit::parse(source).expect("valid unit");
        let typed = unit.exercises.iter().find(|e| e.kind == Kind::Type);
        assert_eq!(
            keys(&unit, typed.expect("a typed exercise")).concat(),
            "ßäöü"
        );
    }
}
