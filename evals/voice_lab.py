"""Measures and adapts recorded speech. Used by voice_studio.py and tested by test_voice_lab.py."""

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
    text = text.replace("à", "a").replace("où", "ou")  # the same sound in French
    return "".join(c for c in text if c.isalnum())


NAMES = ["Arif", "Budi", "Dewi", "بودي", "ديوي", "布迪", "ليان", "林悦"]


def error(heard, wanted):
    """Share of letters heard wrongly. A recogniser cannot spell our invented names, so they are free."""
    a, b = plain(heard), plain(wanted)
    free = sum(len(plain(name)) for name in NAMES if plain(name) in b)
    row = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        last, row[0] = row[0], i
        for j, y in enumerate(b, 1):
            last, row[j] = row[j], min(row[j] + 1, row[j - 1] + 1, last + (x != y))
    return max(0, row[-1] - free) / max(1, len(b) - free)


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


def loudness(wave):
    return float(20 * np.log10(np.sqrt(np.mean(np.square(wave, dtype=np.float64))) + 1e-9))


def even(wave, target=-20, keep=1 / 3):
    """Brings recordings near one loudness. A third of the difference stays, because an apology is softer."""
    now = loudness(wave)
    gain = 10 ** ((target - now) * (1 - keep) / 20)
    return wave * min(gain, 0.97 / max(1e-9, float(np.abs(wave).max())))


def background(wave, rate):
    """Level of the quietest moments inside the speech in dB. Above -20 a hum is likely."""
    return float(np.percentile(levels(trim(wave, rate, 0), rate), 5))


def gaps(wave, rate, shortest=0.15):
    """Silent stretches inside the speech as (start, end) in samples, longest first.

    Shorter ones are left out: they can be the closed moment of a consonant inside a word.
    """
    frame, found, start = rate // 100, [], None
    for i, quiet in enumerate(np.append(levels(wave, rate) < -30, False)):
        if quiet and start is None:
            start = i
        elif not quiet and start is not None:
            if start > 0 and i * frame < len(wave) - frame and (i - start) * frame >= shortest * rate:
                found.append((start * frame, i * frame))
            start = None
    return sorted(found, key=lambda g: g[0] - g[1])


def said_once(wave, rate, text):
    """The model sometimes says a single word, waits, and says it again. Keeps the first saying."""
    silent = gaps(wave, rate, shortest=0.8)
    if len(sentences(text)) > 1 or not silent:
        return wave
    return wave[: min(silent)[0] + rate // 10]


def to_level(wave, rate, text, stretch, pause_ms):
    """Slows a recorded line and lengthens the pauses between its sentences.

    The longest silences are the sentence ends. Only silences the speaker made grow, so a phrase
    is never cut where the speaker did not stop.
    """
    wave = np.asarray(trim(wave, rate), dtype=np.float64)
    if stretch != 1:  # overlap-add keeps the pitch
        wave = call(parselmouth.Sound(wave, rate), "Lengthen (overlap-add)", 75, 600, stretch).values[0]
    wanted, parts, at = int(pause_ms * rate / 1000), [], 0
    for start, end in sorted(gaps(wave, rate)[: len(sentences(text)) - 1]):
        middle = (start + end) // 2
        parts += [wave[at:middle], np.zeros(max(0, wanted - (end - start)))]
        at = middle
    return np.concatenate([*parts, wave[at:]]).astype(np.float32)


def speed(wave, rate, text):
    """Letters per second (characters in Mandarin), without the pauses."""
    wave = trim(wave, rate, 0)
    return len(plain(text)) * rate / (len(wave) - sum(end - start for start, end in gaps(wave, rate)))


def pitch(wave, rate):
    """Middle pitch of the voice in Hz."""
    found = parselmouth.Sound(np.asarray(wave, dtype=np.float64), rate).to_pitch(0.01, 75, 500).selected_array["frequency"]
    found = found[found > 0]
    return float(np.median(found)) if len(found) else 0.0


def semitones(a, b):
    return abs(12 * np.log2(a / b)) if a and b else 0.0
