"""Makes the pictures of the people of the game out of the Microsoft Rocketbox library (MIT).

Usage: python -I skins.py <Microsoft-Rocketbox> <work folder of bodies.gd> <game/assets/figures> [names...]

Besides the photographs of skin and cloth, everybody whose colours can change gets masks that
say what is skin (red), upper clothes or a veil (green) and lower clothes or hair (blue), and
`figures.json` remembers the average colour of each of these.
"""

import json
import re
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

HERE = Path(__file__).resolve().parent
SIZE = 1024
MASK = 512
LEGS = ("Thigh", "Calf", "Pelvis")
FEET = ("Foot", "Toe")
SLEEVES = ("paul", "antoine", "girard", "man1", "man3", "man4", "man5")  # bare are only their hands
PRINTS = {"woman3": (0.385, (0.46, 0.68), 0.125), "man2": (0.475, (0.545, 0.835), 0.145)}  # neck, chest from and to, half width
LIDS = ("Eye", "Lip", "Tongue", "Jaw")

IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://assets/figures/%s"

[params]

compress/mode=2
compress/high_quality=false
compress/normal_map=%d
mipmaps/generate=true
process/fix_alpha_border=true
detect_3d/compress_to=0
"""


def linear(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def light(c):
    return c @ np.array([0.2126, 0.7152, 0.0722])


def islands(part):
    """Numbers every separate piece of the picture and says which bones move it."""
    uv = np.array(part["uv"])
    corners = np.array(part["corners"]).reshape(-1, 3)
    spots, same = np.unique(np.round(uv, 4), axis=0, return_inverse=True)
    same = same.reshape(-1)
    boss = np.arange(len(spots))

    def find(a):
        while boss[a] != a:
            boss[a] = boss[boss[a]]
            a = boss[a]
        return a

    for t in same[corners]:
        a, b, c = map(find, t)
        boss[b] = a
        boss[find(c)] = a
    of = np.array([find(a) for a in same[corners[:, 0]]])
    return uv, corners, of


def drawn(uv, corners, chosen, size=SIZE):
    """The part of the picture that the chosen triangles cover."""
    im = Image.new("L", (size, size), 0)
    pen = ImageDraw.Draw(im)
    for t in corners[chosen]:
        pen.polygon([(float(u * size), float(v * size)) for u, v in uv[t]], fill=255, outline=255)
    return np.array(im) > 0


def soft(mask, blur=1.2):
    return np.array(Image.fromarray((np.clip(mask, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(blur))) / 255.0


def lab(c):
    m = linear(c) @ np.array([[0.4124, 0.2126, 0.0193], [0.3576, 0.7152, 0.1192], [0.1805, 0.0722, 0.9505]]) / np.array([0.9505, 1.0, 1.089])
    f = np.where(m > 0.008856, np.cbrt(m), 7.787 * m + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def mean(picture, mask):
    if mask.sum() < 50:
        return None
    return [round(float(v), 4) for v in np.average(linear(picture[mask > 0.6]), axis=0)]


def grain(part, mask):
    """How many metres of cloth one width and one height of the picture stand for."""
    uv, corners, _ = islands(part)
    places = np.array(part["places"])
    a, b, c = (corners[:, k] for k in range(3))
    middle = np.clip((uv[corners].mean(1) * SIZE).astype(int), 0, SIZE - 1)
    here = mask[middle[:, 1], middle[:, 0]] > 0.6
    e, f = uv[b] - uv[a], uv[c] - uv[a]
    p, q = places[b] - places[a], places[c] - places[a]
    area = e[:, 0] * f[:, 1] - e[:, 1] * f[:, 0]
    good = here & (np.abs(area) > 1e-7)
    if good.sum() < 20:
        return None
    e, f, p, q, area = e[good], f[good], p[good], q[good], area[good]
    across = np.linalg.norm((p * f[:, 1:2] - q * e[:, 1:2]) / area[:, None], axis=1)
    down = np.linalg.norm((q * e[:, 0:1] - p * f[:, 0:1]) / area[:, None], axis=1)
    return [round(float(np.average(v, weights=np.abs(area))), 3) for v in (across, down)]


def plain_shirt(picture, neck, front, half):
    """Covers a print on the chest with cloth from the back, which lies above it, head down."""
    tall = int(SIZE * neck)
    y0, y1 = (int(SIZE * v) for v in front)
    x0, x1 = int(SIZE * (0.5 - half)), int(SIZE * (0.5 + half))
    back = np.flipud(picture[2 * tall - y1 : 2 * tall - y0, x0:x1])
    old = picture[y0:y1, x0:x1]
    edge = np.zeros(old.shape[:2])
    edge[14:-14, 14:-14] = 1
    edge = soft(edge, 9)[..., None]
    # The chest keeps its own light and shade, only the threads come from the back.
    calm = lambda c: np.stack([ndimage.gaussian_filter(c[..., k], 60) for k in range(3)], -1)
    new = np.clip(back * (calm(old) / np.maximum(calm(back), 0.01)) ** 0.35, 0, 1)
    picture = picture.copy()
    picture[y0:y1, x0:x1] = old * (1 - edge) + new * edge
    return picture


def sleeves(part):
    """Where the arms lie on the picture, when they lie on their side as they do for women."""
    uv = np.array(part["uv"])
    arms = np.array([("Forearm" in b or "UpperArm" in b) for b in part["bone"]])
    mine = uv[arms]
    inner = float(np.percentile(np.abs(mine[:, 0] - 0.5), 12))
    return [round(max(inner, 0.17), 3), round(float(np.percentile(mine[:, 1], 2)) - 0.02, 3), round(float(np.percentile(mine[:, 1], 98)) + 0.02, 3)]


def body_masks(picture, part, who):
    uv, corners, of = islands(part)
    bone = np.array(part["bone"])
    of_bone = bone[corners]
    has = lambda words: np.array([[any(w in b for w in words) for b in t] for t in of_bone])
    hands = has(("Finger", "Hand")).all(1)
    seen = lab(picture)
    own = np.median(seen[drawn(uv, corners, hands)], axis=0)
    far = np.sqrt(((seen[..., 0] - own[0]) / 2.6) ** 2 + (seen[..., 1] - own[1]) ** 2 + (seen[..., 2] - own[2]) ** 2)
    like_skin = far < 13
    legs, feet = has(LEGS).mean(1), has(FEET).mean(1)
    top, bottom, bare = (np.zeros((SIZE, SIZE), bool) for _ in range(3))
    for i in np.unique(of):
        mine = of == i
        area = drawn(uv, corners, mine)
        if hands[mine].mean() > 0.6:
            bare |= area
            continue
        skin = area & like_skin
        # Skin comes in large plain areas; a few warm threads in a cloth are no skin.
        skin = ndimage.binary_opening(skin, iterations=3)
        if who in SLEEVES and hands[mine].mean() == 0:
            skin &= False
        kinds, count = ndimage.label(skin)
        for k in range(1, count + 1):
            if (kinds == k).sum() > 2500:
                bare |= ndimage.binary_dilation(kinds == k, iterations=3) & area & (far < 22)
        if feet[mine].mean() > 0.5:
            continue
        if legs[mine].mean() > 0.5 and who != "woman1":  # her dress is one piece
            bottom |= area
        else:
            top |= area
    return soft(bare), soft(top & ~bare), soft(bottom & ~bare)


def head_masks(picture, part, veiled):
    uv, corners, of = islands(part)
    bone = np.array(part["bone"])[corners]
    places = np.array(part["places"])
    lids = np.array([[any(w in b for w in LIDS) for b in t] for t in bone]).any(1)
    middle = uv[corners].mean(1)
    inside = (middle[:, 0] < 0.36) & (middle[:, 1] > 0.60) & np.array([uv[corners[of == i]].reshape(-1, 2).max(0)[0] < 0.42 for i in of])
    area = drawn(uv, corners, ~inside)
    seen = lab(picture)
    cheek = np.zeros((SIZE, SIZE), bool)
    cheek[int(SIZE * 0.34) : int(SIZE * 0.40), int(SIZE * 0.40) : int(SIZE * 0.60)] = True
    own = np.median(seen[cheek], axis=0)
    dark = np.percentile(seen[..., 0][area & (seen[..., 0] < own[0] * 0.6)], 40) if (area & (seen[..., 0] < own[0] * 0.6)).sum() > 500 else own[0] * 0.3
    hair = np.clip((own[0] * 0.80 - seen[..., 0]) / max(own[0] * 0.80 - dark * 1.25, 6), 0, 1)
    around_eyes = soft(drawn(uv, corners, lids & ~inside), 8)
    hair = hair * area * (1 - around_eyes)
    veil = np.zeros((SIZE, SIZE))
    face = of == of[np.argmin(np.abs(middle - np.array([0.5, 0.40])).sum(1))]
    if veiled:
        veil = soft(drawn(uv, corners, ~inside & ~face))
        hair = hair * (1 - veil)
    skin = drawn(uv, corners, face) * (1 - hair) * (1 - veil)
    return soft(skin), veil, soft(hair, 0.8)


def save(target, name, picture, normal=0, **how):
    picture.save(target / name, "WEBP", method=5, **how)
    (target / (name + ".import")).write_text(IMPORT % (name, normal))


def make(job):
    id_, source, notes, target, dyed = job
    parts = json.loads(notes.read_text())
    folder = source / "Textures"
    code = next(folder.glob("*_body_color.tga")).name.split("_")[0]
    big = lambda part, what: Image.open(folder / f"{code}_{part}_{what}.tga")
    facts = {}
    for part in ("body", "head"):
        small = big(part, "color").convert("RGB").resize((SIZE, SIZE), Image.LANCZOS)
        if part == "body" and id_ in PRINTS:
            small = Image.fromarray((plain_shirt(np.asarray(small) / 255.0, *PRINTS[id_]) * 255).astype(np.uint8))
        save(target, f"{id_}-{part}.webp", small, quality=90)
        save(target, f"{id_}-{part}-relief.webp", big(part, "normal").convert("RGB").resize((512, 512), Image.LANCZOS), 1, quality=90)
        if dyed:
            picture = np.asarray(small) / 255.0
            masks = body_masks(picture, parts[part], id_) if part == "body" else head_masks(picture, parts[part], id_ == "woman1")
            all_ = Image.fromarray((np.stack(masks, -1) * 255).astype(np.uint8))
            save(target, f"{id_}-{part}-mask.webp", all_.resize((MASK, MASK), Image.BOX), quality=92)
            for name, mask in zip(("skin", "top", "bottom") if part == "body" else ("face", "veil", "hair"), masks):
                facts[name] = mean(picture, mask)
                if name in ("top", "bottom"):
                    facts[name + "_grain"] = grain(parts[part], mask)
    if dyed and id_[0] == "w":
        facts["sleeves"] = sleeves(parts["body"])
    if "opacity" in parts:
        hair = big("opacity", "color").convert("RGBA")
        save(target, f"{id_}-hair.webp", hair.resize((SIZE, SIZE) if id_ == "camille" else (512, 512), Image.LANCZOS), quality=90, alpha_quality=95)
        if facts.get("hair") is None and dyed:
            p = np.asarray(hair) / 255.0
            facts["hair"] = mean(p[..., :3], (p[..., 3] > 0.7) * 1.0)
    return id_, facts


if __name__ == "__main__":
    library, work, target = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
    cast = dict(re.findall(r'"(\w+)": "((?:Adults|Professions)/\w+)"', (HERE / "cast.gd").read_text()))
    chosen = sys.argv[4:] or list(cast)
    jobs = [(i, library / "Assets/Avatars" / cast[i], work / f"{i}.json", target, not i.startswith("passer")) for i in chosen]
    book = target / "figures.json"
    facts = json.loads(book.read_text()) if book.exists() else {}
    with ProcessPoolExecutor(4) as pool:
        for id_, found in pool.map(make, jobs):
            facts[id_] = found
            print(id_, found)
    book.write_text(json.dumps(facts, indent=1))
