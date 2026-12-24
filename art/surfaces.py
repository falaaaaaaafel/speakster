"""Turns the paintings of textures.py into surfaces for the 3D street.

Usage: surfaces.py <folder with paintings> <game/assets/street>
Walls and floors are made to repeat, parts of houses are cut out, and one texture of brush strokes
is made for every surface. Missing paintings are skipped.
"""

import pathlib
import sys

import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage

from textures import PARTS, SURFACES, WIDE

SIZE = 512
#: Parts with holes in them; the others are rectangles or arches on a plain ground.
REGULAR = {"roof", "floor", "paving", "stone", "wood"}
LEAFY = {"flowers", "ivy", "bush", "branch"}


def whole(picture, size=SIZE):
    """For tiles and planks: crops to a whole number of them, so that no tile is cut in two."""
    p = np.asarray(picture.convert("RGB"), float)
    for _ in range(2):  # first the rows, then the columns
        length, best = len(p), None
        for start in range(0, length // 5, 2):
            for end in range(int(length * 0.68), length - 14, 2):
                if start + 12 < end:
                    seam = np.abs(p[start : start + 12] - p[end : end + 12]).mean()
                    if best is None or seam < best[0]:
                        best = (seam, start, end)
        _, start, end = best
        mix = np.linspace(0, 1, 12)[:, None, None]
        out = p[start:end].copy()
        out[:12] = p[end : end + 12] * (1 - mix) + out[:12] * mix
        p = out.transpose(1, 0, 2)
    return Image.fromarray(p.astype(np.uint8)).resize((size, size), Image.LANCZOS)


def repeat(picture, size=SIZE):
    """Lays the edges over the middle of a shifted copy, so that both sides meet."""
    p = np.asarray(picture.convert("RGB").resize((size, size), Image.LANCZOS), float)
    # Large stains would show as a pattern: keep the detail and even out the slow changes.
    slow = np.stack([ndimage.gaussian_filter(p[..., c], size / 5, mode="wrap") for c in range(3)], -1)
    p = p - (slow - slow.mean((0, 1))) * 0.75
    moved = np.roll(p, (size // 2, size // 2), (0, 1))
    away = np.abs(np.arange(size) - size / 2) / (size / 2)  # 0 in the middle, 1 at the edge
    noise = ndimage.gaussian_filter(np.random.default_rng(1).normal(size=(size, size)), 14, mode="wrap")
    edge = np.maximum(away[:, None], away[None]) + noise / noise.std() * 0.05
    mix = np.clip((edge - 0.62) / 0.22, 0, 1)[..., None]
    return Image.fromarray(np.clip(p * (1 - mix) + moved * mix, 0, 255).astype(np.uint8))


def cut(picture, leafy):
    """Removes the plain ground that touches the border and crops to what is left."""
    rgb = np.asarray(picture.convert("RGB"), float)
    ground = np.median(np.concatenate([rgb[:6].reshape(-1, 3), rgb[-6:].reshape(-1, 3), rgb[:, :6].reshape(-1, 3), rgb[:, -6:].reshape(-1, 3)]), 0)
    far = np.linalg.norm(rgb - ground, axis=2)
    near = far < (46 if leafy else 26)
    labels, _ = ndimage.label(near)
    border = np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]]))
    outside = np.isin(labels, border[border > 0])
    if leafy:
        outside = near
    solid = ndimage.binary_opening(~outside, iterations=1 if leafy else 3)
    if not leafy:
        solid = ndimage.binary_fill_holes(solid)
        parts, n = ndimage.label(solid)
        if n:
            solid = parts == 1 + np.argmax(ndimage.sum(solid, parts, range(1, n + 1)))
    solid = ndimage.binary_erosion(solid, iterations=1)
    rows, columns = np.where(solid.any(1))[0], np.where(solid.any(0))[0]
    # The hidden ground takes the colour of its nearest neighbour, so that no pale line remains.
    nearest = ndimage.distance_transform_edt(~solid, return_distances=False, return_indices=True)
    filled = rgb[nearest[0], nearest[1]]
    alpha = ndimage.gaussian_filter(solid.astype(float), 0.7) * 255
    out = Image.fromarray(np.dstack([filled, alpha]).astype(np.uint8))
    return out.crop((columns[0], rows[0], columns[-1] + 1, rows[-1] + 1))


def strokes(size=512, count=2600):
    """Grey brush strokes in one main direction, laid over each other without a seam."""
    rng = np.random.default_rng(7)
    canvas = np.full((size, size), 0.5)
    for i in range(count):
        long, wide = rng.uniform(40, 96) * (1.2 - i / count), rng.uniform(9, 20) * (1.2 - i / count)
        angle, tone = rng.normal(0.9, 0.5), rng.uniform(0, 1)
        box = int(long) + 2
        y, x = np.mgrid[-box : box + 1, -box : box + 1]
        along, across = x * np.cos(angle) + y * np.sin(angle), -x * np.sin(angle) + y * np.cos(angle)
        hair = 0.75 + 0.25 * np.sin(across * 2.3 + rng.uniform(0, 6))
        mask = np.clip(1.4 - np.maximum(np.abs(along) / long * 2, np.abs(across) / wide * 2) ** 3, 0, 1) * hair * 0.7
        rows, columns = (np.arange(-box, box + 1) + rng.integers(size)) % size, (np.arange(-box, box + 1) + rng.integers(size)) % size
        patch = canvas[np.ix_(rows, columns)]
        canvas[np.ix_(rows, columns)] = patch + (tone - patch) * mask
    order = canvas.ravel().argsort().argsort().reshape(canvas.shape) / canvas.size  # evenly spread tones
    return Image.fromarray((order * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.6))


def main(source, target):
    source, target = pathlib.Path(source), pathlib.Path(target)
    target.mkdir(parents=True, exist_ok=True)
    if not (target / "brush.png").exists():
        strokes().save(target / "brush.png")
    for name in [*SURFACES, *PARTS, *WIDE]:
        file = source / f"{name}.png"
        if not file.exists():
            continue
        picture = Image.open(file)
        if name in SURFACES:
            out = whole(picture) if name in REGULAR else repeat(picture)
        elif name in PARTS:
            out = cut(picture, name in LEAFY)
        else:
            out = picture.convert("RGB")
        out.save(target / f"{name}.webp", quality=88)
        print(name, out.size)


if __name__ == "__main__":
    main(*sys.argv[1:])
