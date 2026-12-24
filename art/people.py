"""Dresses the people of the city and teaches them to move.

Usage: people.py <quaternius glb folder> <UAL1_Standard.glb> <UAL2_Standard.glb> <game/assets/people>

Bodies come from Quaternius' modular characters and movements from his Universal Animation Library,
both CC0. Every joint is rebuilt without a rotation of its own at rest, so one set of movements fits
every body. Colours become numbered slots that the game paints per person.
"""

import json
import pathlib
import struct
import sys

import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

TYPES = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}

#: name: folder, then where head, body, legs and feet come from
PEOPLE = {
    "man-shirt": ("modular_men", "Casual", "Casual", "Casual", "Casual"),
    "man-summer": ("modular_men", "Casual2", "Casual2", "Casual2", "Casual2"),
    "man-suit": ("modular_men", "Suit", "Suit", "Suit", "Suit"),
    "man-worker": ("modular_men", "Casual2", "Worker", "Worker", "Worker"),
    "man-old": ("modular_men", "Suit", "Casual", "Suit", "Suit"),
    "woman-shirt": ("modular_women", "Casual", "Casual", "Casual", "Casual"),
    "woman-dress": ("modular_women", "Adventurer", "Formal", "Formal", "Formal"),
    "woman-suit": ("modular_women", "Suit", "Suit", "Suit", "Suit"),
    "woman-young": ("modular_women", "Soldier", "Casual", "Casual", "Casual"),
}

#: our joint: (parent, bone in the bodies, bone in the movements)
JOINTS = {
    "hips": (None, "Hips", "pelvis"),
    "belly": ("hips", "Abdomen", "spine_01"),
    "waist": ("belly", "Torso", "spine_02"),
    "chest": ("waist", "Chest", "spine_03"),
    "neck": ("chest", "Neck", "neck_01"),
    "head": ("neck", "Head", "Head"),
}
for side in "LR":
    s = side.lower()
    JOINTS |= {
        f"shoulder_{s}": ("chest", f"Shoulder.{side}", f"clavicle_{s}"),
        f"arm_{s}": (f"shoulder_{s}", f"UpperArm.{side}", f"upperarm_{s}"),
        f"forearm_{s}": (f"arm_{s}", f"LowerArm.{side}", f"lowerarm_{s}"),
        f"hand_{s}": (f"forearm_{s}", f"Hand.{side}", f"hand_{s}"),
        f"leg_{s}": ("hips", f"UpperLeg.{side}", f"thigh_{s}"),
        f"shin_{s}": (f"leg_{s}", f"LowerLeg.{side}", f"calf_{s}"),
        f"foot_{s}": (f"shin_{s}", f"Foot.{side}", f"foot_{s}"),
    }
    for finger in ("Index", "Middle", "Ring", "Pinky", "Thumb"):
        for n in (1, 2, 3):
            before = f"hand_{s}" if n == 1 else f"{finger.lower()}{n - 1}_{s}"
            JOINTS[f"{finger.lower()}{n}_{s}"] = (before, f"{finger}{n}.{side}", f"{finger.lower()}_0{n}_{s}")
NAMES = list(JOINTS)

#: name in the game: (library, clip, loops)
MOVES = {
    "idle": (1, "Idle_Loop", True),
    "talk": (1, "Idle_Talking_Loop", True),
    "walk": (1, "Walk_Loop", True),
    "stroll": (1, "Walk_Formal_Loop", True),
    "jog": (1, "Jog_Fwd_Loop", True),
    "sit": (1, "Sitting_Idle_Loop", True),
    "sit_talk": (1, "Sitting_Talking_Loop", True),
    "sit_down": (1, "Sitting_Enter", False),
    "stand_up": (1, "Sitting_Exit", False),
    "dance": (1, "Dance_Loop", True),
    "interact": (1, "Interact", False),
    "pick": (1, "PickUp_Table", False),
    "repair": (1, "Fixing_Kneeling", True),
    "eat": (2, "Consume", False),
    "arms": (2, "Idle_FoldArms_Loop", True),
    "no": (2, "Idle_No_Loop", True),
    "yes": (2, "Yes", False),
    "phone": (2, "Idle_TalkingPhone_Loop", True),
    "carry": (2, "Walk_Carry_Loop", True),
    "rail": (2, "Idle_Rail_Loop", True),
}


