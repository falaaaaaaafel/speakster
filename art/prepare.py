"""Turns the paintings of generate.py into the pictures of the app: webp, and cut out where needed.

Usage: prepare.py <paintings> <birefnet-lite.onnx> <output folder> [prefix ...]
Needs numpy, scipy, pillow and onnxruntime. The outline comes from BiRefNet (MIT). Pictures that are
newer than their painting are skipped.
"""

import pathlib
import sys

import numpy as np
import onnxruntime
from PIL import Image
from scipy import ndimage

PAPER = np.array([248, 238, 218], float)
SKINS = {0: (227, 177, 132), 1: (181, 122, 76), 2: (122, 74, 44)}
#: Longest side in the app.
SIZES = {"thing": 360, "person": 560, "world": 420, "tree": 460, "lamp": 420, "mailbox": 360, "animal": 300, "ride": 460, "walk": 640}


def matte(session: onnxruntime.InferenceSession, picture: Image.Image) -> np.ndarray:
    side = session.get_inputs()[0].shape[2]
    x = np.asarray(picture.resize((side, side), Image.Resampling.BILINEAR), np.float32) / 255
    x = ((x - [0.485, 0.456, 0.406]) / [0.229, 0.224, 0.225]).transpose(2, 0, 1)[None].astype(np.float32)
    y = session.run(None, {session.get_inputs()[0].name: x})[-1].squeeze()
    if y.min() < -0.01 or y.max() > 1.01:
        y = 1 / (1 + np.exp(-y))
    mask = Image.fromarray((y * 255).astype(np.uint8)).resize(picture.size, Image.Resampling.BICUBIC)
    alpha = np.clip((np.asarray(mask, float) / 255 - 0.15) / 0.7, 0, 1)
    # Crumbs that belong to nothing.
    parts, count = ndimage.label(alpha > 0.5)
    if count > 1:
        sizes = ndimage.sum_labels(np.ones_like(parts), parts, range(1, count + 1))
        keep = np.isin(parts, [i + 1 for i, s in enumerate(sizes) if s > 0.03 * sizes.max()])
        alpha *= ndimage.binary_dilation(keep, iterations=3)
    return alpha


def clean(picture: Image.Image, alpha: np.ndarray) -> np.ndarray:
    """Edge pixels take the colour of the nearest full one, so no background shines through."""
    rgb = np.asarray(picture, float)
    near = ndimage.distance_transform_edt(alpha < 0.97, return_distances=False, return_indices=True)
    return rgb[tuple(near)]


def on_paper(rgb: np.ndarray, alpha: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Leaves a thin rim of paper around the figure, the way scissors do."""
    wide = max(3.0, 0.008 * max(alpha.shape))
    far = ndimage.distance_transform_edt(alpha < 0.5)
    rim = np.clip(wide - ndimage.gaussian_filter(far, 1.2) + 0.5, 0, 1)
    full = np.maximum(alpha, rim)
    return alpha[..., None] * rgb + (1 - alpha[..., None]) * PAPER, full


def save(rgb: np.ndarray, alpha: np.ndarray, path: pathlib.Path, longest: int) -> None:
    picture = Image.fromarray(np.dstack([rgb, alpha * 255]).round().astype(np.uint8), "RGBA")
    picture = picture.crop(picture.getchannel("A").point(lambda a: 255 * (a > 12)).getbbox())
    picture.thumbnail((longest, longest), Image.Resampling.LANCZOS)
    picture.save(path, quality=84, method=6)


def main() -> None:
    source, model, out = pathlib.Path(sys.argv[1]), sys.argv[2], pathlib.Path(sys.argv[3])
    out.mkdir(parents=True, exist_ok=True)
    options = onnxruntime.SessionOptions()
    options.enable_cpu_mem_arena = False
    session = onnxruntime.InferenceSession(model, options)
    for path in sorted(source.glob("*.png")):
        name = path.stem
        if sys.argv[4:] and not name.startswith(tuple(sys.argv[4:])):
            continue
        if name.startswith(("traveller-", "head-", "clothes-")):
            continue  # traveller.py puts them together
        goal = out / f"{name}.webp"
        if goal.exists() and goal.stat().st_mtime > path.stat().st_mtime:
            continue
        picture = Image.open(path).convert("RGB")
        if name.endswith("-back") or "-room-" in name or name.startswith("ground-"):
            picture.save(goal, quality=82, method=6)
            continue
        alpha = matte(session, picture)
        rgb, full = on_paper(clean(picture, alpha), alpha)
        kind = name.split("-")[0] if name.startswith("world") else name.split("-")[1]
        save(rgb, full, goal, SIZES.get(kind, 720))
        print(f"{goal.name}: {100 * (alpha > 0.5).mean():.0f}% of the painting", flush=True)


if __name__ == "__main__":
    main()
