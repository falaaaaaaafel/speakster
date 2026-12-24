"""Draws the cloth of the wardrobe: patterns that repeat without a seam.

Usage: python -I weaves.py <game/assets/figures>

Red says where the second thread shows, green how much it shines (gold) and blue a third thread.
The kawung, the lozenges and the vines are drawn here from circles and lines; none is a copy of
a particular maker's cloth.
"""

import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from skins import save  # noqa: E402

N = 1024
y, x = np.mgrid[0:N, 0:N] / N
rng = np.random.default_rng(7)


def edge(d, soft=0.0025):
    return np.clip(0.5 - d / (2 * soft), 0, 1)


def wrap(v):
    return (v + 0.5) % 1.0 - 0.5


def at(cx, cy):
    return wrap(x - cx), wrap(y - cy)


def flower(cx, cy, size, petals=5, turn=0.0, deep=0.42):
    dx, dy = at(cx, cy)
    r, a = np.hypot(dx, dy), np.arctan2(dy, dx) + turn
    shape = r - size * (1 - deep + deep * np.abs(np.cos(a * petals / 2)))
    vein = np.abs(np.sin(a * petals / 2)) * r - 0.0022
    heart = np.abs(r - size * 0.24) - 0.0022
    return np.clip(edge(shape) - edge(vein) * (r > size * 0.3) * 0.8 - edge(heart), 0, 1)


def leaf(cx, cy, long, wide, turn):
    dx, dy = at(cx, cy)
    u, v = dx * np.cos(turn) + dy * np.sin(turn), -dx * np.sin(turn) + dy * np.cos(turn)
    body = np.abs(v) - wide * np.clip(1 - (u / long) ** 2, 0, 1)
    return np.clip(edge(np.where(np.abs(u) < long, body, 1)) - edge(np.abs(v) - 0.0018) * 0.8, 0, 1)


def ring(points, wide):
    """A thread along a closed or endless line of points."""
    d = np.full((N, N), 9.0)
    for cx, cy in points:
        dx, dy = at(cx, cy)
        d = np.minimum(d, dx * dx + dy * dy)
    return edge(np.sqrt(d) - wide)


def threads(count, deep=0.10):
    return 1 - deep * (0.5 + 0.5 * np.sin(x * count * 2 * np.pi)) * (0.5 + 0.5 * np.sin(y * count * 2 * np.pi))


def stripes():
    return edge(np.abs(wrap(y * 2) / 2) - 0.085, 0.004) * threads(96), 0 * x, 0 * x


def wool():
    fine = lambda t: (np.floor(t * 64) % 2)
    a, b = (x * 2) % 1 < 0.5, (y * 2) % 1 < 0.5
    check = np.where(a & b, (fine(x) + fine(y)) / 2, np.where(a, fine(x) * 0.6, np.where(b, fine(y) * 0.6, 0.12)))
    line = np.maximum(edge(np.abs(wrap(x * 2 - 0.25) / 2) - 0.006), edge(np.abs(wrap(y * 2 - 0.25) / 2) - 0.006))
    return check * 0.75 * threads(128, 0.3), 0 * x, line * 0.75


def lace():
    out = np.zeros((N, N))
    for cx, cy, s, t in [(0.25, 0.25, 0.115, 0.2), (0.75, 0.75, 0.115, 0.9), (0.75, 0.22, 0.066, 0.4), (0.25, 0.74, 0.066, 1.3)]:
        out = np.maximum(out, flower(cx, cy, s, 5, t))
    for k in range(4):
        base = k / 4
        stem = [((base + t) % 1, (0.5 + base * 2 + 0.10 * np.sin(2 * np.pi * (t * 4 + base))) % 1) for t in np.linspace(0, 0.25, 90)]
        out = np.maximum(out, ring(stem, 0.0035))
        for t in (0.04, 0.12, 0.20):
            cx, cy = base + t, 0.5 + base * 2 + 0.10 * np.sin(2 * np.pi * (t * 4 + base))
            out = np.maximum(out, leaf(cx % 1, (cy + 0.032) % 1, 0.034, 0.012, 0.9 + t * 9))
            out = np.maximum(out, leaf((cx + 0.02) % 1, (cy - 0.032) % 1, 0.030, 0.011, -0.7 + t * 9))
    net = edge(np.hypot(wrap(x * 24) / 24, wrap(y * 24 + np.floor(x * 24) * 0.5) / 24) - 0.0052)
    return np.maximum(out, net * 0.34), out * 0.30, 0 * x


