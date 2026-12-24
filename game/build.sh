#!/bin/sh
# Builds the learning core and gathers the lessons, voices and paintings for the game.
# Usage: sh game/build.sh [godot binary]   With a Godot binary the game is also imported.
set -e
cd "$(dirname "$0")/.."
cargo build --release -p bridge
mkdir -p game/bin game/content/audio game/content/img
cp target/release/libbridge.so game/bin/
cp content/a1-01/french.toml game/content/
cp content/audio/fr-a1-01/*.mp3 game/content/audio/
cp content/audio/fr-a1-01/lips.json game/content/
cp content/audio/music/*.mp3 game/content/audio/
for who in french antoine girard lea paul renaud; do
  cp content/img/$who-*.webp game/content/img/
done
# The open speech recogniser (whisper.cpp, MIT). Without it the microphone is not offered.
sh game/fetch-ear.sh game/bin
if [ -n "$1" ]; then
  "$1" --headless --path game --import
fi
