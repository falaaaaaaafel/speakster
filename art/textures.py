"""Writes the list of pictures that dress the 3D street of Lyon, for generate.py.

Usage: textures.py textures.json
Surfaces are made to repeat by surfaces.py. Everything is made up in the style that the owner chose.
"""

import json
import sys

STYLE = (
    "Italian High Renaissance fresco and tempera painting, circa 1505. Fine visible brushwork, warm earthy pigments, "
    "soft even light without cast shadows, no people, no text, no letters, no frame"
)
FLAT = "Flat texture filling the whole picture edge to edge, seen exactly straight from the front, evenly spread, of {}. " + STYLE
#: One part of a house, cut out of a wall later. The plain background is easy to remove.
PART = "{}, complete and uncropped, seen exactly straight from the front in flat elevation, nothing else, plain flat {} background. " + STYLE

SURFACES = {
    "wall-rose": "old plastered house wall in faded rose pink, subtle stains and cracks, no windows",
    "wall-ochre": "old plastered house wall in warm golden ochre, subtle stains and cracks, no windows",
    "wall-cream": "old plastered house wall in pale cream, subtle stains and cracks, no windows",
    "wall-terra": "old plastered house wall in soft terracotta orange, subtle stains and cracks, no windows",
    "stone": "wall of large pale honey coloured cut limestone blocks in regular rows",
    "roof": "many overlapping rounded terracotta roof tiles in regular rows, warm red and orange",
    "cobbles": "old rounded grey and beige cobblestones seen exactly from above, tightly packed",
    "paving": "large worn pale stone paving slabs seen exactly from above, narrow joints",
    "water": "calm green river water with many small painted ripples and light reflections, seen from above",
    "grass": "short green meadow grass with tiny flowers seen exactly from above",
    "wood": "old brown oak wooden planks, vertical, fine grain",
    "floor": "old chequered café floor of cream and dark blue tiles, seen exactly from above",
    "leaves": "dense green plane tree foliage, many single leaves, light and dark green",
}
PARTS = {
    "window": ("a tall French casement window with six panes, pale stone frame and stone sill, dark blue glass with a soft reflection", "white", 384, 640),
    "window-arched": ("a Renaissance mullioned stone window with a stone cross, small leaded panes and a carved lintel", "white", 512, 640),
    "shutter": ("one single closed louvred wooden window shutter panel, sage green, iron hinges", "white", 256, 640),
    "door-green": ("an old double wooden house door, dark green, bronze lion knocker, arched pale stone frame", "white", 512, 768),
    "door-oak": ("an old carved oak door with iron nails, arched pale stone frame", "white", 512, 768),
    "door-blue": ("an old single wooden door, faded blue, small glass window, pale stone frame", "white", 448, 768),
    "front-cafe": ("the wooden shop front of an old café, deep red paint with gold lines, two large windows with lace half curtains and a glass double door in the middle", "white", 1024, 576),
    "front-bakery": ("the wooden shop front of an old bakery, golden ochre paint, a large window full of baguettes and round breads on the left and a glass door on the right", "white", 896, 576),
    "front-books": ("the wooden shop front of an old bookshop, dark green paint with gold lines, a large window full of old books and maps on the left and a glass door on the right", "white", 896, 576),
    "front-gifts": ("the wooden shop front of an old silk and puppet shop, royal blue paint with gold lines, a large window with coloured silk scarves and wooden puppets on the left and a glass door on the right", "white", 896, 576),
    "flowers": ("a long window box full of red and pink geranium flowers with green leaves", "white", 640, 320),
    "ivy": ("a large hanging branch of green ivy with many leaves, growing downwards", "white", 448, 640),
    "bush": ("one round flowering rose bush with pink roses", "white", 512, 512),
    "branch": ("one large cluster of green plane tree leaves on thin branches", "white", 512, 512),
}
WIDE = {
    "sky-day": ("a wide open sky of soft blue with large luminous white and golden cumulus clouds, only sky", 1280, 512),
    "sky-dusk": ("a wide open evening sky in rose, orange and violet with long glowing clouds, only sky", 1280, 512),
    "hill": ("a wide distant view of a long green wooded hill with a white basilica with four towers on top, small old houses with red roofs climbing the slope", 1280, 448),
    "far-bank": ("a long straight row of tall old French riverside town houses in rose, ochre and cream with red roofs, seen exactly from the front from across a river", 1280, 448),
}


def jobs() -> list[dict]:
    out = [{"file": f"{n}.png", "w": 640, "h": 640, "prompt": FLAT.format(p)} for n, p in SURFACES.items()]
    out += [{"file": f"{n}.png", "w": w, "h": h, "prompt": PART.format(p, back)} for n, (p, back, w, h) in PARTS.items()]
    out += [{"file": f"{n}.png", "w": w, "h": h, "prompt": f"A painted panorama of {p}. {STYLE}."} for n, (p, w, h) in WIDE.items()]
    return out


if __name__ == "__main__":
    with open(sys.argv[1], "w") as f:
        json.dump(jobs(), f, indent=1)
    print(len(jobs()), "pictures")
