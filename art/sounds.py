"""Makes every small sound of the game from plain mathematics, so all of them are our own.

Usage: sounds.py <output folder>   Needs numpy and ffmpeg.
"""

import pathlib
import subprocess
import sys

import numpy as np

RATE = 44100
R = np.random.default_rng(1505)


def t(length: float) -> np.ndarray:
    return np.arange(int(RATE * length)) / RATE


def band(x: np.ndarray, low: float, high: float) -> np.ndarray:
    f = np.fft.rfftfreq(len(x), 1 / RATE)
    keep = 1 / (1 + (low / np.maximum(f, 1e-3)) ** 6) / (1 + (f / high) ** 6)
    return np.fft.irfft(np.fft.rfft(x) * keep, len(x))


def noise(length: float, low: float, high: float) -> np.ndarray:
    x = band(R.standard_normal(int(RATE * length)), low, high)
    return x / np.abs(x).max()


def fade(x: np.ndarray, start: float = 0.004, end: float = 0.03) -> np.ndarray:
    a, b = int(start * RATE), int(end * RATE)
    x = x.copy()
    x[:a] *= np.linspace(0, 1, a)
    x[-b:] *= np.linspace(1, 0, b)
    return x


def pluck(hz: float, length: float, soft: float = 0.5, decay: float = 0.996) -> np.ndarray:
    """A harp or lute string (Karplus and Strong)."""
    n = int(RATE / hz)
    ring = band(R.standard_normal(n * 8), 40, 1500 + 7000 * soft)[:n]
    ring -= ring.mean()
    out = np.empty(int(RATE * length))
    for start in range(0, len(out), n):
        part = out[start:start + n]
        part[:] = ring[:len(part)]
        ring = decay * 0.5 * (ring + np.roll(ring, 1))
    return fade(out / np.abs(out).max(), 0.001, 0.08)


def bell(hz: float, length: float, bright: float = 1.0) -> np.ndarray:
    x = t(length)
    parts = [(1, 1, 3), (2.76, 0.55 * bright, 5), (5.40, 0.28 * bright, 8), (8.93, 0.14 * bright, 12)]
    return fade(sum(a * np.sin(2 * np.pi * hz * m * x) * np.exp(-d * x / length * 1.6) for m, a, d in parts), 0.001, 0.05)


def mix(length: float, *parts: tuple[float, np.ndarray, float]) -> np.ndarray:
    out = np.zeros(int(RATE * length))
    for at, x, loud in parts:
        a = int(at * RATE)
        x = x[: max(0, len(out) - a)]
        out[a:a + len(x)] += x * loud
    return out


def hall(x: np.ndarray, wet: float = 0.25, length: float = 1.2) -> np.ndarray:
    tail = noise(length, 200, 5000) * np.exp(-5 * t(length) / length)
    size = len(x) + len(tail)
    echo = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(tail, size), size)
    return np.pad(x, (0, len(tail))) + echo / np.abs(echo).max() * np.abs(x).max() * wet


def looped(x: np.ndarray, over: float = 1.5) -> np.ndarray:
    n = int(over * RATE)
    ramp = np.linspace(0, 1, n)
    head = x[:n] * np.sqrt(ramp) + x[-n:] * np.sqrt(1 - ramp)
    return np.concatenate([head, x[n:-n]])


C, D, E, F, G, A, B = 261.63, 293.66, 329.63, 349.23, 392.0, 440.0, 493.88


