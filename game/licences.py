"""Gathers the licences of everything that is inside the game into one text.

Usage: python3 game/licences.py <godot binary> > LISENSI.txt
"""

import json
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).parent.parent
SCRIPT = """extends SceneTree
func _init():
	print("<<<" + Engine.get_license_text())
	for part in Engine.get_copyright_info():
		for p in part.parts:
			print("%s: %s. %s" % [part.name, "; ".join(p.copyright), p.license])
	var texts = Engine.get_license_info()
	for name in texts:
		print("\\n--- %s\\n%s" % [name, texts[name]])
	quit()
"""


def title(text):
    print(f"\n{'=' * 80}\n{text}\n{'=' * 80}\n")


print("Speakster memakai karya berikut. Terima kasih kepada semua pembuatnya.")
title("Tubuh dan gerak tokoh: Quaternius (quaternius.com), CC0 1.0. Bentuk dan warnanya diubah.")
title("Pengenalan suara: whisper.cpp (Georgi Gerganov dkk.) dan model Whisper (OpenAI), MIT")
print("Whisper: Copyright (c) 2022 OpenAI. Teks lisensinya sama dengan yang berikut.\n")
print(next(pathlib.Path.home().glob(".cargo/registry/src/*/whisper-rs-sys-*/whisper.cpp/LICENSE")).read_text(encoding="utf-8"))
print("Lukisan dibuat dengan FLUX.2 [klein] 4B (Apache-2.0), suara dengan VoxCPM2 (Apache-2.0).\nKedua model itu tidak ikut di dalam permainan.")
title("Huruf: EB Garamond dan Source Sans 3")
print((ROOT / "game/assets/fonts/OFL.txt").read_text(encoding="utf-8"))
title("Pustaka Rust di dalam libbridge.so. Kode sumber pustaka berlisensi MPL-2.0 ada di crates.io.")
meta = json.loads(subprocess.run(["cargo", "metadata", "--format-version", "1", "--locked"], cwd=ROOT, check=True, capture_output=True, text=True).stdout)
packages = {p["id"]: p for p in meta["packages"]}
nodes = {n["id"]: n for n in meta["resolve"]["nodes"]}
todo, used = [i for i, p in packages.items() if p["name"] == "bridge"], set()
while todo:
    one = todo.pop()
    if one not in used:
        used.add(one)
        todo += [d["pkg"] for d in nodes[one]["deps"] if any(k["kind"] is None for k in d["dep_kinds"])]
seen = {}
for p in sorted((packages[i] for i in used), key=lambda p: p["name"]):
    if p["source"] is None:
        continue
    print(f"{p['name']} {p['version']}: {p['license']}. {p['repository'] or ''}")
    for file in sorted(pathlib.Path(p["manifest_path"]).parent.iterdir()):
        if file.is_file() and file.name.upper().startswith(("LICENSE", "LICENCE", "COPYING", "NOTICE", "UNLICENSE")):
            seen.setdefault(file.read_text(encoding="utf-8", errors="replace").strip(), []).append(p["name"])
for text, names in seen.items():
    print(f"\n--- {', '.join(names)}\n\n{text}")
title("Mesin permainan: Godot Engine (godotengine.org)")
with tempfile.TemporaryDirectory() as folder:
    script = pathlib.Path(folder) / "licences.gd"
    script.write_text(SCRIPT)
    out = subprocess.run([sys.argv[1], "--headless", "--script", str(script)], cwd=folder, check=True, capture_output=True, text=True).stdout
print(out.split("<<<", 1)[1])
