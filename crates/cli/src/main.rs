//! `speakster validate <dir>` checks units; `speakster export <dir> <out.json>` builds web content;
//! `speakster voice <dir>` prints every line to record, with its speaker, mood and pace;
//! `speakster quiz <dir>` prints exercises without keys for a blind test;
//! `speakster grade <dir> <answers.json>` compares blind answers with the keys.

use std::collections::BTreeMap;
use std::error::Error;
use std::path::Path;
use std::process::ExitCode;
use std::{env, fs};

use content::{Match, Mood, NEUTRAL, Speaker, Unit, compare, keys};
use serde_json::json;

fn main() -> ExitCode {
    let args: Vec<String> = env::args().skip(1).collect();
    let args: Vec<&str> = args.iter().map(String::as_str).collect();
    match run(&args) {
        Ok(true) => ExitCode::SUCCESS,
        Ok(false) => ExitCode::FAILURE,
        Err(e) => {
            eprintln!("error: {e}");
            ExitCode::FAILURE
        }
    }
}

fn run(args: &[&str]) -> Result<bool, Box<dyn Error>> {
    match args {
        ["validate", dir] => {
            for u in load(dir)? {
                println!(
                    "{} ok: {} items, {} exercises",
                    u.id,
                    u.items.len(),
                    u.exercises.len()
                );
            }
        }
        ["export", dir, out] => {
            let units: Vec<_> = load(dir)?
                .into_iter()
                .map(|u| {
                    let keys: BTreeMap<_, _> =
                        u.exercises.iter().map(|e| (&e.id, keys(&u, e))).collect();
                    json!({"pack": u.language.pack(), "pace": u.level.pace(), "keys": keys, "unit": u})
                })
                .collect();
            fs::write(out, serde_json::to_string(&units)?)?;
        }
        ["voice", dir] => {
            let lines: Vec<_> = load(dir)?.iter().flat_map(voice_lines).collect();
            let moods: BTreeMap<_, _> = Mood::ALL
                .iter()
                .map(|m| {
                    (
                        format!("{m:?}").to_lowercase(),
                        json!({"label": m.label(), "level": m.level(), "direction": m.direction()}),
                    )
                })
                .collect();
            println!(
                "{}",
                serde_json::to_string_pretty(&json!({"moods": moods, "lines": lines}))?
            );
        }
        ["quiz", dir] => {
            let quiz: Vec<_> = load(dir)?
                .iter()
                .flat_map(|u| &u.exercises)
                .map(|e| json!({"id": e.id, "kind": e.kind, "prompt": e.prompt, "context": e.context, "options": e.options}))
                .collect();
            println!("{}", serde_json::to_string_pretty(&quiz)?);
        }
        ["grade", dir, answers] => {
            let given: BTreeMap<String, String> =
                serde_json::from_str(&fs::read_to_string(answers)?)?;
            let (mut total, mut differ) = (0, 0);
            for e in load(dir)?.iter().flat_map(|u| &u.exercises) {
                total += 1;
                let typed = given.get(&e.id).map_or("", String::as_str);
                let result = compare(typed, &e.answers);
                if result != Match::Exact {
                    differ += 1;
                    println!(
                        "{}: {result:?} | blind: {typed} | key: {}",
                        e.id,
                        e.answers.join(" / ")
                    );
                }
            }
            println!("{differ} of {total} differ");
            return Ok(differ * 50 <= total);
        }
        _ => return Err("usage: speakster validate|export|voice|quiz|grade <dir> [file]".into()),
    }
    Ok(true)
}

