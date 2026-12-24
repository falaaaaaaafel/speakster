#!/bin/sh
# Makes the Linux game that can be given to somebody: game/build/speakster/ and game/build/speakster-bab1.tar.xz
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
cp game/BACA.txt game/mulai.sh game/fetch-ear.sh "$out/"
python3 game/licences.py "$godot" > "$out/LISENSI.txt"
tar -C game/build --owner=0 --group=0 -cf - speakster | xz -T2 -6 > game/build/speakster-bab1.tar.xz
ls -la "$out" game/build/speakster-bab1.tar.xz
