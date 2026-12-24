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
cp content/audio/music/*.mp3 game/content/audio/
cp content/img/{french,antoine,girard,lea,paul,renaud}-*.webp game/content/img/
if [ -n "$1" ]; then
  "$1" --headless --path game --import
fi