fn voice_lines(unit: &Unit) -> Vec<serde_json::Value> {
    let line = |id: String, variety: &str, speaker: Speaker, text: &str, mood: Option<Mood>| {
        let companion = speaker == Speaker::Companion;
        json!({
            "id": format!("{}/{id}", unit.id),
            "language": unit.language,
            "variety": variety,
            "speaker": if companion { &unit.companion } else { &unit.persona },
            "voice": unit.language.pack().recorded_voice(variety, companion),
            "text": text,
            "direction": mood.map_or(NEUTRAL, Mood::direction),
            "pace": unit.level.pace(),
        })
    };
    let mut lines: Vec<_> = unit
        .items
        .iter()
        .map(|i| line(i.id.clone(), &i.variety, i.speaker, &i.text, i.mood))
        .collect();
    for o in &unit.place.objects {
        let variety = unit.items.first().map_or("", |i| i.variety.as_str());
        let id = format!("object-{}", o.id);
        lines.push(line(id, variety, Speaker::Persona, &o.text, None));
    }
    // The learner's own replies are spoken by the companion, everything else by whoever is there.
    let by = |mut line: serde_json::Value, citizen: Option<&String>| {
        if let Some(c) = unit.citizens.iter().find(|c| Some(&c.id) == citizen) {
            line["speaker"] = c.name.clone().into();
            line["voice"] = c.voice.clone().into();
        }
        line
    };
    let dialogs = [("dialog".to_owned(), None, &unit.dialog)];
    let talks = unit
        .talks
        .iter()
        .map(|t| (format!("talk-{}", t.id), Some(&t.citizen), &t.dialog));
    for (id, citizen, dialog) in dialogs.into_iter().chain(talks) {
        for node in &dialog.nodes {
            let id = format!("{id}-{}", node.id);
            for (n, r) in node.replies.iter().enumerate() {
                let id = format!("{id}-{}", n + 1);
                lines.push(line(id, "", Speaker::Companion, &r.text, Some(r.mood)));
            }
            let spoken = line(id, "", Speaker::Persona, &node.text, Some(node.mood));
            lines.push(by(spoken, citizen));
        }
    }
    if let Some(job) = &unit.job {
        for good in &job.goods {
            let id = format!("good-{}", good.id);
            lines.push(line(id, "", Speaker::Persona, &good.text, None));
        }
        for o in &job.orders {
            let id = format!("order-{}", o.id);
            let spoken = line(id, "", Speaker::Persona, &o.text, Some(o.mood));
            lines.push(by(spoken, Some(&o.citizen)));
        }
    }
    for card in &unit.cards {
        let id = format!("card-{}", card.id);
        lines.push(line(id, "", Speaker::Companion, &card.text, None));
    }
    for call in &unit.calls {
        let id = format!("call-{}", call.id);
        lines.push(line(id, "", Speaker::Persona, &call.text, Some(call.mood)));
    }
    if let Some(duel) = &unit.duel {
        let mut say = |id: &str, text: &str, mood: Option<Mood>| {
            let spoken = line(format!("duel-{id}"), "", Speaker::Persona, text, mood);
            lines.push(by(spoken, Some(&duel.citizen)));
        };
        for call in [&duel.puzzled, &duel.pleased] {
            say(&call.id, &call.text, Some(call.mood));
        }
        for turn in &duel.turns {
            say(&turn.id, &turn.text, turn.mood);
        }
        // Only what fits is heard, so that nobody learns a wrong answer by ear.
        for turn in &duel.turns {
            for reply in turn.replies.iter().filter(|r| r.slip.is_none()) {
                let id = format!("duel-{}-reply", turn.id);
                let mood = Some(Mood::Friendly);
                lines.push(line(id, "", Speaker::Companion, &reply.text, mood));
            }
        }
    }
    lines
}

fn load(dir: &str) -> Result<Vec<Unit>, Box<dyn Error>> {
    let mut paths: Vec<_> = fs::read_dir(Path::new(dir))?
        .filter_map(|e| e.ok().map(|e| e.path()))
        .filter(|p| p.extension().is_some_and(|x| x == "toml"))
        .collect();
    paths.sort();
    paths
        .iter()
        .map(|p| {
            Unit::parse(&fs::read_to_string(p)?).map_err(|e| format!("{}: {e}", p.display()).into())
        })
        .collect()
}