STANDING = {"idle", "talk", "arms", "no", "yes", "phone"}


class Glb:
    def __init__(self, path):
        data = pathlib.Path(path).read_bytes()
        size = struct.unpack_from("<I", data, 12)[0]
        self.json, self.bin = json.loads(data[20 : 20 + size]), data[28 + size :]
        self.nodes = self.json["nodes"]
        self.parent = {c: i for i, n in enumerate(self.nodes) for c in n.get("children", [])}
        self.names = {n.get("name"): i for i, n in enumerate(self.nodes)}

    def read(self, index):
        a = self.json["accessors"][index]
        v, kind, width = self.json["bufferViews"][a["bufferView"]], TYPES[a["componentType"]], WIDTH[a["type"]]
        start, size = v.get("byteOffset", 0) + a.get("byteOffset", 0), np.dtype(kind).itemsize * width
        step = v.get("byteStride", size)
        raw = np.frombuffer(self.bin, np.uint8, step * (a["count"] - 1) + size, start)
        rows = np.lib.stride_tricks.as_strided(raw, (a["count"], size), (step, 1)).copy()
        out = rows.view(kind).reshape(a["count"], width)
        return out / np.iinfo(kind).max if a.get("normalized") else out

    def world(self, pose=None):
        """Matrix of every node; `pose` replaces the translation or rotation of some."""
        out = {}

        def of(i):
            if i not in out:
                n = self.nodes[i] | (pose or {}).get(i, {})
                m = np.eye(4)
                m[:3, :3] = matrix(np.array(n.get("rotation", [0, 0, 0, 1.0]))) * np.array(n.get("scale", [1, 1, 1.0]))
                m[:3, 3] = n.get("translation", [0, 0, 0])
                if "matrix" in n:
                    m = np.array(n["matrix"], float).reshape(4, 4).T
                out[i] = of(self.parent[i]) @ m if i in self.parent else m
            return out[i]

        for i in range(len(self.nodes)):
            of(i)
        return out


def matrix(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def quaternion(m):
    w = np.sqrt(max(0, 1 + m[0, 0] + m[1, 1] + m[2, 2])) / 2
    x = np.copysign(np.sqrt(max(0, 1 + m[0, 0] - m[1, 1] - m[2, 2])) / 2, m[2, 1] - m[1, 2])
    y = np.copysign(np.sqrt(max(0, 1 - m[0, 0] + m[1, 1] - m[2, 2])) / 2, m[0, 2] - m[2, 0])
    z = np.copysign(np.sqrt(max(0, 1 - m[0, 0] - m[1, 1] + m[2, 2])) / 2, m[1, 0] - m[0, 1])
    q = np.array([x, y, z, w])
    return q / np.linalg.norm(q)


def turn(m):
    """The rotation in a matrix, without its scale."""
    return m[:3, :3] / np.linalg.norm(m[:3, :3], axis=0)


class Writer:
    """Collects numbers for one glb file."""

    def __init__(self):
        self.json = {"asset": {"version": "2.0", "generator": "speakster art/people.py"}, "accessors": [], "bufferViews": [], "nodes": [], "scenes": [{"nodes": []}], "scene": 0}
        self.bin = b""

    def add(self, values, kind, shape, limits=False):
        values = np.ascontiguousarray(values, TYPES[kind])
        self.json["bufferViews"].append({"buffer": 0, "byteOffset": len(self.bin), "byteLength": values.nbytes})
        self.bin += values.tobytes() + b"\0" * (-values.nbytes % 4)
        a = {"bufferView": len(self.json["bufferViews"]) - 1, "componentType": kind, "count": len(values), "type": shape}
        if limits:
            flat = values.reshape(len(values), -1)
            a |= {"min": flat.min(0).tolist(), "max": flat.max(0).tolist()}
        self.json["accessors"].append(a)
        return len(self.json["accessors"]) - 1

    def skeleton(self, places):
        """Joints without rotation at rest. Returns the index of the first one."""
        first = len(self.json["nodes"])
        for name in NAMES:
            parent = JOINTS[name][0]
            here = places[name] - (places[parent] if parent else 0)
            node = {"name": name, "translation": here.tolist()}
            children = [first + NAMES.index(c) for c in NAMES if JOINTS[c][0] == name]
            self.json["nodes"].append(node | ({"children": children} if children else {}))
        root = len(self.json["nodes"])
        self.json["nodes"].append({"name": "body", "children": [first]})
        self.json["scenes"][0]["nodes"].append(root)
        return first

    def save(self, path):
        self.json["buffers"] = [{"byteLength": len(self.bin)}]
        text = json.dumps(self.json, separators=(",", ":"), allow_nan=False).encode()
        text += b" " * (-len(text) % 4)
        head = struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(self.bin))
        path.write_bytes(head + struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(self.bin), b"BIN\0") + self.bin)


