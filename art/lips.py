"""Finds out when each sound of every recorded line is heard, so that lips can follow the voice.

Usage: python -I art/lips.py <folder of facebook/wav2vec2-lv-60-espeak-cv-ft> <folder with recordings and checks.json> [names…]
Writes lips.json next to the recordings: {line: [[second, mouth, how far], …]}. An empty mouth is a pause.

espeak-ng says which sounds a sentence has, the speech model says how likely each of them is at every
moment, and the best path through both gives the times.
"""

import json
import pathlib
import subprocess
import sys

import numpy as np
import torch
from transformers import Wav2Vec2ForCTC

STEP = 0.02  # seconds between two answers of the model
MOUTHS = {
    "PP": ("p b m", 1.0), "FF": ("f v", 0.9), "DD": ("t d", 0.5), "KK": ("k ɡ ŋ", 0.4), "CH": ("ʃ ʒ dʒ tʃ", 0.85), "SS": ("s z", 0.6),
    "NN": ("n l ɲ", 0.5), "RR": ("ʁ r ɹ ɾ", 0.35), "AA": ("a ɑ ɑ̃ ɐ aː ɑː", 0.9), "EE": ("e ɛ ɛ̃ œ̃ eː ɛː", 0.8), "II": ("i j iː ɪ", 0.75),
    "OO": ("o ɔ ɔ̃ ø œ ə oː ɔː", 0.8), "UU": ("u y w ɥ uː yː", 0.95),
}
SHAPE = {sound: (mouth, far) for mouth, (sounds, far) in MOUTHS.items() for sound in sounds.split()}


def sounds(text, words):
    """The sounds of a French sentence that the model knows."""
    said = subprocess.run(["espeak-ng", "-q", "-v", "fr-fr", "--ipa", "--sep=_", text], check=True, capture_output=True, text=True).stdout
    out = []
    for piece in said.replace("\n", "_").replace(" ", "_").split("_"):
        piece = piece.translate({ord(c): None for c in "ˈˌ-‿"}).strip()
        while piece:  # the longest known beginning, for sounds that espeak writes together
            size = next((n for n in range(len(piece), 0, -1) if piece[:n] in words and piece[:n] in SHAPE), 0)
            if size:
                out.append(piece[:size])
            elif piece[0] == "ɥ" and "y" in words:
                out.append("y")
            piece = piece[size or 1 :]
    return out


def path(chances, targets, blank):
    """The best way through the sounds: the first and last moment of each of them, and how sure it is."""
    line = [blank]
    for t in targets:
        line += [t, blank]
    best = np.full((len(chances), len(line)), -np.inf)
    back = np.zeros(best.shape, int)
    best[0, :2] = chances[0, line[:2]]
    for f in range(1, len(chances)):
        for k, sound in enumerate(line):
            ways = [best[f - 1, k]]
            if k > 0:
                ways.append(best[f - 1, k - 1])
            if k > 1 and sound != blank and sound != line[k - 2]:
                ways.append(best[f - 1, k - 2])
            back[f, k] = int(np.argmax(ways))
            best[f, k] = ways[back[f, k]] + chances[f, sound]
    k = len(line) - 1 if best[-1, -1] > best[-1, -2] else len(line) - 2
    spans = [None] * len(targets)
    for f in range(len(chances) - 1, -1, -1):
        if k % 2:
            n = k // 2
            spans[n] = [f, spans[n][1] if spans[n] else f]
        k -= back[f, k]
    sure = float(np.mean([np.exp(chances[a : b + 1, targets[n]].max()) for n, (a, b) in enumerate(spans)]))
    return spans, sure


def lips(wave, spans, names):
    """Turns the moments of the sounds into mouths, with pauses where the voice is silent."""
    size = int(16000 * STEP)
    loud = np.sqrt([np.mean(wave[k : k + size] ** 2) for k in range(0, len(wave) - size, size)])
    quiet = loud < loud.max() * 0.035
    out = []
    for n, (a, b) in enumerate(spans):
        before = spans[n - 1][1] if n else a - 3
        start = (before + 1 + a) / 2 if a - before < 9 else a - 2  # a sound begins before the model is sure
        gap = [f for f in range(before + 1, a) if f < len(quiet) and quiet[f]]
        if n and len(gap) >= 6:
            out.append([gap[0] * STEP, "", 0.0])
            start = max(gap[-1] + 1 if gap[-1] < a else a - 1, a - 4)
        out.append([max(start, 0) * STEP, *SHAPE[names[n]]])
    # The model is late with a first sound and early with a last one, so there the loudness decides.
    voice = loud > loud.max() * 0.06
    first, end = spans[0][0], spans[-1][1] + 1
    while first > 0 and spans[0][0] - first < 25 and voice[max(first - 4, 0) : first].any():
        first -= 1
    while end < len(voice) and end - spans[-1][1] < 35 and voice[end : end + 4].any():
        end += 1
    if first * STEP < out[0][0] - 0.06:
        out[0][0] = first * STEP
    out.append([end * STEP, "", 0.0])
    return [[round(t, 2), mouth, far] for t, mouth, far in out]


def main():
    model_folder, folder = (pathlib.Path(p) for p in sys.argv[1:3])
    words = json.loads((model_folder / "vocab.json").read_text(encoding="utf-8"))
    texts = json.loads((folder / "checks.json").read_text(encoding="utf-8"))
    model = Wav2Vec2ForCTC.from_pretrained(model_folder).eval()
    result, doubtful = {}, []
    for file in sorted(folder.glob("*.mp3")):
        line = file.stem.removesuffix("-asli")
        if line not in texts or (sys.argv[3:] and line not in sys.argv[3:]):
            continue
        raw = subprocess.run(["ffmpeg", "-v", "error", "-i", file, "-ac", "1", "-ar", "16000", "-f", "f32le", "-"], check=True, capture_output=True).stdout
        wave = np.frombuffer(raw, np.float32)
        names = sounds(texts[line]["text"], words)
        with torch.inference_mode():
            even = torch.from_numpy((wave - wave.mean()) / (wave.std() + 1e-7))[None]
            chances = torch.log_softmax(model(even).logits[0], -1).numpy()
        spans, sure = path(chances, [words[n] for n in names], words["<pad>"])
        result[file.stem] = lips(wave, spans, names)
        if sure < 0.35:
            doubtful.append(f"{file.stem} {sure:.2f}")
        if sys.argv[3:]:
            print(file.stem, f"{sure:.2f}", len(wave) / 16000, "\n  ", " ".join(f"{n}@{a * STEP:.2f}" for n, (a, _) in zip(names, spans)), "\n  ", result[file.stem])
    if not sys.argv[3:]:
        rows = ",\n".join(f"{json.dumps(k)}: {json.dumps(v, separators=(',', ':'))}" for k, v in result.items())
        (folder / "lips.json").write_text("{\n" + rows + "\n}\n", encoding="utf-8")
    print(len(result), "lines;", len(doubtful), "doubtful:", doubtful)


main()
