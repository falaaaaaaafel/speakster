use serde::Serialize;
use unicode_normalization::UnicodeNormalization;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Match {
    Exact,
    /// Right letters, but accents, umlauts or tone marks are missing or different.
    Marks,
    Wrong,
}

/// Compares a typed answer with every accepted one.
///
/// Arabic short vowels are optional: leaving out some or all is normal writing, so it is `Exact`.
/// Writing a wrong vowel is `Marks`.
pub fn compare(typed: &str, accepted: &[String]) -> Match {
    let typed = clean(typed);
    if typed.is_empty() {
        return Match::Wrong;
    }
    let mut best = Match::Wrong;
    for answer in accepted {
        let answer = clean(answer);
        if leaves_out_harakat(&typed, &answer) {
            return Match::Exact;
        }
        let bare = without_marks(&typed);
        if bare == without_marks(&answer) || bare == without_marks(&spelled_out(&answer)) {
            best = Match::Marks;
        }
    }
    best
}

/// Which of the sentences someone said, going by what a speech recogniser wrote down. Recognisers
/// misspell names and drop endings, so the closest sentence counts when it is close enough.
pub fn heard(spoken: &str, sentences: &[String]) -> Option<usize> {
    let bare = |s: &str| -> Vec<char> {
        let s = without_marks(&clean(s));
        s.chars().filter(|c| c.is_alphanumeric()).collect()
    };
    let spoken = bare(spoken);
    let likeness = sentences.iter().map(|s| {
        let sentence = bare(s);
        let longest = spoken.len().max(sentence.len()).max(1);
        1.0 - edits(&spoken, &sentence) as f64 / longest as f64
    });
    likeness
        .enumerate()
        .max_by(|a, b| a.1.total_cmp(&b.1))
        .filter(|(_, like)| *like >= 0.6)
        .map(|(n, _)| n)
}

/// Letters to change, add or remove to turn one text into the other.
fn edits(a: &[char], b: &[char]) -> usize {
    let mut row: Vec<usize> = (0..=b.len()).collect();
    for (i, x) in a.iter().enumerate() {
        let mut corner = row[0];
        row[0] = i + 1;
        for (j, y) in b.iter().enumerate() {
            let change = corner + usize::from(x != y);
            corner = row[j + 1];
            row[j + 1] = change.min(corner + 1).min(row[j] + 1);
        }
    }
    row[b.len()]
}

/// Case, punctuation, spacing and typographic variants never decide an answer.
fn clean(text: &str) -> String {
    let mut out = String::new();
    for c in text.nfkc().flat_map(char::to_lowercase) {
        match c {
            '’' | '‘' | '`' | '´' => out.push('\''),
            '\u{640}'
            | '\u{200b}'..='\u{200f}'
            | '\u{202a}'..='\u{202e}'
            | '\u{2066}'..='\u{2069}' => {}
            c if c == '\'' || c.is_alphanumeric() || is_mark(c) => out.push(c),
            _ => out.push(' '),
        }
    }
    // Both ways of writing final -an are common: the marks on the alif or on the letter before it.
    let out = out.replace("\u{627}\u{64b}", "\u{64b}\u{627}");
    let words: Vec<&str> = out.split_whitespace().collect();
    if words.iter().all(|w| w.chars().all(is_han)) {
        words.concat()
    } else {
        words.join(" ")
    }
}

/// Whether `typed` is `answer`, possibly without some of its Arabic short vowels.
fn leaves_out_harakat(typed: &str, answer: &str) -> bool {
    let mut typed = typed.chars().peekable();
    for c in answer.chars() {
        if typed.next_if_eq(&c).is_none() && !is_harakat(c) {
            return false;
        }
    }
    typed.next().is_none()
}

/// Removes Arabic short vowels, for display and comparison.
pub fn without_harakat(text: &str) -> String {
    text.chars().filter(|c| !is_harakat(*c)).collect()
}

