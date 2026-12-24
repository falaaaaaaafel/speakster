"""Designs a voice for every citizen that has none yet, from the words in the unit file.

Usage: python evals/cast_citizens.py <models folder> <work folder> content/a1-01/french.toml
Writes content/voices/<voice>.flac. No recording of a real person is used. A new voice must not
be mistaken for one that is already in the cast (see SAME_PERSON in voice_studio.py), and a man
must not sound like a woman: his pitch stays under MAN, hers above WOMAN.
"""

import json
import pathlib
import sys
import tomllib

import soundfile as sf

from voice_lab import pitch
from voice_studio import FLAT, RATE, SAME_PERSON, error, fingerprint, heard, setup, speak, speed

ROOT = pathlib.Path(__file__).parent.parent
VOICES = ROOT / "content/voices"
MAN, WOMAN = 165, 165  # Hz
setup(*sys.argv[1:3])
unit = tomllib.loads(pathlib.Path(sys.argv[3]).read_text(encoding="utf-8"))
varieties = json.loads((ROOT / "evals/voice_sentences.json").read_text(encoding="utf-8"))
for person in unit["citizens"]:
    file = VOICES / f"{person['voice']}.flac"
    if file.exists():
        continue
    code = person["voice"].split("_")[0]
    v = varieties[code]
    others = {f.stem: fingerprint(sf.read(f, dtype="float32")[0]) for f in sorted(VOICES.glob(f"{code}_*.flac"))}
    best, text = None, v["citizens"][person["id"]]
    for seed in range(10):
        wave = speak(f"({person['sounds']}, {FLAT}){text}", None, seed)
        wrong = error(heard(wave, v["whisper"]), text)
        near = max((float(fingerprint(wave) @ o), name) for name, o in others.items())
        pace = speed(wave, RATE, text) / v["speed"]
        tone = pitch(wave, RATE)
        fits = tone > WOMAN if "woman" in person["sounds"] else tone < MAN
        rank = (wrong > v["limit"], not fits, max(0.0, near[0] - SAME_PERSON), abs(pace - 1))
        if best is None or rank < best[0]:
            best = (rank, wave, near, pace, wrong)
        if rank[:3] == (False, False, 0) and 0.7 <= pace <= 1.15:
            break
    sf.write(file, best[1], RATE)
    print(f"{person['voice']}: salah {best[4]:.0%}, paling mirip {best[2][1]} {best[2][0]:.2f}, tempo {best[3]:.2f}x, nada {pitch(best[1], RATE):.0f} Hz", "ok" if best[0][:3] == (False, False, 0) else "CHECK", flush=True)
