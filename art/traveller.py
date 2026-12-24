"""Cuts the traveller paintings of generate.py into layers that the app puts together.

Usage: traveller.py <paintings> <birefnet-lite.onnx> <output folder> [woman|man]
Every painting is an edit of one base painting, so head and clothes fit after a small shift.
Writes head-<body>-<skin>-<hair>.webp, which ends at the neck, and clothes-<body>-<clothes>-<skin>.webp,
which has the neck and hands in the colour of that skin and no head. All share one canvas.
"""

import pathlib
import sys

import numpy as np
import onnxruntime
from PIL import Image
from scipy import ndimage

from prepare import clean, key, lab, matte

SKINS, HAIRS = 3, 4
#: A hijab covers the neck, so its layer goes lower than hair does.
VEILED = {("woman", 3)}
HEIGHT = 760


def rgb_of(values: np.ndarray) -> np.ndarray:
    y = (values[..., 0] + 16) / 116
    f = np.stack([y + values[..., 1] / 500, y, y - values[..., 2] / 200], -1)
    xyz = np.where(f > 0.2069, f**3, (f - 16 / 116) / 7.787) * [0.9505, 1, 1.089]
    c = xyz @ np.array([[3.2406, -0.9689, 0.0557], [-1.5372, 1.8758, -0.2040], [-0.4986, 0.0415, 1.0570]])
    c = np.clip(c, 0, 1)
    return 255 * np.where(c > 0.0031308, 1.055 * c ** (1 / 2.4) - 0.055, 12.92 * c)


class Figure:
    """A cut-out painting, moved onto the base where the part that did not change tells how."""

    def __init__(self, path: pathlib.Path, session: onnxruntime.InferenceSession):
        picture = Image.open(path).convert("RGB")
        self.alpha = np.maximum(matte(session, picture), key(picture))
        self.rgb = clean(picture, self.alpha)

    def grey(self) -> np.ndarray:
        return self.rgb.mean(-1) * self.alpha

    def moved(self, dy: float, dx: float, scale: float = 1) -> None:
        middle = self.alpha.shape[1] / 2
        back = np.array([1 / scale, 1 / scale])
        offset = np.array([-dy / scale, middle - (middle + dx) / scale])
        self.alpha = ndimage.affine_transform(self.alpha, back, offset, order=1)
        self.rgb = np.dstack([ndimage.affine_transform(self.rgb[..., i], back, offset, order=1, mode="nearest") for i in range(3)])


def fit(figure: Figure, base: Figure, rows: slice) -> tuple[float, float, float]:
    """The small move that makes these rows of the figure match the base best."""
    step = 2
    goal = ndimage.gaussian_filter(base.grey(), 2)[rows][::step, ::step]
    whole = ndimage.gaussian_filter(figure.grey(), 2)
    middle = whole.shape[1] / 2
    y, x = np.mgrid[rows.start : rows.stop : step, 0 : whole.shape[1] : step].astype(float)

    def miss(move: tuple[float, float, float]) -> float:
        dy, dx, scale = move
        there = ndimage.map_coordinates(whole, [(y - dy) / scale, (x - middle - dx) / scale + middle], order=1)
        return float(np.abs(there - goal).mean())

    best = (0.0, 0.0, 1.0)
    for size, zoom in ((8, 0.02), (4, 0.01), (2, 0.005), (1, 0.0025)):
        while True:
            around = [(best[0] + a * size, best[1] + b * size, best[2] + c * zoom) for a in (-1, 0, 1) for b in (-1, 0, 1) for c in (-1, 0, 1)]
            next_best = min(around, key=miss)
            if next_best == best or max(map(abs, next_best[:2])) > 60:
                break
            best = next_best
    return best


def neck_of(alpha: np.ndarray) -> int:
    """The narrowest row between the head and the shoulders."""
    width = ndimage.gaussian_filter1d((alpha > 0.5).sum(1).astype(float), 2)
    top = int(np.argmax(width > 4))
    tall = int(alpha.shape[0] - np.argmax(width[::-1] > 4)) - top
    ears = top + int(np.argmax(width[top : top + int(tall * 0.12)]))
    return ears + int(np.argmin(width[ears : top + int(tall * 0.2)]))


def skin_tone(figure: Figure, neck: int) -> np.ndarray:
    """Middle colour of the face, from cheeks to chin."""
    rows = np.arange(figure.alpha.shape[0])[:, None]
    top = int(np.argmax((figure.alpha > 0.5).any(1)))
    centre = np.average(np.arange(figure.alpha.shape[1]), weights=figure.alpha[top:neck].sum(0) + 1e-6)
    columns = np.arange(figure.alpha.shape[1])[None]
    face = (rows > top + 0.5 * (neck - top)) & (rows < top + 0.9 * (neck - top)) & (np.abs(columns - centre) < 0.22 * (neck - top))
    return np.median(lab(Image.fromarray(figure.rgb.astype(np.uint8)))[face], 0)