def fingers(glb):
    """Men's fingers are numbered from 2, women's from 1."""
    shift = 0 if "Index1.L" in glb.names else 1

    def bone(joint):
        name = JOINTS[joint][1]
        if shift and name[-3].isdigit() and name[:-3] in ("Index", "Middle", "Ring", "Pinky", "Thumb"):
            number = min(int(name[-3]) + 1, 3 if name.startswith("Thumb") else 4)
            name = f"{name[:-3]}{number}{name[-2:]}"
        return name

    return bone


def slot(material, part):
    """What a colour is for, the same word in every body."""
    m = material.lower()
    if part == "Head":
        if m.startswith("skin"):
            return "skin"
        if m in ("eye", "brown") or m == "red" and part == "Head":
            return "eye"
        if m == "eyebrows":
            return "brow"
        if m.startswith(("hair", "moustache", "darkbrown")):
            return "hair"
        return "hat"
    if m.startswith("skin"):
        return "skin"
    return f"{part.lower()}-{m}"


def pieces(faces, count):
    """Number of the connected piece that each point belongs to."""
    links = coo_matrix((np.ones(len(faces) * 2), (np.r_[faces[:, 0], faces[:, 1]], np.r_[faces[:, 1], faces[:, 2]])), (count, count))
    return connected_components(links, directed=False)[1]


def soft(point, normal, faces, crease=0.45):
    """Rounds the facets: every corner takes the mean of the faces around it that look roughly its way."""
    place = np.unique(np.round(point, 4), axis=0, return_inverse=True)[1].ravel()
    tri = point[faces]
    n = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    unit = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    around = [[] for _ in range(place.max() + 1)]
    for k, f in enumerate(faces):
        for i in set(place[f]):
            around[i].append(k)
    out = normal.copy()
    for i in range(len(point)):
        k = np.array(around[place[i]], int)
        k = k[unit[k] @ normal[i] > crease] if len(k) else k
        if len(k):
            m = n[k].sum(0)
            if np.linalg.norm(m) > 1e-12:
                out[i] = m / np.linalg.norm(m)
    return out


def on_face(point, part):
    """Where a point lies on the face, in tenths of a metre around the middle between the eyes. The
    game paints eyes, lips and cheeks there; everything else gets a place far away."""
    at = np.stack([point[:, 0] / 0.1, (point[:, 1] - 1.69) / 0.1], 1)
    at[(point[:, 2] < 0.05) | (point[:, 1] < 1.555) | (part != "Head")] = 9
    return at