fn without_marks(text: &str) -> String {
    text.nfd()
        .filter(|c| !is_mark(*c))
        .map(|c| match c {
            'ٱ' => 'ا',
            'ى' => 'ي',
            c => c,
        })
        .collect::<String>()
        .replace('ß', "ss")
}

/// The usual German spelling on a keyboard without umlauts.
fn spelled_out(text: &str) -> String {
    text.replace('ä', "ae")
        .replace('ö', "oe")
        .replace('ü', "ue")
}

fn is_harakat(c: char) -> bool {
    matches!(c, '\u{64b}'..='\u{652}' | '\u{670}')
}

fn is_mark(c: char) -> bool {
    matches!(c, '\u{300}'..='\u{36f}' | '\u{64b}'..='\u{655}' | '\u{670}')
}

fn is_han(c: char) -> bool {
    matches!(c, '\u{3400}'..='\u{9fff}')
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_recogniser_may_misspell_what_was_said() {
        let said = ["Je m'appelle Budi.", "Je viens d'Indonésie.", "Au revoir"];
        let said = said.map(String::from);
        assert_eq!(heard("Je m'appelle Boudi", &said), Some(0));
        assert_eq!(heard("je viens d'indonesie !", &said), Some(1));
        assert_eq!(heard("au revoir", &said), Some(2));
        assert_eq!(heard("il fait beau aujourd'hui", &said), None);
        assert_eq!(heard("", &said), None);
    }

    fn check(typed: &str, answer: &str) -> Match {
        compare(typed, &[answer.to_owned()])
    }

    #[test]
    fn ignores_case_punctuation_and_curly_apostrophes() {
        assert_eq!(
            check("  whats YOUR name", "What's your name?"),
            Match::Wrong
        );
        assert_eq!(
            check("what’s your  name", "What's your name?"),
            Match::Exact
        );
        assert_eq!(
            check("Comment tu t’appelles ?", "Comment tu t'appelles ?"),
            Match::Exact
        );
    }

    #[test]
    fn arabic_vowels_are_optional_but_not_random() {
        assert_eq!(check("ما اسمك", "مَا اسْمُكَ؟"), Match::Exact);
        assert_eq!(check("مَا اسْمُكَ", "مَا اسْمُكَ؟"), Match::Exact);
        assert_eq!(check("مَا اسْمُكِ", "مَا اسْمُكَ؟"), Match::Marks);
        // Most writers only add the marks they find useful, and tanwin on either letter.
        for typed in ["مرحبا", "مرحبًا", "مرحباً", "مَرحبا"] {
            assert_eq!(check(typed, "مَرْحَبًا"), Match::Exact, "{typed}");
        }
        assert_eq!(check("مرحبٌا", "مَرْحَبًا"), Match::Marks);
        assert_eq!(check("انا من اندونيسيا", "أَنَا مِنْ إِنْدُونِيسِيَا"), Match::Marks);
        assert_eq!(check("من أين", "مَا اسْمُكَ؟"), Match::Wrong);
    }

    #[test]
    fn missing_accents_are_pointed_out_not_rejected() {
        assert_eq!(check("enchante", "Enchanté"), Match::Marks);
        assert_eq!(check("ich heisse", "Ich heiße"), Match::Marks);
        assert_eq!(check("tschuss", "Tschüss"), Match::Marks);
        assert_eq!(check("Tschuess", "Tschüss"), Match::Marks);
        assert_eq!(check("neu", "nü"), Match::Wrong);
        assert_eq!(check("ni hao", "nǐ hǎo"), Match::Marks);
    }

    #[test]
    fn composed_and_decomposed_input_are_equal() {
        assert_eq!(check("Enchante\u{301}", "Enchanté"), Match::Exact);
    }

    #[test]
    fn hanzi_spacing_and_full_width_punctuation_do_not_matter() {
        assert_eq!(check("你 叫什么 名字？", "你叫什么名字？"), Match::Exact);
        assert_eq!(check("你叫什么", "你叫什么名字？"), Match::Wrong);
    }

    #[test]
    fn empty_is_wrong() {
        assert_eq!(check(" ؟ ", "مَا"), Match::Wrong);
    }
}
