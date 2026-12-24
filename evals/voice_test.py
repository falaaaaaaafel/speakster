"""Records the voice test with VoxCPM2 on this machine and builds the listening page.

Usage: python evals/voice_test.py <models folder> <output folder>
See voice_studio.py for what the models folder holds.
"""

import json
import pathlib
import random
import shutil
import subprocess
import sys

import soundfile as sf

from voice_lab import even, pitch, semitones, to_level, trim
from voice_studio import RATE, cast, flaw, record, setup

HERE = pathlib.Path(__file__).parent
OUT = setup(*sys.argv[1:3])
HINTS = {"Ramah": "tenang dan hangat", "Senang": "ceria dan bersemangat", "Kaget": "seperti mendengar kabar tak terduga", "Minta maaf": "menyesal dan pelan"}
# The mood fits the meaning of the ten sentences, which is the same in every variety.
SENTENCE_MOODS = ["friendly", "friendly", "friendly", "happy", "friendly", "surprised", "friendly", "sorry", "happy", "friendly"]
UNITS = {"en": "en-a1-01", "de": "de-a1-01", "fr": "fr-a1-01", "zh": "zh-a1-01", "arb": "ar-a1-01"}


def save(name, wave):
    sf.write(OUT / "page/clips" / name, even(trim(wave, RATE)), RATE, format="MP3")
    return f"clips/{name}"


voice = json.loads(subprocess.run(["cargo", "run", "-q", "-p", "cli", "--", "voice", "content/a1-01"], cwd=HERE.parent, check=True, capture_output=True, text=True).stdout)
direction = {name: m["direction"] for name, m in voice["moods"].items()}
moods = {m["label"]: name for name, m in voice["moods"].items() if m["level"] == "A1"}
lines = {line["id"]: line for line in voice["lines"]}
LEVEL = lines["en-a1-01/dialog-a"]["pace"]
varieties = json.loads((HERE / "voice_sentences.json").read_text(encoding="utf-8"))

shutil.rmtree(OUT / "page", ignore_errors=True)
(OUT / "page/clips").mkdir(parents=True)
report, clips, pairs = [], [], []
for number, (code, v) in enumerate(varieties.items()):
    voices, notes, good = [], [], 0
    for who in ("main", "second"):
        # A voice designed from a description. No real person's voice is used.
        ref = cast(v, who, v["main"].get("pitch"))
        voices.append(OUT / f"{code}_{who}.wav")
        sf.write(voices[-1], ref, RATE)
        v[who]["pitch"] = pitch(ref, RATE)
    for n, (text, mood) in enumerate(zip(v["sentences"], SENTENCE_MOODS)):
        take = record(text, direction[mood], v, voices[n % 2])
        good += take["ok"]
        if not take["ok"]:
            notes.append(flaw(f"{n + 1}. {text}", take))
    for i, label in enumerate(moods):
        if i != number % len(moods):  # three of the four moods, each mood six times in all
            take = record(v["mood_lines"][moods[label]], direction[moods[label]], v, voices[0])
            clips.append({"variety": v["label"], "mood": label, "wave": take["wave"]})
            if not take["ok"]:
                notes.append(flaw(f"klip {label}", take))
    line = v.get("pace_line") or lines[f"{UNITS[code]}/dialog-a"]["text"]
    take = record(line, direction["friendly"], v, voices[0])
    if not take["ok"]:
        notes.append(flaw("tempo", take))
    pairs.append({"id": f"p{number}", "variety": v["label"], "natural": save(f"{code}-asli.mp3", to_level(take["wave"], RATE, line, 1, 0)), "level": save(f"{code}-a1.mp3", to_level(take["wave"], RATE, line, **LEVEL))})
    apart = semitones(v["main"]["pitch"], v["second"]["pitch"])
    passed = good >= 9 and apart >= 4
    report += [f"{v['label']}: {'LULUS' if passed else 'BELUM LULUS'}, {good} dari 10 cocok dan bersih, beda nada dua tokoh {apart:.0f} semiton", *notes]
    print("\n".join(report[-1 - len(notes) :]), flush=True)

random.Random(7).shuffle(clips)
for i, clip in enumerate(clips):  # the file name must not give the mood away
    clip["id"], clip["src"] = f"g{i}", save(f"klip-{i + 1:02}.mp3", clip.pop("wave"))
data = {"need": 19, "moods": [[label, HINTS[label]] for label in moods], "clips": clips, "pairs": pairs}
(OUT / "page/data.json").write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding="utf-8")
shutil.copy(HERE / "listening/index.html", OUT / "page/index.html")
(OUT / "report.txt").write_text("\n".join(report) + "\n", encoding="utf-8")
