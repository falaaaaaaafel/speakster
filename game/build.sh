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
for who in french antoine girard lea paul renaud; do
  cp content/img/$who-*.webp game/content/img/
done
# The open speech recogniser (whisper.cpp, MIT). Without it the microphone is not offered.
ear=game/bin/ggml-small-q5_1.bin
if [ ! -f "$ear" ]; then
  curl -fL -o "$ear.part" https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-small-q5_1.bin
  echo "ae85e4a935d7a567bd102fe55afc16bb595bdb618e11b2fc7591bc08120411bb  $ear.part" | sha256sum -c - && mv "$ear.part" "$ear"
fi
if [ -n "$1" ]; then
  "$1" --headless --path game --import
fi
