//! Prints what the recogniser hears in files of raw 32-bit samples (16000 a second).
//! Usage: cargo run --release -p ears --example hear -- <model> <language> <file>...

fn main() {
    let mut args = std::env::args().skip(1);
    let (Some(model), Some(language)) = (args.next(), args.next()) else {
        return eprintln!("usage: hear <model> <language> <file>...");
    };
    let Some(ear) = ears::Ear::open(&model) else {
        return eprintln!("cannot open {model}");
    };
    for file in args {
        let Ok(raw) = std::fs::read(&file) else {
            continue;
        };
        let sound: Vec<f32> = raw
            .chunks_exact(4)
            .map(|b| f32::from_le_bytes([b[0], b[1], b[2], b[3]]))
            .collect();
        let from = std::time::Instant::now();
        let text = ear.hear(&sound, &language).unwrap_or_default();
        println!("{file}\t{:.2}\t{text}", from.elapsed().as_secs_f32());
    }
}
