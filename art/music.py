"""Composes and renders the soft music and city sounds of the five cities.

Usage: music.py <output folder> [city ...]
Everything is synthesised here from the notes below: no samples, no models, nobody's recording.
Needs numpy, scipy and ffmpeg.
"""

import pathlib
import subprocess
import sys

import numpy as np
from scipy.signal import butter, fftconvolve, sosfilt

RATE = 44_100
STEPS = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def pitch(name: str) -> float:
    """`F#4`, `Bb3`, and `E~4` for the note halfway between E flat and E."""
    shift = name.count("#") - name.count("b") - 0.5 * name.count("~")
    return 12 * (int(name[-1]) + 1) + STEPS[name[0]] + shift


def score(text: str) -> list[tuple[float, float, float]]:
    """`G4 A4:.5 r:2` becomes (beat, pitch, length). `|` only helps the reader."""
    at, notes = 0.0, []
    for word in text.replace("|", " ").split():
        name, _, length = word.partition(":")
        beats = float(length or 1)
        if name != "r":
            notes += [(at, pitch(n), beats) for n in name.split("+")]
        at += beats
    return notes


class Piece:
    def __init__(self, beats: float, tempo: float, seed: int):
        self.beat = 60 / tempo
        self.size = int((beats * self.beat + 4) * RATE)
        self.dry = np.zeros((2, self.size))
        self.city = np.zeros((2, self.size))
        self.chance = np.random.default_rng(seed)

    def put(self, sound: np.ndarray, at: float, pan: float = 0.0, into: np.ndarray | None = None) -> None:
        """`at` in seconds, `pan` from -1 to 1."""
        into = self.dry if into is None else into
        start = int(at * RATE)
        sound = sound[: self.size - start]
        for side, gain in enumerate((np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4))):
            into[side, start : start + len(sound)] += gain * sound

    def play(self, notes, voice, loud: float, pan: float = 0.0, swing: float = 0.0) -> None:
        for beat, note, length in notes:
            late = swing if beat % 1 == 0.5 else 0.0
            human = self.chance.normal(0, 0.006)
            touch = loud * self.chance.uniform(0.82, 1.0) * (1.08 if beat % 1 == 0 else 0.92)
            self.put(touch * voice(440 * 2 ** ((note - 69) / 12), length * self.beat), max(0, (beat + late) * self.beat + human), pan)


def strings(ring: float, bright: float, pluck: float, slide: float = 0.0, stiff: float = 1e-4):
    """A plucked string: partials that fade at their own speed, faster the higher they are."""

    def voice(hz: float, length: float) -> np.ndarray:
        t = np.arange(int(min(ring * 2.2, length + ring) * RATE)) / RATE
        bend = 1 - slide * np.exp(-t * 14)
        phase = 2 * np.pi * hz * np.cumsum(bend) / RATE
        sound = np.zeros_like(t)
        for k in range(1, 22):
            partial = k * np.sqrt(1 + stiff * k * k)
            if hz * partial > 9000:
                break
            loud = np.sin(np.pi * k * pluck) / k * np.exp(-k * (1 - bright) * 0.35)
            fade = (1 + 0.32 * k * (1.6 - bright)) * 2.6 / ring * (hz / 220) ** 0.25
            sound += loud * np.exp(-fade * t) * np.sin(partial * phase)
        noise = np.random.default_rng(int(hz)).normal(size=len(t)) * np.exp(-t * 180) * 0.05
        out = sound + sosfilt(butter(2, [500, 3000], "band", fs=RATE, output="sos"), noise)
        out *= np.minimum(1, t / 0.002)
        tail = min(len(out), int(0.06 * RATE))
        out[-tail:] *= np.linspace(1, 0, tail)
        return out

    return voice


def reed(hz: float, length: float) -> np.ndarray:
    """Two slightly detuned reeds, like a quiet accordion."""
    t = np.arange(int((length + 0.25) * RATE)) / RATE
    sound = sum(np.sin(2 * np.pi * hz * d * k * t + k) / k**1.7 for d in (1, 1.0035) for k in range(1, 9) if hz * k < 6000)
    shape = np.minimum(1, t / 0.12) * np.minimum(1, np.maximum(0, (length + 0.25 - t) / 0.25))
    return sound * shape * 0.5