def body(folder, parts):
    kind = folder.name
    places, vertices, colours = {}, [], {}
    for part, source in zip(("Head", "Body", "Legs", "Feet"), parts):
        glb = Glb(folder / f"{source}.glb")
        rest, bone = glb.world(), fingers(glb)
        if part == "Head":
            places = {j: rest[glb.names[bone(j)]][:3, 3] for j in NAMES}
        ours = {bone(j): NAMES.index(j) for j in reversed(NAMES)}
        node = next(n for n in glb.nodes if "mesh" in n and n["name"].endswith(f"_{part}"))
        skin = glb.json["skins"][node["skin"]]
        inverse = glb.read(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
        bind = np.stack([rest[j] for j in skin["joints"]]) @ inverse

        def nearest(i):
            while glb.nodes[i].get("name") not in ours:
                i = glb.parent.get(i, glb.names["Hips"])
            return ours[glb.nodes[i]["name"]]

        joints = np.array([nearest(j) for j in skin["joints"]])
        for p in glb.json["meshes"][node["mesh"]]["primitives"]:
            a = p["attributes"]
            weights = glb.read(a["WEIGHTS_0"]).astype(float)
            index, spots = glb.read(a["JOINTS_0"]), glb.read(a["POSITION"])
            loose = ~(weights.sum(1) > 0)  # a few points hang on nothing: they follow their neighbour
            if loose.all():  # a whole thing without weights, such as a bag, hangs on the chest
                weights[:], index[:] = [1, 0, 0, 0], int(np.argmax(joints == NAMES.index("chest")))
                print("  hangs on the chest:", source, part, glb.json["materials"][p["material"]]["name"])
            elif loose.any():
                held = np.where(~loose)[0]
                near = held[np.linalg.norm(spots[loose][:, None] - spots[held][None], axis=2).argmin(1)]
                weights[loose], index[loose] = weights[near], index[near]
            weights /= weights.sum(1, keepdims=True)
            moved = np.einsum("nk,nkij->nij", weights, bind[index])
            point = np.einsum("nij,nj->ni", moved[:, :3, :3], spots) + moved[:, :3, 3]
            normal = np.einsum("nij,nj->ni", moved[:, :3, :3], glb.read(a["NORMAL"]))
            normal /= np.maximum(np.linalg.norm(normal, axis=1, keepdims=True), 1e-9)
            material = glb.json["materials"][p["material"]]
            name = slot(material["name"], part)
            colour = material.get("pbrMetallicRoughness", {}).get("baseColorFactor", [1, 1, 1, 1])[:3]
            faces = glb.read(p["indices"]).reshape(-1, 3).astype(int)
            normal = soft(point, normal, faces)
            groups = [(name, faces)]
            if name == "hair" and kind == "modular_women":  # the brows are two small pieces of the hair
                merged = np.unique(np.round(point, 4), axis=0, return_inverse=True)[1].ravel()
                piece = pieces(merged[faces], merged.max() + 1)[merged[faces[:, 0]]]
                small = np.isin(piece, [k for k in np.unique(piece) if (piece == k).sum() <= 24])
                front = point[faces[:, 0], 2] > places["head"][2] + 0.05
                groups = [("hair", faces[~(small & front)]), ("brow", faces[small & front])]
            if name == "skin" and part in ("Body", "Legs"):  # so that sleeves and stockings can be painted on
                main = joints[index][np.arange(len(weights)), weights.argmax(1)]
                limb = {"Body": ("shoulder", "arm", "forearm"), "Legs": ("leg", "shin")}[part]
                on = np.isin(main, [i for i, n in enumerate(NAMES) if n[:-2] in limb])[faces].sum(1) >= 2
                groups = [("skin", faces[~on]), ("arms" if part == "Body" else "calves", faces[on])]
            for name, faces in groups:
                if len(faces):
                    number = list(colours).index(name) if name in colours else len(colours)
                    colours.setdefault(name, colour)
                    vertices.append((point, normal, number, joints[index], weights, faces.ravel(), on_face(point, part)))
    return places, vertices, colours


def headscarf(places):
    """A loose scarf: a hood around the face that falls over the shoulders and the chest."""
    around, rings = 40, 22
    head, chest = places["head"], places["chest"]
    centre = head + [0, 0.135, 0.012]
    points, weights = [], []
    for r in range(rings):
        t = r / (rings - 1)
        down = np.pi * 0.80 * t / 0.62
        # Half the width of the opening for the face, as an angle: an oval from the hairline to the chin.
        height = (0.158 * np.cos(down) + 0.030) / 0.112
        hole = 0.60 * np.sqrt(max(0, 1 - height**2)) if t < 0.62 else 0
        for a in range(around + 1):
            # The first and the last point form the hem, which turns in towards the face.
            angle = hole + (2 * np.pi - 2 * hole) * np.clip((a - 1) / (around - 2), 0, 1)
            front = np.cos(angle)
            side = np.sin(angle)
            if t < 0.62:  # the hood, from the crown down to the chin
                p = centre + np.array([0.128 * np.sin(down) ** 0.85 * side, 0.158 * np.cos(down), 0.146 * np.sin(down) ** 0.85 * front - 0.012])
                if a in (0, around) and hole > 0:
                    p = centre + (p - centre) * [0.93, 0.97, 0.80]
                w = {"head": 1.0}
            else:  # the drape, from the chin to the chest
                u = (t - 0.62) / 0.38
                wide, deep = 0.085 + 0.155 * u**0.7, 0.094 + 0.118 * u**0.6
                fold = 1 + 0.045 * u * np.sin(angle * 7 + 1)
                p = np.array([wide * side * fold, centre[1] - 0.135 - 0.27 * u - 0.05 * u * max(front, 0), 0.028 + deep * front * fold])
                w = {"head": max(0, 1 - 3 * u), "neck": max(0, 1 - abs(3 * u - 1)), "chest": min(1, max(0, 3 * u - 1))}
            points.append(p)
            weights.append(w)
    points = np.array(points)
    faces = []
    row = around + 1
    for r in range(rings - 1):
        for a in range(around):
            q = [r * row + a, r * row + a + 1, (r + 1) * row + a, (r + 1) * row + a + 1]
            faces += [q[0], q[2], q[1], q[1], q[2], q[3]]
    faces = np.array(faces)
    normal = np.zeros_like(points)
    tri = points[faces.reshape(-1, 3)]
    n = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    for k in range(3):
        np.add.at(normal, faces.reshape(-1, 3)[:, k], n)
    normal /= np.maximum(np.linalg.norm(normal, axis=1, keepdims=True), 1e-9)
    normal[normal.sum(1) == 0] = [0, 1, 0]
    joints, amount = np.zeros((len(points), 4), int), np.zeros((len(points), 4))
    for i, w in enumerate(weights):
        for k, (name, value) in enumerate(w.items()):
            joints[i, k], amount[i, k] = NAMES.index(name), value
    return points, normal, joints, amount / amount.sum(1, keepdims=True), faces


def figure(name, places, parts):
    """A skeleton with one shape on it."""
    out = Writer()
    first = out.skeleton(places)
    offset, faces = 0, []
    for p in parts:
        faces.append(p[5].astype(np.uint32) + offset)
        offset += len(p[0])
    gather = lambda k: np.concatenate([p[k] for p in parts])  # noqa: E731
    colour = np.concatenate([np.full(len(p[0]), p[2]) for p in parts])
    uv = np.stack([(colour + 0.5) / 16, np.full(len(colour), 0.5)], 1)
    face = np.concatenate([p[6] if len(p) > 6 else np.full((len(p[0]), 2), 9.0) for p in parts])
    primitive = {
        "attributes": {
            "POSITION": out.add(gather(0), 5126, "VEC3", True),
            "NORMAL": out.add(gather(1), 5126, "VEC3"),
            "TEXCOORD_0": out.add(uv, 5126, "VEC2"),
            "TEXCOORD_1": out.add(face, 5126, "VEC2"),
            "JOINTS_0": out.add(gather(3), 5121, "VEC4"),
            "WEIGHTS_0": out.add(gather(4), 5126, "VEC4"),
        },
        "indices": out.add(np.concatenate(faces), 5125, "SCALAR"),
    }
    out.json["meshes"] = [{"name": name, "primitives": [primitive]}]
    inverse = np.stack([np.eye(4)] * len(NAMES))
    inverse[:, :3, 3] = -np.stack([places[n] for n in NAMES])
    matrices = out.add(inverse.transpose(0, 2, 1).reshape(-1, 16), 5126, "MAT4")
    out.json["skins"] = [{"joints": [first + i for i in range(len(NAMES))], "inverseBindMatrices": matrices, "skeleton": first}]
    out.json["nodes"].append({"name": "shape", "mesh": 0, "skin": 0})
    out.json["nodes"][first + len(NAMES)]["children"].append(len(out.json["nodes"]) - 1)
    return out, first, len(np.concatenate(faces)) // 3


def sample(times, values, at):
    """Straight lines between two keys, which is what the libraries use."""
    i = np.clip(np.searchsorted(times, at) - 1, 0, max(len(times) - 2, 0))
    if len(times) == 1:
        return values[0]
    k = np.clip((at - times[i]) / max(times[i + 1] - times[i], 1e-9), 0, 1)
    a, b = values[i].astype(float), values[i + 1].astype(float)
    if len(a) == 4 and a @ b < 0:
        b = -b
    v = a + (b - a) * k
    return v / np.linalg.norm(v) if len(a) == 4 else v


def clip(glb, name, rest, step=1 / 24):
    """Turns of every joint and the way of the hips, sampled evenly."""
    a = next(a for a in glb.json["animations"] if a["name"] == name)
    channels = [(c["target"]["node"], c["target"]["path"], glb.read(a["samplers"][c["sampler"]]["input"]).ravel(), glb.read(a["samplers"][c["sampler"]]["output"])) for c in a["channels"] if c["target"]["path"] != "scale"]
    end = max(times[-1] for _, _, times, _ in channels)
    at = np.linspace(0, end, max(2, round(end / step) + 1))
    turns, way = np.zeros((len(at), len(NAMES), 4)), np.zeros((len(at), 3))
    bones = [glb.names[JOINTS[n][2]] for n in NAMES]
    for f, t in enumerate(at):
        pose = {}
        for node, path, times, values in channels:
            pose.setdefault(node, {})[path] = sample(times, values, t)
        now = glb.world(pose)
        delta = {n: turn(now[b]) @ turn(rest[b]).T for n, b in zip(NAMES, bones)}
        for i, n in enumerate(NAMES):
            parent = JOINTS[n][0]
            turns[f, i] = quaternion(delta[parent].T @ delta[n] if parent else delta[n])
        way[f] = now[bones[0]][:3, 3] - rest[bones[0]][:3, 3]
    return at, turns, way


def soften(turns, way, places, standing):
    """The library shows a fighter: open the fists, and let people stand with their feet together."""
    rest = np.array([0, 0, 0, 1.0])
    for i, n in enumerate(NAMES):
        if n[:-1].rstrip("_")[-1:].isdigit():
            eased = rest + (turns[:, i] * np.sign(turns[:, i, 3:] + 1e-9) - rest) * 0.45
            turns[:, i] = eased / np.linalg.norm(eased, axis=1, keepdims=True)
    if not standing:
        return
    rise = -0.75 * np.minimum(way[:, 1], 0)  # up from the crouch
    way[:, 1] += rise
    long = lambda a, b: np.linalg.norm(places[a] - places[b])  # noqa: E731
    for f in range(len(turns)):
        hips = matrix(turns[f, 0])
        for s, sign in (("l", 1), ("r", -1)):
            leg, shin, foot = (NAMES.index(f"{n}_{s}") for n in ("leg", "shin", "foot"))
            one = hips @ matrix(turns[f, leg])
            two = one @ matrix(turns[f, shin])
            sole = two @ matrix(turns[f, foot])
            start = hips @ (places[f"leg_{s}"] - places["hips"])
            knee = start + one @ (places[f"shin_{s}"] - places[f"leg_{s}"])
            ankle = knee + two @ (places[f"foot_{s}"] - places[f"shin_{s}"])
            goal = np.array([sign * 0.02 + ankle[0] * 0.5, ankle[1] - rise[f], ankle[2] * 0.6])
            a, b = reach(start, goal, long(f"leg_{s}", f"shin_{s}"), long(f"shin_{s}", f"foot_{s}"), np.array([sign * 0.15, 0, 1.0]))
            down = np.array([0, -1.0, 0])
            one, two = between(down, a), between(down, b)
            turns[f, leg], turns[f, shin], turns[f, foot] = quaternion(hips.T @ one), quaternion(one.T @ two), quaternion(two.T @ sole)


def between(a, b):
    """The shortest turn from one direction to another."""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    v, c = np.cross(a, b), a @ b
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1 + c)


