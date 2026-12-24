"""Records every line of the units in a folder, at the level's pace and at natural speed.

Usage: python evals/record_lessons.py <models folder> <work folder> content/a1-01 [unit id]...
Writes content/audio/<unit>/<line>.mp3, <line>-asli.mp3 and checks.json. A line that fails its
checks gets no sound file. A line whose words and voice did not change keeps the recording it has.
See voice_studio.py for what the models folder holds.
"""

import hashlib
import json
import pathlib
import subprocess
import sys

import soundfile as sf

from voice_lab import even, to_level, trim
from voice_studio import HIGHEST, RATE, flaw, record, setup

ROOT = pathlib.Path(__file__).parent.parent
setup(*sys.argv[1:3])
varieties = json.loads((ROOT / "evals/voice_sentences.json").read_text(encoding="utf-8"))
plan = json.loads(subprocess.run(["cargo", "run", "-q", "-p", "cli", "--", "voice", sys.argv[3]], cwd=ROOT, check=True, capture_output=True, text=True).stdout)
checks = {}
for line in plan["lines"]:
    unit, name = line["id"].split("/")
    folder = ROOT / "content/audio" / unit
    folder.mkdir(parents=True, exist_ok=True)
    known = folder / "checks.json"
    if unit not in checks:
        checks[unit] = json.loads(known.read_text(encoding="utf-8")) if known.exists() else {}
    old = checks[unit].get(name, {})
    cast = ROOT / f"content/voices/{line['voice']}.flac"
    sound = hashlib.sha256(cast.read_bytes()).hexdigest()[:8]
    same = old.get("text") == line["text"] and old.get("voice", sound) == sound
    if (sys.argv[4:] and unit not in sys.argv[4:]) or (old.get("ok") and same and old.get("tone", 1) <= HIGHEST and (folder / f"{name}.mp3").exists()):
        continue
    take = record(line["text"], line["direction"], varieties[line["voice"].split("_")[0]], cast)
    for ending, pace in (("", line["pace"]), ("-asli", {"stretch": 1, "pause_ms": 0})):
        file = folder / f"{name}{ending}.mp3"
        file.unlink(missing_ok=True)
        if take["ok"]:
            sf.write(file, even(trim(to_level(take["wave"], RATE, line["text"], **pace), RATE)), RATE, format="MP3")
    checks[unit][name] = {"text": line["text"], "voice": sound, "ok": take["ok"], "heard": take["said"], "error": round(take["error"], 2), "likeness": round(take["like"], 2), "pace": round(take["pace"], 2), "tone": round(take["tone"], 2)}
    known.write_text(json.dumps(checks[unit], ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print("ok" if take["ok"] else "FAILED", flaw(line["id"], take).strip(), flush=True)