def keys(hz: float, length: float) -> np.ndarray:
    """An electric piano: a sine with a soft bell on top."""
    t = np.arange(int((length + 1.4) * RATE)) / RATE
    bell = 0.9 * np.exp(-t * 5) * np.sin(2 * np.pi * hz * t)
    sound = np.sin(2 * np.pi * hz * t + bell) + 0.12 * np.exp(-t * 9) * np.sin(2 * np.pi * 4 * hz * t)
    shape = np.minimum(1, t / 0.006) * np.exp(-t * 1.3) * np.minimum(1, np.maximum(0, (length + 1.4 - t) / 0.5))
    return sound * shape * (1 + 0.08 * np.sin(2 * np.pi * 4.6 * t))


def bell(hz: float, ring: float) -> np.ndarray:
    t = np.arange(int(ring * 2 * RATE)) / RATE
    parts = ((0.5, 1.0, 0.5), (1, 0.8, 1), (1.19, 0.5, 1.4), (1.5, 0.35, 1.8), (2, 0.45, 2.1), (2.74, 0.2, 3), (3.9, 0.12, 4))
    return sum(a * np.exp(-t * d * 2 / ring) * np.sin(2 * np.pi * hz * m * t) for m, a, d in parts) * np.minimum(1, t / 0.004)


def drum(low: bool) -> np.ndarray:
    t = np.arange(int(0.4 * RATE)) / RATE
    if low:
        return np.sin(2 * np.pi * (78 * t + 5 * (1 - np.exp(-t * 30)))) * np.exp(-t * 13)
    noise = np.random.default_rng(3).normal(size=len(t)) * np.exp(-t * 60)
    return 0.5 * sosfilt(butter(2, [1400, 5000], "band", fs=RATE, output="sos"), noise)


def hush(piece: Piece, low: float, high: float, loud: float, wave: float = 0.0) -> None:
    """Wind, water or far traffic: filtered noise that comes and goes."""
    t = np.arange(piece.size) / RATE
    for side in range(2):
        noise = sosfilt(butter(2, [low, high], "band", fs=RATE, output="sos"), piece.chance.normal(size=piece.size))
        noise /= noise.std()
        swell = 0.75 + 0.25 * np.sin(2 * np.pi * t / 11 + side)
        if wave:
            swell = 0.18 + 0.82 * np.clip(np.sin(2 * np.pi * t / wave + side * 0.4), 0, 1) ** 1.6
        piece.city[side] += loud * swell * noise


def birds(piece: Piece, count: int, loud: float, low: float = 2600, high: float = 4600) -> None:
    for _ in range(count):
        at, pan = piece.chance.uniform(0.5, piece.size / RATE - 3), piece.chance.uniform(-0.9, 0.9)
        base, notes = piece.chance.uniform(low, high), piece.chance.integers(2, 6)
        for i in range(notes):
            t = np.arange(int(piece.chance.uniform(0.05, 0.12) * RATE)) / RATE
            sweep = base * (1 + piece.chance.uniform(-0.18, 0.18) * t / t[-1])
            chirp = np.sin(2 * np.pi * np.cumsum(sweep) / RATE) * np.sin(np.pi * t / t[-1]) ** 2
            piece.put(loud * piece.chance.uniform(0.4, 1) * chirp, at + i * 0.13, pan, piece.city)


def crickets(piece: Piece, loud: float) -> None:
    t = np.arange(piece.size) / RATE
    for hz, rate, pan in ((4300, 0.9, -0.6), (4750, 0.7, 0.7)):
        gate = (np.sin(2 * np.pi * rate * t + pan) > 0.35) * np.clip(np.sin(2 * np.pi * 31 * t), 0, 1)
        gate = sosfilt(butter(1, 300, fs=RATE, output="sos"), gate.astype(float))
        piece.put(loud * gate * np.sin(2 * np.pi * hz * t), 0, pan, piece.city)