def reach(start, goal, upper, lower, bend):
    """Directions of two bones that lead from start to goal, with the joint pushed towards bend."""
    way = goal - start
    far = min(np.linalg.norm(way), upper + lower - 1e-4)
    way = way / np.linalg.norm(way)
    along = (upper**2 - lower**2 + far**2) / (2 * far)
    side = bend - way * (bend @ way)
    joint = start + way * along + side / np.linalg.norm(side) * np.sqrt(max(upper**2 - along**2, 0))
    return joint - start, start + way * far - joint


def tilt(degrees):
    a = np.radians(degrees)
    return np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])


def ride(places, saddle=(0, 0.93, -0.02), crank=(0, 0.33, 0.13), grip=(0.27, 1.06, 0.60)):
    """Sitting on a bicycle and pedalling once around; the library has no such movement."""
    at = np.linspace(0, 1, 25)
    turns, way = np.zeros((len(at), len(NAMES), 4)), np.zeros((len(at), 3))
    shift = np.array(saddle) - places["hips"]
    long = lambda a, b: np.linalg.norm(places[a] - places[b])  # noqa: E731
    lean = {"hips": tilt(8), "belly": tilt(16), "waist": tilt(20), "chest": tilt(22), "neck": tilt(14), "head": tilt(2)}
    for f, t in enumerate(at):
        world, spot = dict(lean), {"hips": places["hips"] + shift}
        for n in ("belly", "waist", "chest", "neck", "shoulder_l", "shoulder_r"):
            parent = JOINTS[n][0]
            spot[n] = spot[parent] + world[parent] @ (places[n] - places[parent])
        for s, sign in (("l", 1), ("r", -1)):
            world[f"shoulder_{s}"] = world["chest"]
            arm = spot[f"shoulder_{s}"] + world["chest"] @ (places[f"arm_{s}"] - places[f"shoulder_{s}"])
            hand = np.array([sign * grip[0], grip[1], grip[2] - 0.03])
            one, two = reach(arm, hand, long(f"arm_{s}", f"forearm_{s}"), long(f"forearm_{s}", f"hand_{s}"), np.array([sign * 0.6, -1, -0.3]))
            level = np.array([sign, 0, 0.0])
            world[f"arm_{s}"], world[f"forearm_{s}"] = between(level, one), between(level, two)
            world[f"hand_{s}"] = between(level, np.array([sign * 0.25, -0.25, 1.0]))
            angle = 2 * np.pi * t + (0 if sign > 0 else np.pi)
            pedal = np.array([sign * 0.13, crank[1] + 0.165 * np.cos(angle), crank[2] + 0.165 * np.sin(angle)])
            ankle = pedal + [0, 0.10, -0.10]
            hip = spot["hips"] + world["hips"] @ (places[f"leg_{s}"] - places["hips"])
            one, two = reach(hip, ankle, long(f"leg_{s}", f"shin_{s}"), long(f"shin_{s}", f"foot_{s}"), np.array([0, 0.3, 1.0]))
            down = np.array([0, -1.0, 0])
            world[f"leg_{s}"], world[f"shin_{s}"] = between(down, one), between(down, two)
            world[f"foot_{s}"] = tilt(12 + 12 * np.sin(angle))
        for i, n in enumerate(NAMES):
            parent = JOINTS[n][0]
            if n in world:
                turns[f, i] = quaternion(world[parent].T @ world[n] if parent else world[n])
            else:  # fingers around the grip
                curl = np.radians(50 if "thumb" not in n else 15)
                turns[f, i] = [0, 0, (-1 if n.endswith("l") else 1) * np.sin(curl / 2), np.cos(curl / 2)]
        way[f] = shift
    return at, turns, way