def vines():
    out = np.zeros((N, N))
    for side in (0.0, 0.5):
        turn = 1 if side == 0 else -1
        stem = [((side + 0.25 + turn * 0.085 * np.sin(2 * np.pi * t)) % 1, t) for t in np.linspace(0, 1, 260)]
        out = np.maximum(out, ring(stem, 0.0055))
        for t in np.arange(0, 1, 0.125):
            cx = side + 0.25 + turn * 0.085 * np.sin(2 * np.pi * t)
            s = 1 if round(t * 8) % 2 else -1
            curl = [((cx + s * (0.02 + a * 0.012) * np.cos(a) + s * 0.045) % 1, (t + (0.02 + a * 0.004) * np.sin(a)) % 1) for a in np.linspace(0, 4.4, 60)]
            out = np.maximum(out, ring(curl, 0.0035))
            out = np.maximum(out, leaf((cx - s * 0.035) % 1, (t + 0.03) % 1, 0.030, 0.012, s * 0.8))
        out = np.maximum(out, flower((side + 0.0) % 1, 0.25 if side == 0 else 0.75, 0.055, 6, 0.3))
        out = np.maximum(out, flower((side + 0.0) % 1, 0.75 if side == 0 else 0.25, 0.026, 6, 0.3))
    return out, out * 0.8, 0 * x


def songket():
    u, v = wrap(x * 4 + y * 4), wrap(x * 4 - y * 4)
    inside = np.maximum(np.abs(u), np.abs(v))
    lattice = edge(0.5 - inside - 0.045, 0.012) + edge(np.abs(inside - 0.40) - 0.012, 0.010)
    cell = np.maximum(np.abs(np.abs(u) - 0.0), 0)
    star = edge(np.minimum(np.abs(u) + np.abs(v) * 2.6, np.abs(v) + np.abs(u) * 2.6) - 0.26, 0.012)
    heart = edge(np.hypot(u, v) - 0.055, 0.012)
    small = edge(np.hypot(np.abs(u) - 0.24, np.abs(v) - 0.24) - 0.045, 0.012)
    out = np.clip(lattice + star - heart + small, 0, 1)
    # Gold thread lies across the cloth, so it breaks into short floats.
    float_ = 0.62 + 0.38 * (np.sin(y * 170 * 2 * np.pi) * 0.5 + 0.5)
    return out * float_, out, heart * 0.8 + 0 * cell


def kawung():
    out = np.zeros((N, N))
    third = np.zeros((N, N))
    for i in range(2):
        for j in range(2):
            for turn in (np.pi / 4, 3 * np.pi / 4):
                for s in (-1, 1):
                    cx = i / 2 + 0.25 + s * 0.125 * np.cos(turn)
                    cy = j / 2 + 0.25 + s * 0.125 * np.sin(turn)
                    dx, dy = at(cx, cy)
                    p, q = dx * np.cos(turn) + dy * np.sin(turn), -dx * np.sin(turn) + dy * np.cos(turn)
                    d = np.hypot(p / 0.105, q / 0.062) - 1
                    out = np.maximum(out, edge(d, 0.03))
                    third = np.maximum(third, edge(np.hypot((np.abs(p) - 0.042) / 0.020, q / 0.010) - 1, 0.12))
            out = np.maximum(out, flower(i / 2 + 0.25, j / 2 + 0.25, 0.026, 4, 0.0))
            out = np.maximum(out, flower(i / 2, j / 2, 0.026, 4, 0.0))
    crackle = rng.random((N, N)) > 0.995
    return np.clip(out - third - crackle * 0.4, 0, 1), 0 * x, third


if __name__ == "__main__":
    target = Path(sys.argv[1])
    for name, make in {"stripes": stripes, "wool": wool, "lace": lace, "vines": vines, "songket": songket, "kawung": kawung}.items():
        tile = Image.fromarray((np.clip(np.stack(make(), -1), 0, 1) * 255).astype(np.uint8)).resize((512, 512), Image.LANCZOS)
        save(target, f"weave-{name}.webp", tile, quality=92)
