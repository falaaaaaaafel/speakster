# Jeda proyek, 24 Desember 2026

Proyek dihentikan sementara atas permintaan pemilik. Berkas ini mencatat posisi terakhir supaya bisa dilanjutkan tanpa mengulang.

## Yang sedang dikerjakan

Mengganti semua tokoh Bab 1 (Lyon) dengan tokoh realistis dan gerakan rekaman manusia.
Paket yang terakhir dikirim (`speakster-bab1`) masih memakai tokoh lama. Kode di sini belum dikemas ulang.

## Sudah jadi

- 24 tokoh dari Microsoft Rocketbox (MIT, `game/assets/figures/LICENSE.md`): Camille, lima warga, delapan pejalan kaki, sepuluh pelancong (satu berhijab).
- Gerakan dari rekaman, kaki yang tidak meluncur, kepala dan mata yang mengikuti lawan bicara, napas, kedipan, ekspresi.
- Warna kulit, rambut atau hijab, dan baju; motif garis, wol, renda, sulur, songket, dan kawung di kain.
- Bibir mengikuti suara untuk 246 rekaman (`art/lips.py`, `content/audio/fr-a1-01/lips.json`).
- Obrolan dari dekat, Camille 3D di pelajaran, layar pilih orang.
- Kedua pemain robot melewati seluruh bab: 146 dan 181 pemeriksaan, 0 gagal.

## Belum selesai

1. `Lesson._freeze` menulis satu galat mesin saat berjalan tanpa layar (tes tetap lulus).
2. Belum dilihat gambarnya: duel dari dekat, tamu kafe yang duduk, membawa nampan, duduk di bangku, tarian akhir, cermin di tas, posisi pelancong di layar paspor.
3. Bibir masih meleset di awal atau akhir pada sekitar 20 rekaman, misalnya `card-origine` dan `talk-bike-b`.
4. Tokoh lama (`game/assets/people`, `art/people.py`) dan lukisan potret lama belum dibuang.
5. Lisensi Rocketbox belum masuk `game/licences.py`; laporan, README, dan SPEC belum diperbarui.
6. Belum dijalankan ulang: `cargo test`, clippy, tes suara, `hear.tscn`, uji paket.
7. Paket baru dan film pendek belum dibuat.
8. Kelancaran di laptop tanpa kartu grafis belum diuji.

## Membuat ulang tokoh

Sumbernya https://github.com/microsoft/Microsoft-Rocketbox (commit `0943055d`). Urutannya: `art/figures/moves.gd`, `bodies.gd`, `skins.py`, `weaves.py`; cara pakai ada di awal tiap berkas.
Godot 4.8 merusak tubuh yang bertulang bila angkanya dipadatkan, jadi `bodies.gd` tidak memadatkannya.
