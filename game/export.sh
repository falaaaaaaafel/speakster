#!/bin/sh
# Makes the Linux game that can be given to somebody: game/build/speakster/
# Usage: sh game/export.sh <godot binary>   Needs the export templates of the same Godot version.
set -e
godot=$(command -v "$1")
cd "$(dirname "$0")/.."
sh game/build.sh "$godot"
out=game/build/speakster
rm -rf "$out"
mkdir -p "$out"
"$godot" --headless --path game --export-release Linux "build/speakster/speakster.x86_64"
strip "$out/libbridge.so"
cp game/bin/ggml-small-q5_1.bin "$out/"
cp game/BACA.txt "$out/"
python3 game/licences.py "$godot" > "$out/LISENSI.txt"
ls -la "$out"
