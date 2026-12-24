# Speakster (nama kerja)

RPG dunia terbuka untuk belajar bahasa asing bagi penutur Indonesia. Kota-kotanya adalah lukisan Renaisans yang warnanya hilang karena kata-katanya dilupakan. Setiap obrolan, belanja, dan pekerjaan dalam bahasa asing mengembalikan warnanya.

Sekarang baru ada **Bab 1: satu jalan di Lyon, bahasa Prancis A1**, sebagai versi uji untuk Linux.

- Spesifikasi: [docs/SPEC.md](docs/SPEC.md)
- Hasil uji dan yang belum teruji: [docs/PHASE-2-GAME-LAPORAN.md](docs/PHASE-2-GAME-LAPORAN.md)

## Membuat sendiri

Perlu Rust, CMake, Clang, Python 3, dan Godot 4.8 beserta templat ekspornya.

```sh
sh game/build.sh godot     # inti belajar, pelajaran, suara, dan lukisan; lalu buka folder game/ di Godot
sh game/export.sh godot    # permainan jadi untuk Linux, di game/build/speakster/
```

## Dibuat dengan AI

Materi, suara, musik, dan lukisan dibuat dengan AI dan diperiksa oleh AI. Belum ada penutur asli yang memeriksanya. Tokoh dan suaranya bukan orang nyata.
