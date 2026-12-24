#!/bin/sh
# Starts the game. The first start also fetches the speech recogniser; the game plays without it too.
cd "$(dirname "$0")"
if [ ! -f ggml-small-q5_1.bin ]; then
  echo "Mengunduh pengenal suara (190 MB, sekali saja)..."
  sh fetch-ear.sh . || echo "Belum berhasil. Game tetap bisa dimainkan tanpa tombol Ucapkan; dicoba lagi lain kali."
fi
exec ./speakster.x86_64 "$@"