def write_moves(path, places, libraries):
    # Godot only builds a skeleton for something that wears it, so one tiny triangle does.
    dot = np.eye(3) * 1e-3
    out, first, _ = figure("dot", places, [(dot, np.ones((3, 3)), 0, np.zeros((3, 4), int), np.eye(4)[[0] * 3], np.arange(3))])
    glbs = {k: Glb(p) for k, p in libraries.items()}
    rests = {k: g.world() for k, g in glbs.items()}
    out.json["animations"] = []
    # Our people have longer legs than the figure that the movements were made for.
    taller = places["leg_l"][1] / rests[1][glbs[1].names["thigh_l"]][1, 3]
    clips = {name: clip(glbs[k], source, rests[k]) for name, (k, source, _) in MOVES.items()}
    for name, (_, turns, way) in clips.items():
        way *= taller
        soften(turns, way, places, name in STANDING)
    for name, (at, turns, way) in (clips | {"ride": ride(places)}).items():
        for i in range(len(NAMES)):  # neighbouring quaternions on the same side
            flips = np.cumprod(np.where((turns[1:, i] * turns[:-1, i]).sum(1) < 0, -1, 1))
            turns[1:, i] *= flips[:, None]
        times = out.add(at, 5126, "SCALAR", True)
        samplers, channels = [], []
        for i, n in enumerate(NAMES):
            still = np.abs(turns[:, i] - turns[0, i]).max() < 1e-4
            samplers.append({"input": times if not still else out.add(at[:1], 5126, "SCALAR", True), "output": out.add(turns[:1, i] if still else turns[:, i], 5126, "VEC4")})
            channels.append({"sampler": len(samplers) - 1, "target": {"node": first + i, "path": "rotation"}})
        samplers.append({"input": times, "output": out.add(places["hips"] + way, 5126, "VEC3")})
        channels.append({"sampler": len(samplers) - 1, "target": {"node": first, "path": "translation"}})
        out.json["animations"].append({"name": name + ("-loop" if name == "ride" or MOVES[name][2] else ""), "samplers": samplers, "channels": channels})
    out.save(path)


def main(folder, first, second, target):
    folder, target = pathlib.Path(folder), pathlib.Path(target)
    target.mkdir(parents=True, exist_ok=True)
    palettes, measure = {}, {}
    for name, (kind, *parts) in PEOPLE.items():
        places, vertices, colours = body(folder / kind, parts)
        out, _, count = figure(name, places, vertices)
        out.save(target / f"{name}.glb")
        palettes[name] = [{"slot": s, "colour": [round(float(c), 4) for c in rgb]} for s, rgb in colours.items()]
        measure[kind] = places
        print(f"{name}: {count} triangles, {', '.join(colours)}")
    point, normal, joints, weights, faces = headscarf(measure["modular_women"])
    out, _, count = figure("scarf", measure["modular_women"], [(point, normal, 0, joints, weights, faces)])
    out.save(target / "scarf.glb")
    print(f"scarf: {count} triangles")
    for kind, name in (("modular_men", "man"), ("modular_women", "woman")):
        write_moves(target / f"moves-{name}.glb", measure[kind], {1: first, 2: second})
    (target / "people.json").write_text(json.dumps(palettes, indent=1) + "\n")


if __name__ == "__main__":
    main(*sys.argv[1:])
