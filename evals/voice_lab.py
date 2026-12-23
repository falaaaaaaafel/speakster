"""Measures and adapts recorded speech. Used by the Colab notebook and tested by test_voice_lab.py."""

import re
import unicodedata

import numpy as np
import parselmouth
from opencc import OpenCC
from parselmouth.praat import call

SIMPLIFIED = OpenCC("t2s")


def plain(text):
    """Spelling differences that cannot be heard do not count as errors."""
    text = SIMPLIFIED.convert(unicodedata.normalize("NFKC", text).casefold())
    text = re.sub("[\u0640\u064b-\u0655\u0670]", "", text)
    text = re.sub("[أإآٱ]", "ا", text).replace("ة", "ه").replace("ى", "ي")
    return "".join(c for c in text if c.isalnum())


def error(heard, wanted):
    a, b = plain(heard), plain(wanted)
    row = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        last, row[0] = row[0], i
        for j, y in enumerate(b, 1):
            last, row[j] = row[j], min(row[j] + 1, row[j - 1] + 1, last + (x != y))
    return row[-1] / max(1, len(b))


def sentences(text):
    """Splits a line at sentence ends, the only places where a pause is always natural."""
    return re.findall(r"\S.*?(?:[.!?؟。！？]+(?=\s*\w)|$)", text)


def levels(wave, rate):
    """Loudness of each 10 ms in dB, compared with the loudest one."""
    frame = rate // 100
    parts = np.asarray(wave[: len(wave) // frame * frame], dtype=np.float64).reshape(-1, frame)
    power = np.sqrt(np.mean(parts**2, axis=1))
    return 20 * np.log10(power / max(power.max(), 1e-9) + 1e-6)


def trim(wave, rate, margin=0.03):
    """Cuts the silence before and after the speech."""
    loud = np.flatnonzero(levels(wave, rate) > -40)
    keep = int(margin * rate)
    return wave[max(0, loud[0] * (rate // 100) - keep) : (loud[-1] + 1) * (rate // 100) + keep]


def background(wave, rate):
    """Level of the quietest moments inside the speech in dB. Above -20 a hum is likely."""
    return float(np.percentile(levels(trim(wave, rate, 0), rate), 5))


def join(parts, rate, stretch, pause_ms):
    """Builds one line from separately recorded sentences at the pace of a level."""
    line = []
    for part in parts:
        part = np.asarray(trim(part, rate), dtype=np.float64)
        if stretch != 1:  # overlap-add keeps the pitch
            part = call(parselmouth.Sound(part, rate), "Lengthen (overlap-add)", 75, 600, stretch).values[0]
        line += [np.zeros(int(pause_ms * rate / 1000)), part]
    return np.concatenate(line[1:]).astype(np.float32)


def pitch(wave, rate):
    """Middle pitch of the voice in Hz."""
    found = parselmouth.Sound(np.asarray(wave, dtype=np.float64), rate).to_pitch(0.01, 75, 500).selected_array["frequency"]
    found = found[found > 0]
    return float(np.median(found)) if len(found) else 0.0


def semitones(a, b):
    return abs(12 * np.log2(a / b)) if a and b else 0.0
