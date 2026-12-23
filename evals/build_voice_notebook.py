"""Writes uji_ekspresi_speakster.ipynb. Moods, directions and paces come from the Rust core."""

import ast
import json
import pathlib
import subprocess

HERE = pathlib.Path(__file__).parent
voice = json.loads(subprocess.run(["cargo", "run", "-q", "-p", "cli", "--", "voice", "content/a1-01"], cwd=HERE.parent, check=True, capture_output=True, text=True).stdout)
direction = {name: m["direction"] for name, m in voice["moods"].items()}
line = {l["id"]: l for l in voice["lines"]}
first = lambda unit: line[f"{unit}/dialog-a"]["text"]

# Same ten meanings in every variety; the mood fits the meaning.
MOODS = ["friendly", "friendly", "friendly", "happy", "friendly", "surprised", "friendly", "sorry", "happy", "friendly"]
VARIETIES = json.loads((HERE / "voice_sentences.json").read_text(encoding="utf-8"))
SETTINGS = {
    "moods": {m["label"]: name for name, m in voice["moods"].items() if m["level"] == "A1"},
    "direction": direction,
    "level": line["en-a1-01/dialog-a"]["pace"],
    "natural": voice["natural"],
    "sentence_moods": MOODS,
    "varieties": {**VARIETIES, **{c: {**VARIETIES[c], "pace_line": first(u)} for c, u in {"en": "en-a1-01", "de": "de-a1-01", "fr": "fr-a1-01", "zh": "zh-a1-01", "arb": "ar-a1-01"}.items()}},
}

md = lambda s: {"cell_type": "markdown", "metadata": {}, "source": s.strip().splitlines(True)}
code = lambda s: {"cell_type": "code", "metadata": {}, "execution_count": None, "outputs": [], "source": s.strip().splitlines(True)}
module = lambda name: code(f"%%writefile {name}\n" + (HERE / name).read_text(encoding="utf-8"))