def arpeggio(chords: str, pattern: str, bars: float) -> list[tuple[float, float, float]]:
    """Chord notes are counted from 0; every letter of the pattern is one step of the bar."""
    notes = []
    for bar, chord in enumerate(chords.split()):
        tones = [pitch(n) for n in chord.split("+")]
        step = bars / len(pattern)
        notes += [(bar * bars + i * step, tones[int(c)], step * 1.8) for i, c in enumerate(pattern) if c != "."]
    return notes


def french() -> Piece:
    p = Piece(96, 96, 1)
    chords = ("E2+B3+E4+G4 E2+B3+E4+G4 A2+A3+C4+E4 A2+A3+C4+E4 D3+A3+C4+F#4 D3+A3+C4+F#4 G2+B3+D4+G4 B2+A3+D#4+F#4 "
              "E2+B3+E4+G4 C3+G3+C4+E4 A2+A3+C4+E4 F#2+A3+C4+E4 B2+A3+D#4+F#4 B2+A3+D#4+F#4 E2+B3+E4+G4 E2+B3+E4+G4")
    p.play(arpeggio(f"{chords} {chords}", "012321", 3), strings(1.5, 0.45, 0.22), 0.26, -0.25)
    tune = ("B4:2 E5 | G5:2 F#5 | E5:2 C5 | A4:3 | r A4 B4 | C5:2 F#5 | D5:3 | B4:3 | "
            "G5:2 F#5 | E5:2 G5 | C5:2 E5 | A5:2 G5 | F#5:2 D#5 | B4:2 C5 | B4:3 | r:3")
    p.play(score(tune), strings(1.9, 0.6, 0.31), 0.42, 0.2)
    p.play([(b + 48, n, l) for b, n, l in score(tune)], reed, 0.075, 0.25)
    p.play([(b + 48, n - 12, l) for b, n, l in score(tune)], strings(1.9, 0.55, 0.31), 0.3, -0.05)
    hush(p, 350, 1500, 0.006)
    birds(p, 26, 0.035)
    for at in (4, 6.2, 8.4):
        p.put(0.05 * bell(392, 2.6), at, 0.5, p.city)
    return p


def english() -> Piece:
    p = Piece(80, 80, 2)
    chords = [("D3", "F3+C4+E4+A4"), ("G2", "F3+B3+E4+A4"), ("C3", "E3+B3+D4+G4"), ("A2", "G3+C#4+E4+B4"),
              ("D3", "F3+C4+E4+A4"), ("G2", "F3+Bb3+D4+A4"), ("E2", "G3+D4+E4+B4"), ("A2", "G3+C4+E4+A4"),
              ("F2", "A3+C4+E4+G4"), ("G2", "F3+A3+D4+E4")]
    for bar, (low, chord) in enumerate(chords * 2):
        at = bar * 4
        p.play([(at, pitch(n), 2.4) for n in chord.split("+")] + [(at + 2.5, pitch(n), 1.2) for n in chord.split("+")], keys, 0.075, -0.2, 0.12)
        root = pitch(low)
        p.play([(at, root, 1.5), (at + 1.5, root + 7, 0.5), (at + 2, root + 12, 1), (at + 3, root + 7, 0.9)], strings(1.1, 0.12, 0.4), 0.42, 0, 0.12)
    tune = ("r:.5 A4:.5 C5:.5 E5:1.5 D5 | B4:1.5 A4:.5 r:2 | r:.5 G4:.5 B4:.5 D5:1.5 E5 | C#5:1.5 E5:.5 r:2 | "
            "r:.5 F5:.5 E5:.5 C5:1.5 A4 | Bb4:1.5 A4:.5 F4:2 | G4:.5 B4:.5 D5 E5:.5 G5:1.5 | E5:3 r | A5:1.5 G5:.5 E5 C5 | D5:3 r")
    p.play(score(tune), strings(1.5, 0.35, 0.35), 0.4, 0.3, 0.12)
    p.play([(b + 40, n, l) for b, n, l in score(tune) if b % 4 < 3], keys, 0.13, 0.25, 0.12)
    for beat in range(80):
        brush = np.random.default_rng(beat).normal(size=int(0.22 * RATE)) * np.exp(-np.arange(int(0.22 * RATE)) / RATE * (14 if beat % 2 else 26))
        p.put((0.022 if beat % 2 else 0.012) * sosfilt(butter(2, [2500, 9000], "band", fs=RATE, output="sos"), brush), beat * p.beat, 0.35)
    hush(p, 60, 260, 0.012)
    hush(p, 1500, 5000, 0.0022, 9)
    birds(p, 9, 0.02, 2200, 3300)
    return p