def sounds() -> dict[str, np.ndarray]:
    s = {}
    s["tap"] = fade(noise(0.05, 900, 4200) * np.exp(-90 * t(0.05))) * 0.5
    sweep = noise(0.34, 700, 7000) * np.sin(np.pi * t(0.34) / 0.34) ** 2 * (0.6 + 0.4 * np.sin(2 * np.pi * 21 * t(0.34)))
    s["page"] = sweep * 0.5
    s["close"] = sweep[::-1] * 0.4
    s["right"] = hall(mix(0.9, (0, pluck(E * 2, 0.8), 0.6), (0.09, pluck(G * 2, 0.8), 0.7), (0.18, pluck(C * 4, 0.7), 0.5)))
    wood = lambda hz: np.sin(2 * np.pi * hz * t(0.22)) * np.exp(-24 * t(0.22)) + 0.3 * noise(0.22, 300, 1500) * np.exp(-60 * t(0.22))
    s["hint"] = hall(mix(0.5, (0, wood(330), 0.6), (0.12, wood(294), 0.5)), 0.12)
    s["coin"] = mix(0.5, (0, bell(1870, 0.4), 0.35), (0.07, bell(2490, 0.4), 0.4))
    s["stamp"] = mix(0.4, (0, fade(np.sin(2 * np.pi * (70 + 60 * np.exp(-30 * t(0.3))) * t(0.3)) * np.exp(-14 * t(0.3))), 0.9), (0, noise(0.08, 400, 3000) * np.exp(-50 * t(0.08)), 0.4))
    s["card"] = hall(mix(0.7, (0, noise(0.3, 1500, 9000) * np.sin(np.pi * t(0.3) / 0.3) ** 3, 0.35), *[(0.12 + 0.05 * k, pluck(h, 0.5, 0.9), 0.35) for k, h in enumerate([C * 2, E * 2, G * 2, B * 2])]))
    swell = sum(np.sin(2 * np.pi * h * t(1.3) * (1 + 0.0008 * k)) for k, h in enumerate([C, C * 1.004, G, E * 2]))
    s["heart"] = hall(fade(swell * np.sin(np.pi * t(1.3) / 1.3) ** 1.5 / 4, 0.05, 0.3), 0.4) * 0.7
    s["quest"] = hall(mix(1.6, *[(0.11 * k, pluck(h, 1.3), 0.5) for k, h in enumerate([C, G, C * 2, E * 2, G * 2])]), 0.35)
    song = [(0, C), (0, E), (0, G), (0.35, C * 2), (0.55, E * 2), (0.75, G * 2), (1.05, A * 2), (1.05, F), (1.05, C * 2), (1.55, G * 2), (1.75, E * 2), (2.1, C * 4), (2.1, C), (2.1, G), (2.1, E * 2)]
    s["win"] = hall(mix(3.6, *[(a, pluck(h, 1.6, 0.7), 0.42) for a, h in song]), 0.4, 1.8)
    stroke = noise(0.75, 500, 5200) * np.sin(np.pi * t(0.75) / 0.75) ** 1.4 * (0.75 + 0.25 * band(R.standard_normal(len(t(0.75))), 5, 40) / 3)
    s["brush"] = fade(stroke, 0.02, 0.1) * 0.6
    rise = [(0.13 * k, pluck([C, D, E, G, A][k % 5] * 2 ** (k // 5), 1.8, 0.8), 0.22 + 0.012 * k) for k in range(17)]
    x = t(4.2)
    air = noise(4.2, 1800, 9000) * (x / 4.2) ** 2 * np.minimum(1, (4.2 - x) * 2)
    s["bloom"] = hall(mix(4.4, (0, air, 0.12), *rise), 0.5, 2.0)
    s["door"] = hall(mix(1.1, (0, bell(1180, 0.9), 0.4), (0.13, bell(1475, 0.8), 0.32), (0.27, bell(1180, 0.8), 0.22)), 0.2)
    ring = lambda: bell(2140, 0.25, 0.7) * (0.6 + 0.4 * np.sin(2 * np.pi * 34 * t(0.25)))
    s["bike"] = mix(0.8, (0, ring(), 0.4), (0.22, ring(), 0.45))
    for k in range(4):
        hit = noise(0.12, 180 + 40 * k, 1900 + 300 * k) * np.exp(-55 * t(0.12))
        s[f"step-{k + 1}"] = fade(mix(0.16, (0, hit, 0.5), (0.028, noise(0.08, 900, 4000) * np.exp(-70 * t(0.08)), 0.16)), 0.001, 0.02)
    beat = sum(np.where((t(1.1) > a) & (t(1.1) < a + 0.05), 1, 0) for a in np.arange(0, 0.9, 0.085))
    s["wings"] = fade(noise(1.1, 300, 2600) * band(beat.astype(float), 0, 60) * np.exp(-2.0 * t(1.1)), 0.01, 0.2) * 0.6
    s["puzzled"] = hall(mix(0.7, (0, pluck(D * 2, 0.5, 0.3), 0.5), (0.16, pluck(D * 2 * 0.944, 0.5, 0.3), 0.5)), 0.2)
    # Loops: river, birds and a street full of far voices.
    x = t(13.5)
    river = noise(13.5, 120, 900) * (0.7 + 0.3 * np.sin(2 * np.pi * 0.23 * x)) + 0.35 * noise(13.5, 900, 3500) * (0.5 + 0.5 * np.sin(2 * np.pi * 0.41 * x + 1))
    s["river"] = looped(river) * 0.35
    birds = np.zeros(int(RATE * 17.5))
    for _ in range(26):
        at, base, notes = R.uniform(0, 15), R.uniform(2300, 4600), R.integers(2, 7)
        for n in range(notes):
            long = R.uniform(0.05, 0.13)
            y = t(long)
            chirp = np.sin(2 * np.pi * (base * y + R.uniform(-5500, 5500) * y ** 2)) * np.sin(np.pi * y / long) ** 2
            a = int((at + n * R.uniform(0.1, 0.16)) * RATE)
            birds[a:a + len(chirp)] += chirp[: len(birds) - a] * R.uniform(0.05, 0.22)
    s["birds"] = looped(hall(birds, 0.35)[: len(birds)])
    crowd = np.zeros(int(RATE * 13.5))
    for _ in range(9):  # voices without words
        hz = R.uniform(95, 230)
        talk = np.clip(band(R.standard_normal(len(x)), 1.5, 5) * 3, 0, None)
        buzz = np.sign(np.sin(2 * np.pi * hz * x + 3 * np.sin(2 * np.pi * R.uniform(0.2, 0.6) * x)))
        crowd += band(buzz, 200, 1300 + R.uniform(0, 600)) * talk / max(talk.max(), 1e-6) * 0.2
    s["crowd"] = looped(hall(crowd, 0.8, 1.6)[: len(crowd)]) * 0.5
    return s


def main() -> None:
    out = pathlib.Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    for name, x in sounds().items():
        top = np.abs(x).max()
        data = (np.clip(x / max(top, 0.9) * 0.9, -1, 1) * 32767).astype("<i2").tobytes()
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-",
                        "-c:a", "libvorbis", "-q:a", "3", str(out / f"{name}.ogg")], input=data, check=True)
    print(len(list(out.glob("*.ogg"))), "sounds")


if __name__ == "__main__":
    main()
