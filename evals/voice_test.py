"""Records the voice test with VoxCPM2 on this machine and builds the listening page.

Usage: python evals/voice_test.py <models dir> <output dir>
The models dir holds "vox" (openbmb/VoxCPM2), "whisper" (openai/whisper-large-v3-turbo), and
"speaker" (funasr/campplus). Needs: voxcpm==2.0.3 funasr praat-parselmouth opencc-python-reimplemented.
About 12 GB of memory.
Every recording is kept in <output dir>/cache, so a stopped run continues where it was.
"""

import contextlib
import functools
import hashlib
import io
import json
import pathlib
import random
import shutil
import subprocess
import sys
import tempfile

import librosa
import numpy as np
import soundfile as sf

from voice_lab import background, error, even, gaps, pitch, semitones, sentences, speed, to_level, trim

HERE = pathlib.Path(__file__).parent
MODELS, OUT = (pathlib.Path(p).resolve() for p in sys.argv[1:3])
RATE = 48_000
# The reference voice must be flat: its feeling leaks into every line recorded with it.
FLAT = "neutral, matter-of-fact, no emotion, slow pace"
# Voice likeness. In 77 takes this limit refused 4% of the right voices and let 1% of the wrong ones pass.
SAME_PERSON = 0.45
FASTEST = 1.4  # times the calm speed in voice_sentences.json; a little faster is slowed to this
HINTS = {"Ramah": "tenang dan hangat", "Senang": "ceria dan bersemangat", "Kaget": "seperti mendengar kabar tak terduga", "Minta maaf": "menyesal dan pelan"}
# The mood fits the meaning of the ten sentences, which is the same in every variety.
SENTENCE_MOODS = ["friendly", "friendly", "friendly", "happy", "friendly", "surprised", "friendly", "sorry", "happy", "friendly"]
UNITS = {"en": "en-a1-01", "de": "de-a1-01", "fr": "fr-a1-01", "zh": "zh-a1-01", "arb": "ar-a1-01"}


@functools.cache
def speech_model():
    import torch

    if not hasattr(torch.jit, "script"):  # removed in recent PyTorch; voxcpm only uses it as a speed-up
        torch.jit.script = lambda f: f
    from voxcpm import VoxCPM

    return VoxCPM(str(MODELS / "vox"), enable_denoiser=False, zipenhancer_model_path=None, optimize=False)


@functools.cache
def listener():
    import torch
    from transformers import pipeline

    return pipeline("automatic-speech-recognition", model=str(MODELS / "whisper"), dtype=torch.bfloat16)


@functools.cache
def voice_reader():
    from funasr import AutoModel

    with contextlib.redirect_stdout(io.StringIO()):
        return AutoModel(model=str(MODELS / "speaker"), device="cpu", disable_update=True, disable_pbar=True)


def cached(ending, *parts):
    name = hashlib.sha256(json.dumps(parts, ensure_ascii=False).encode()).hexdigest()[:24]
    return name, OUT / "cache" / (name + ending)


def speak(text, voice, seed):
    name, file = cached(".npy", "vox", text, hashlib.sha256(voice.read_bytes()).hexdigest() if voice else None, seed)
    if not file.exists():
        model = speech_model()
        import torch

        torch.manual_seed(int(name[:8], 16))
        np.save(file, np.squeeze(model.generate(text=text, reference_wav_path=voice and str(voice))).astype(np.float32))
    return np.load(file)


def heard(wave, language):
    options = {"language": language, "task": "transcribe"}
    _, file = cached(".json", "asr", hashlib.sha256(wave.tobytes()).hexdigest(), options)
    if not file.exists():
        file.write_text(json.dumps(listener()({"array": wave, "sampling_rate": RATE}, generate_kwargs=options)))
    return json.loads(file.read_text())["text"].strip()


def fingerprint(wave):
    _, file = cached(".npy", "speaker", hashlib.sha256(wave.tobytes()).hexdigest())
    if not file.exists():
        with tempfile.NamedTemporaryFile(suffix=".wav") as short, contextlib.redirect_stdout(io.StringIO()):
            sf.write(short.name, librosa.resample(wave, orig_sr=RATE, target_sr=16_000), 16_000)
            np.save(file, voice_reader().generate(short.name)[0]["spk_embedding"].flatten().float().cpu().numpy())
    mark = np.load(file)
    return mark / np.linalg.norm(mark)


def cast(v, who, other=None):
    """Chooses a character's voice: every line copies the speed, clarity and pitch of this one clip."""
    best, text = None, v[who]["intro"]
    for seed in range(8):
        wave = speak(f"({v[who]['voice']}, {FLAT}){text}", None, seed)
        pace = speed(wave, RATE, text) / v["speed"]
        apart = semitones(pitch(wave, RATE), other) if other else 12
        good = error(heard(wave, v["whisper"]), text) <= v["limit"] and background(wave, RATE) <= -20
        rank = (not good, apart < 5, abs(pace - 1))
        if best is None or rank < best[0]:
            best = (rank, wave)
        if good and apart >= 5 and 0.75 <= pace <= 1.1:
            break
    return best[1]


def record(text, direction, v, voice, tries=5):
    """Records a whole line at once, so the feeling carries through, and keeps the best of a few tries."""
    best = None
    for seed in range(tries):
        wave = speak(f"({direction}){text}", voice, seed)
        said = heard(wave, v["whisper"])
        like = float(fingerprint(wave) @ fingerprint(sf.read(voice, dtype="float32")[0]))
        take = {"error": error(said, text), "hum": background(wave, RATE), "like": like, "pace": speed(wave, RATE, text) / v["speed"], "said": said, "wave": wave}
        take["ok"] = take["error"] <= v["limit"] and take["hum"] <= -20 and like >= SAME_PERSON and take["pace"] <= 1.2 * FASTEST
        take["pauses"] = len(gaps(wave, RATE)) >= len(sentences(text)) - 1
        rank = (not take["ok"], not take["pauses"], take["error"], -like)
        if best is None or rank < best["rank"]:
            best = take | {"rank": rank}
        if take["ok"] and take["pauses"]:
            break
    if best["pace"] > FASTEST:
        best["wave"] = to_level(best["wave"], RATE, text, min(1.2, best["pace"] / FASTEST), 0)
    return best


def flaw(name, take):
    return f"  {name} -> {take['said']} (salah {take['error']:.0%}, latar {take['hum']:.0f} dB, mirip suara {take['like']:.2f}, tempo {take['pace']:.1f}x)"


def save(name, wave):
    sf.write(OUT / "page/clips" / name, even(trim(wave, RATE)), RATE, format="MP3")
    return f"clips/{name}"


voice = json.loads(subprocess.run(["cargo", "run", "-q", "-p", "cli", "--", "voice", "content/a1-01"], cwd=HERE.parent, check=True, capture_output=True, text=True).stdout)
direction = {name: m["direction"] for name, m in voice["moods"].items()}
moods = {m["label"]: name for name, m in voice["moods"].items() if m["level"] == "A1"}
lines = {line["id"]: line for line in voice["lines"]}
LEVEL = lines["en-a1-01/dialog-a"]["pace"]
varieties = json.loads((HERE / "voice_sentences.json").read_text(encoding="utf-8"))

(OUT / "cache").mkdir(parents=True, exist_ok=True)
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