def skin_of(colours: np.ndarray, tone: np.ndarray, alpha: np.ndarray, neck: int) -> np.ndarray:
    """Neck, hands and feet: like the face in hue, and where a body has them."""
    hue = np.hypot(colours[..., 1] - tone[1], colours[..., 2] - tone[2])
    alike = (hue < 13) & (np.abs(colours[..., 0] - tone[0]) < 34) & (alpha > 0.5)
    tall, wide = alpha.shape
    rows, columns = np.mgrid[:tall, :wide]
    solid = alpha > 0.5
    first = np.where(solid.any(1), solid.argmax(1), wide)[:, None]
    last = np.where(solid.any(1), wide - solid[:, ::-1].argmax(1), 0)[:, None]
    bottom = int(np.flatnonzero(solid.any(1))[-1])
    size = bottom - neck
    centre = (first[neck, 0] + last[neck, 0]) / 2
    throat = (rows < neck + 0.09 * size) & (np.abs(columns - centre) < 0.075 * size)
    hands = (rows > neck + 0.36 * size) & (rows < neck + 0.66 * size) & ((columns - first < 0.1 * size) | (last - columns < 0.1 * size))
    feet = rows > neck + 0.92 * size
    found = ndimage.binary_opening(alike & (throat | hands | feet), iterations=1)
    parts, count = ndimage.label(found)
    if count:
        sizes = ndimage.sum_labels(found, parts, range(1, count + 1))
        found = np.isin(parts, [i + 1 for i, s in enumerate(sizes) if s > 60])
    return ndimage.gaussian_filter(ndimage.binary_closing(found, iterations=2).astype(float), 1.0)


def save(rgb: np.ndarray, alpha: np.ndarray, path: pathlib.Path, box: tuple[int, int, int, int]) -> None:
    picture = Image.fromarray(np.dstack([rgb, alpha * 255]).round().clip(0, 255).astype(np.uint8), "RGBA").crop(box)
    picture = picture.resize((round(picture.width * HEIGHT / picture.height), HEIGHT), Image.Resampling.LANCZOS)
    picture.save(path, quality=86, method=6)


def main() -> None:
    source, model, out = pathlib.Path(sys.argv[1]), sys.argv[2], pathlib.Path(sys.argv[3])
    options = onnxruntime.SessionOptions()
    options.enable_cpu_mem_arena = False
    session = onnxruntime.InferenceSession(model, options)
    for body in sys.argv[4:] or ("woman", "man"):
        base = Figure(source / f"traveller-{body}.png", session)
        neck = neck_of(base.alpha)
        rows = np.arange(base.alpha.shape[0])[:, None]
        body_rows, head_rows = slice(neck + 20, neck + 420), slice(0, neck)
        print(body, "neck at row", neck, flush=True)

        heads: dict[tuple[int, int], Figure] = {}
        for skin in range(SKINS):
            for hair in range(HAIRS):
                figure = Figure(source / f"head-{body}-{skin}-{hair}.png", session)
                move = fit(figure, base, body_rows)
                figure.moved(*move)
                heads[skin, hair] = figure
                print(f"head {skin} {hair} moved by {move[0]:.0f}, {move[1]:.0f}, {move[2]:.3f}", flush=True)

        clothes = {"travel": base}
        for path in sorted(source.glob(f"clothes-{body}-*.png")):
            figure = Figure(path, session)
            move = fit(figure, base, head_rows)
            figure.moved(*move)
            clothes[path.stem.split("-")[2]] = figure
            print(f"{path.stem} moved by {move[0]:.0f}, {move[1]:.0f}, {move[2]:.3f}", flush=True)

        everyone = np.max([f.alpha for f in [*heads.values(), *clothes.values()]], 0) > 0.05
        there, across = np.flatnonzero(everyone.any(1)), np.flatnonzero(everyone.any(0))
        edge = 10  # room for the paper rim that the app draws
        box = (int(across[0]) - edge, int(there[0]) - edge, int(across[-1]) + edge, int(there[-1]) + edge)

        tones = [skin_tone(heads[skin, 0], neck) for skin in range(SKINS)]
        for (skin, hair), figure in heads.items():
            end = neck + (34 if (body, hair) in VEILED else 4)
            save(figure.rgb, figure.alpha * np.clip((end - rows) / 8, 0, 1), out / f"head-{body}-{skin}-{hair}.webp", box)
        for name, figure in clothes.items():
            colours = lab(Image.fromarray(figure.rgb.clip(0, 255).astype(np.uint8)))
            tone = skin_tone(figure, neck)
            skin_area = skin_of(colours, tone, figure.alpha, neck)[..., None]
            below = figure.alpha * np.clip((rows - neck + 8) / 8, 0, 1)
            for skin, wanted in enumerate(tones):
                turned = colours - tone
                turned[..., 0] *= 0.6 + 0.4 * wanted[0] / tone[0]  # deep skin has softer highlights
                rgb = rgb_of(turned + wanted) * skin_area + figure.rgb * (1 - skin_area)
                save(rgb, below, out / f"clothes-{body}-{name}-{skin}.webp", box)
        print(body, "canvas", box, flush=True)


if __name__ == "__main__":
    main()