def german() -> Piece:
    p = Piece(120, 126, 3)
    chords = ("D3+A3+D4+F#4 D3+A3+D4+F#4 G2+B3+D4+G4 G2+B3+D4+G4 A2+G3+C#4+E4 A2+G3+C#4+E4 D3+A3+D4+F#4 A2+G3+C#4+E4 "
              "D3+A3+D4+F#4 B2+B3+D4+F#4 G2+B3+D4+G4 E3+B3+E4+G4 A2+G3+C#4+E4 A2+G3+C#4+E4 D3+A3+D4+F#4 D3+A3+D4+F#4 "
              "G2+B3+D4+G4 D3+A3+D4+F#4 A2+G3+C#4+E4 D3+A3+D4+F#4")
    p.play(arpeggio(f"{chords} {chords}", "0.2.3.", 3), strings(1.5, 0.5, 0.18), 0.26, -0.25)
    tune = ("F#5 E5 D5 | A5:2 F#5 | G5 F#5 G5 | B5:3 | A5 G5 E5 | C#5:2 E5 | F#5:2 D5 | E5:3 | "
            "F#5 E5 D5 | B5:2 A5 | G5 A5 B5 | G5:2 E5 | A5 G5 E5 | C#5 D5 E5 | D5:3 | r:3 | B5 A5 G5 | A5:2 F#5 | E5 F#5 C#5 | D5:3")
    zither = strings(2.1, 0.75, 0.13)
    p.play(score(tune), zither, 0.36, 0.2)
    p.play([(b + 60, n, l) for b, n, l in score(tune)], zither, 0.3, 0.2)
    p.play([(b + 60, n - (3.0 if n % 12 in (2, 7, 9) else 4.0), l) for b, n, l in score(tune) if l > 1], zither, 0.16, 0.35)
    hush(p, 900, 4000, 0.0035)
    birds(p, 22, 0.028, 3000, 5200)
    for at in (17.0, 17.22, 43.0, 43.22):
        p.put(0.022 * bell(2350, 0.7), at, -0.6, p.city)
    return p


def arabic() -> Piece:
    """Maqam Bayati on D, whose second note lies between E flat and E."""
    p = Piece(72, 74, 4)
    oud = strings(1.25, 0.5, 0.27)
    tune = ("D4:1.5 E~4:.5 F4 E~4 | D4:2 r A3 | D4:.5 E~4:.5 F4:.5 G4:1.5 F4:.5 E~4:.5 | F4:3 r | G4:1.5 A4:.5 Bb4 A4 | G4:.5 F4:.5 G4:2 r | "
            "A4:.5 G4:.5 F4:.5 E~4:.5 F4 D4 | E~4:.5 D4:.5 C4 D4:2 | A4:1.5 Bb4:.5 C5 Bb4 | A4:2 G4:.5 F4:.5 G4 | A4:.5 Bb4:.5 A4:.5 G4:.5 F4 G4 | A4:3 r | "
            "D5:1.5 C5:.5 Bb4 A4 | G4:.5 A4:.5 G4:.5 F4:.5 E~4 F4 | G4:.5 F4:.5 E~4:.5 D4:.5 E~4 C4 | D4:3 r | D4:.5 A3:.5 D4:.5 E~4:.5 F4 E~4 | D4:4")
    p.play(score(tune), oud, 0.46, 0.1)
    for bar in range(18):
        at = bar * 4
        low = "G2" if bar in (4, 5, 13) else "D3"
        p.play([(at, pitch(low), 2), (at + 2.5, pitch("A2"), 1.2)], oud, 0.34, -0.2)
        for beat, deep in ((0, True), (0.5, False), (1.5, False), (2, True), (3, False)):
            p.put((0.2 if deep else 0.055) * drum(deep), (at + beat) * p.beat, -0.3)
    hush(p, 180, 1500, 0.022, 7.3)
    birds(p, 7, 0.016, 1500, 2100)
    return p


