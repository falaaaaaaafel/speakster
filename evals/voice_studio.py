"""Records lines with VoxCPM2 and checks every take. Used by voice_test.py and record_lessons.py.

The models folder holds "vox" (openbmb/VoxCPM2), "whisper" (openai/whisper-large-v3-turbo), and
"speaker" (funasr/campplus). Needs: voxcpm==2.0.3 funasr praat-parselmouth opencc-python-reimplemented.
About 12 GB of memory. Every take is kept in the cache folder, so a stopped run continues where it was.
"""

import contextlib
import functools
import hashlib
import io
import json
import pathlib
import tempfile

import librosa
import numpy as np
import soundfile as sf

from voice_lab import background, error, gaps, pitch, said_once, semitones, sentences, speed, to_level

RATE = 48_000
# The reference voice must be flat: its feeling leaks into every line recorded with it.
FLAT = "neutral, matter-of-fact, no emotion, slow pace"
# Voice likeness. In 77 takes this limit refused 4% of the right voices and let 1% of the wrong ones pass.
SAME_PERSON = 0.45
# A line may rise with its feeling, but not to where a man turns into somebody else.
HIGHEST = 1.7  # times the middle pitch of the reference voice
FASTEST = 1.4  # times the calm speed in voice_sentences.json; a little faster is slowed to this

MODELS = OUT = None


def setup(models, out):
    global MODELS, OUT
    MODELS, OUT = pathlib.Path(models).resolve(), pathlib.Path(out).resolve()
    (OUT / "cache").mkdir(parents=True, exist_ok=True)
    return OUT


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


def record(text, direction, v, voice, tries=8):
    """Records a whole line at once, so the feeling carries through, and keeps the best of a few tries."""
    best, own = None, sf.read(voice, dtype="float32")[0]
    for seed in range(tries):
        wave = speak(f"({direction}){text}", voice, seed)
        wave = said_once(wave, RATE, text)
        said = heard(wave, v["whisper"])
        like = float(fingerprint(wave) @ fingerprint(own))
        take = {"error": error(said, text), "hum": background(wave, RATE), "like": like, "pace": speed(wave, RATE, text) / v["speed"], "tone": pitch(wave, RATE) / pitch(own, RATE), "said": said, "wave": wave}
        take["ok"] = take["error"] <= v["limit"] and take["hum"] <= -20 and like >= SAME_PERSON and take["pace"] <= 1.2 * FASTEST and take["tone"] <= HIGHEST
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
    return f"  {name} -> {take['said']} (salah {take['error']:.0%}, latar {take['hum']:.0f} dB, mirip suara {take['like']:.2f}, tempo {take['pace']:.1f}x, nada {take['tone']:.1f}x)"
