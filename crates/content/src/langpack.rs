use serde::Serialize;

use crate::Language;

/// Everything that differs between languages. Code elsewhere never branches on the language.
#[derive(Debug, Clone, Copy, Serialize)]
pub struct LanguagePack {
    pub name: &'static str,
    /// BCP 47 tag for fonts, screen readers and keyboards.
    pub tag: &'static str,
    pub rtl: bool,
    pub needs_reading: bool,
    /// Voice locales per variety, best first. A dialect is never read by another variety's voice.
    pub voices: &'static [(&'static str, &'static [&'static str])],
    /// Cast of recorded voices per variety, as named in `content/voices`.
    #[serde(skip)]
    pub casts: &'static [(&'static str, &'static str)],
    /// Letters that an Indonesian keyboard lacks. Empty when the whole script is missing.
    #[serde(skip)]
    pub special_letters: &'static str,
    #[serde(skip)]
    pub in_script: fn(char) -> bool,
}

fn latin(c: char) -> bool {
    c.is_alphabetic() && c < '\u{250}'
}

fn arabic(c: char) -> bool {
    matches!(c, '\u{620}'..='\u{64a}')
}

fn han(c: char) -> bool {
    matches!(c, '\u{3400}'..='\u{9fff}')
}

impl LanguagePack {
    /// Recorded voice for a line, for example `apc_main`.
    pub fn recorded_voice(&self, variety: &str, companion: bool) -> String {
        let cast = |name| self.casts.iter().find(|(v, _)| *v == name);
        let code = cast(variety).or_else(|| cast("")).map_or("", |(_, c)| *c);
        format!("{code}_{}", if companion { "second" } else { "main" })
    }
}

impl Language {
    pub fn pack(self) -> LanguagePack {
        let latin_pack = LanguagePack {
            name: "Inggris",
            tag: "en-US",
            rtl: false,
            needs_reading: false,
            voices: &[("", &["en-US", "en-GB", "en-AU", "en-IN"])],
            casts: &[("", "en")],
            special_letters: "",
            in_script: latin,
        };
        match self {
            Self::English => latin_pack,
            Self::German => LanguagePack {
                name: "Jerman",
                tag: "de-DE",
                voices: &[("", &["de-DE", "de-AT", "de-CH"])],
                casts: &[("", "de")],
                special_letters: "äöüß",
                ..latin_pack
            },
            Self::French => LanguagePack {
                name: "Prancis",
                tag: "fr-FR",
                voices: &[("", &["fr-FR", "fr-BE", "fr-CA"])],
                casts: &[("", "fr")],
                special_letters: "àâçèéêëîïôùû",
                ..latin_pack
            },
            Self::Mandarin => LanguagePack {
                name: "Mandarin",
                tag: "zh-CN",
                needs_reading: true,
                voices: &[("", &["zh-CN", "cmn-CN", "cmn-Hans-CN", "zh-TW"])],
                casts: &[("", "zh")],
                in_script: han,
                ..latin_pack
            },
            Self::Arabic => LanguagePack {
                name: "Arab",
                tag: "ar",
                rtl: true,
                needs_reading: true,
                voices: &[
                    ("Levant", &["ar-LB", "ar-SY", "ar-JO", "ar-PS"]),
                    ("", &["ar-SA", "ar", "ar-001", "ar-XA"]),
                ],
                casts: &[("Levant", "apc"), ("", "arb")],
                special_letters: "",
                in_script: arabic,
            },
        }
    }
}