def mandarin() -> Piece:
    p = Piece(64, 62, 5)
    zheng = strings(2.6, 0.62, 0.12, slide=0.012)
    chords = ("D3+A3+D4+F#4+A4 B2+F#3+B3+D4+F#4 G2+D3+G3+B3+D4 A2+E3+A3+B3+E4 D3+A3+D4+E4+F#4 B2+F#3+B3+E4+F#4 E3+B3+E4+F#4+B4 A2+E3+A3+D4+E4")
    p.play(arpeggio(f"{chords} {chords}", "01234...", 4), strings(2.4, 0.4, 0.2), 0.2, -0.3)
    tune = ("A5:1.5 B5:.5 A5:2 | F#5:.5 E5:.5 D5:3 | E5 F#5:.5 A5:.5 B5:2 | A5:4 | D6:1.5 B5:.5 A5 F#5 | E5:.5 F#5:.5 E5:.5 D5:.5 B4:2 | "
            "E5:1.5 F#5:.5 A5 F#5 | E5:4 | F#5:1.5 A5:.5 B5:2 | D6:.5 B5:.5 A5:3 | B5 A5:.5 F#5:.5 E5:2 | D5:.5 E5:.5 A4:3 | "
            "B4 D5 E5 F#5 | A5:1.5 F#5:.5 E5:2 | D5:.5 E5:.5 F#5:.5 E5:.5 B4 A4 | D5:4")
    p.play([(b, n - 12, l) for b, n, l in score(tune)], zheng, 0.4, 0.15)
    p.play([(b + 0.02, n, l) for b, n, l in score(tune) if l >= 2], zheng, 0.13, 0.3)
    hush(p, 250, 1100, 0.006)
    crickets(p, 0.012)
    for at in (15.3, 15.9, 46.1):
        p.put(0.018 * bell(1480, 1.6), at, 0.7, p.city)
    return p


def main() -> None:
    out = pathlib.Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    chance = np.random.default_rng(0)
    t = np.arange(int(2.2 * RATE)) / RATE
    room = [sosfilt(butter(1, 5200, fs=RATE, output="sos"), chance.normal(size=len(t)) * np.exp(-t * 3.4)) for _ in range(2)]
    for city in sys.argv[2:] or ["french", "english", "german", "arabic", "mandarin"]:
        piece = globals()[city]()
        wet = np.stack([fftconvolve(piece.dry[s], room[s])[: piece.size] / np.sqrt((room[s] ** 2).sum()) for s in range(2)])
        music = piece.dry + 0.3 * wet
        mix = music * (0.1 / np.sqrt((music**2).mean())) + piece.city * 1.6
        mix *= 0.89 / max(0.89, np.abs(mix).max())
        # The piece simply begins again, so it leaves and returns quietly.
        fade = np.ones(piece.size)
        fade[: RATE] = np.linspace(0, 1, RATE)
        fade[-2 * RATE :] = np.linspace(1, 0, 2 * RATE) ** 1.5
        sound = (np.clip(mix * fade, -1, 1).T * 32767).astype("<i2").tobytes()
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", "2", "-i", "-", "-b:a", "80k", str(out / f"{city}.mp3")], input=sound, check=True)
        loud = 20 * np.log10(np.sqrt((mix**2).mean()))
        print(f"{city}: {piece.size / RATE:.0f} s, average {loud:.0f} dB, peak {np.abs(mix).max():.2f}")


if __name__ == "__main__":
    main()
