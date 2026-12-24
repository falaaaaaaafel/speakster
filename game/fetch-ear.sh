#!/bin/sh
# Fetches the free speech recogniser (190 MB, MIT) into a folder, once. Usage: sh fetch-ear.sh <folder>
set -e
ear=$1/ggml-small-q5_1.bin
[ -f "$ear" ] && exit 0
trap 'rm -f "$ear.part"' EXIT
curl -fL --progress-bar -o "$ear.part" https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-small-q5_1.bin
echo "ae85e4a935d7a567bd102fe55afc16bb595bdb618e11b2fc7591bc08120411bb  $ear.part" | sha256sum -c --quiet -
mv "$ear.part" "$ear"