LOAD = r'''
import json, os, random, time, zipfile
import numpy as np, soundfile as sf, torch
from huggingface_hub import model_info
from IPython.display import HTML, display
from transformers import pipeline
from voxcpm import VoxCPM
from listening_page import mp3, page
from voice_lab import background, error, join, pitch, semitones, sentences

assert torch.cuda.is_available(), "GPU belum aktif: menu Runtime > Change runtime type > T4 GPU, lalu Run all."
info = model_info("openbmb/VoxCPM2")
card = info.card_data.to_dict() if info.card_data else {}
LICENCE = f"openbmb/VoxCPM2: lisensi {card.get('license') or 'TIDAK DICANTUMKAN'}, revisi {info.sha}"
print(LICENCE)
tts = VoxCPM.from_pretrained("openbmb/VoxCPM2", load_denoiser=False, optimize=False)
RATE = tts.tts_model.sample_rate
asr = pipeline("automatic-speech-recognition", model="openai/whisper-large-v3-turbo", dtype=torch.float16, device="cuda:0")
'''
SPEAK = r'''
os.makedirs("suara", exist_ok=True)
NATURAL, LEVEL = SETTINGS["natural"], SETTINGS["level"]

def heard(wave, language):
    out = asr({"array": np.asarray(wave, dtype=np.float32), "sampling_rate": RATE},
              generate_kwargs={"language": language, "task": "transcribe"})
    return out["text"].strip()

def record(text, direction, language, limit, voice=None, tries=3):
    """Records each sentence on its own and keeps the clearest of a few tries."""
    best = None
    for seed in range(tries):
        torch.manual_seed(seed)
        parts = [np.squeeze(tts.generate(text=f"({direction}){s}", reference_wav_path=voice)) for s in sentences(text)]
        wave = join(parts, RATE, **NATURAL)
        said = heard(wave, language)
        take = {"error": error(said, text), "hum": background(wave, RATE), "said": said, "parts": parts, "wave": wave}
        take["ok"] = take["error"] <= limit and take["hum"] <= -20
        if best is None or (not take["ok"], take["error"], take["hum"]) < (not best["ok"], best["error"], best["hum"]):
            best = take
        if best["ok"]:
            break
    return best
'''
RUN = r'''
report, clips, pairs = ["Hasil uji ekspresi Speakster", LICENCE], [], []
labels = list(SETTINGS["moods"])
for number, (code, v) in enumerate(SETTINGS["varieties"].items()):
    began, language, limit = time.time(), v["whisper"], v["limit"]
    voices = []
    for who in ("main", "second"):
        # A voice designed from a description. No real person's voice is used.
        ref = record(v[who]["intro"], v[who]["voice"] + ", " + SETTINGS["direction"]["friendly"], language, limit, tries=4)
        voices.append(f"suara/{code}_{who}.wav")
        sf.write(voices[-1], ref["wave"], RATE)
        v[who]["pitch"] = pitch(ref["wave"], RATE)
    good, notes = 0, []
    for n, (text, mood) in enumerate(zip(v["sentences"], SETTINGS["sentence_moods"])):
        take = record(text, SETTINGS["direction"][mood], language, limit, voices[n % 2])
        good += take["ok"]
        if not take["ok"]:
            notes.append(f"  {n + 1}. {text} -> {take['said']} ({take['error']:.0%}, latar {take['hum']:.0f} dB)")
        sf.write(f"suara/{code}_{n + 1:02}.mp3", take["wave"], RATE)
    for i, label in enumerate(labels):
        if i != number % len(labels):  # three of the four moods, each mood six times in all
            take = record(v["same_text"], SETTINGS["direction"][SETTINGS["moods"][label]], language, limit, voices[0])
            clips.append({"variety": v["label"], "mood": label, "mp3": mp3(take["wave"], RATE)})
            if not take["ok"]:
                notes.append(f"  klip {label}: -> {take['said']} ({take['error']:.0%}, latar {take['hum']:.0f} dB)")
    take = record(v["pace_line"], SETTINGS["direction"]["friendly"], language, limit, voices[0])
    pairs.append({"variety": v["label"], "natural": mp3(take["wave"], RATE), "level": mp3(join(take["parts"], RATE, **LEVEL), RATE)})
    apart = semitones(v["main"]["pitch"], v["second"]["pitch"])
    passed = good >= 9 and apart >= 4
    report += [f"{v['label']}: {'LULUS' if passed else 'BELUM LULUS'}, {good} dari 10 cocok dan bersih, beda nada dua tokoh {apart:.0f} semiton", *notes]
    print(report[-1 - len(notes)], f"({time.time() - began:.0f} detik)")
random.Random(7).shuffle(clips)
explained = {"Ramah": "tenang dan hangat", "Senang": "ceria dan bersemangat", "Kaget": "seperti mendengar kabar tak terduga", "Minta maaf": "menyesal dan pelan"}
html = page(clips, pairs, {l: explained[l] for l in labels}, "\n".join(report), need=19)
open("suara/dengarkan.html", "w", encoding="utf-8").write(html)
open("suara/hasil.txt", "w", encoding="utf-8").write("\n".join(report))
display(HTML(html))
'''
SAVE = r'''
with zipfile.ZipFile("speakster-ekspresi.zip", "w", zipfile.ZIP_DEFLATED) as z:
    for name in sorted(os.listdir("suara")):
        z.write(f"suara/{name}", name)
from google.colab import files
files.download("speakster-ekspresi.zip")
'''
cells = [
    md("""
# Uji ekspresi Speakster

Notebook ini membuat suara dengan VoxCPM2 untuk 8 ragam bahasa, masing-masing dua tokoh. Lalu kamu menebak perasaan di 24 klip dan menilai tempo A1.

1. Menu **Runtime > Change runtime type**, pilih **T4 GPU**, lalu **Save**.
2. Menu **Runtime > Run all**.
3. Setelah selesai, jawab pertanyaan di bagian 5, tekan **Lihat dan salin hasil**, lalu tempel di percakapan dengan Claude.

Semua suara buatan AI, dari deskripsi, bukan tiruan orang nyata. Kalimat dialek masih draf buatan AI.
"""),
    md("## 1. Pasang"),
    code("!pip -q install voxcpm==2.0.3 praat-parselmouth opencc-python-reimplemented"),
    module("voice_lab.py"),
    module("listening_page.py"),
    md("## 2. Kalimat, tokoh, dan arahan"),
    code("import json\nSETTINGS = json.loads(r'''" + json.dumps(SETTINGS, ensure_ascii=False, indent=1) + "''')"),
    md("## 3. Muat model dan cek lisensi"),
    code(LOAD),
    md("## 4. Cara merekam"),
    code(SPEAK),
    md("## 5. Rekam, lalu tebak"),
    code(RUN),
    md("## 6. Unduh semua klip"),
    code(SAVE),
]
for c in cells:
    source = "".join(c["source"])
    if c["cell_type"] == "code" and not source.startswith(("!", "%%")):
        ast.parse(source)
notebook = {"cells": cells, "metadata": {"accelerator": "GPU", "colab": {"gpuType": "T4", "provenance": []}, "kernelspec": {"display_name": "Python 3", "name": "python3"}, "language_info": {"name": "python"}}, "nbformat": 4, "nbformat_minor": 0}
(HERE / "uji_ekspresi_speakster.ipynb").write_text(json.dumps(notebook, ensure_ascii=False, indent=1), encoding="utf-8")
