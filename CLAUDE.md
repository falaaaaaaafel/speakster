# Speakster (nama kerja)

RPG dunia terbuka untuk belajar Inggris, Arab, Jerman, Prancis, dan Mandarin bagi penutur Indonesia dewasa, dari nol sampai perkiraan B2 dan siap ujian resmi. Linux dulu, lalu Android. Permainannya hanya kendaraan: setiap misi melatih satu kemampuan. Spesifikasi lengkap: `docs/SPEC.md`. Fase aktif: 2 (Bab 1 di Lyon), lihat `docs/PHASE-2-GAME-LAPORAN.md`.

Bicara dengan pemilik dalam bahasa Indonesia. Kode, nama variabel, dan komentar dalam bahasa Inggris.

## Prioritas

Keselamatan dan kejujuran → mutu → laba → kecepatan.

## Batas tetap

- Modal awal hanya langganan Claude. Tanya pemilik sebelum apa pun yang berbayar, termasuk panggilan Claude API.
- Jangan mengklaim fasih atau lulus ujian dijamin, diperiksa penutur asli, atau suara penutur asli. Isi, gambar, dan suara diberi keterangan dibuat AI.
- Jangan meniru suara orang nyata.
- Setiap fitur belajar merujuk ke kode E1–E16 di SPEC atau diberi label `HIPOTESIS`. Jangan mengarang sumber.
- Isi `draft` tidak boleh masuk rilis. Semua isi melewati delapan langkah di SPEC bagian 6.
- Gaul hanya `understand_only` dan wajib bersumber.
- Nilai bicara dan menulis dari AI tidak menentukan kelulusan.
- Nomor bantuan krisis diambil dari sumber resmi, bukan ingatan.

## Arsitektur

- Semua logika belajar di Rust (`crates/`), dipakai Godot lewat `crates/bridge`. `game/` berisi GDScript tanpa logika belajar: dunia, kamera, tokoh, dan layar.
- A1 berjalan tanpa server dan tanpa akun. `server/` hanya untuk Pro.
- Kemajuan adalah log peristiwa yang hanya bertambah.
- Aturan khusus bahasa hanya ada di `langpack`; tampilan tiap kota hanya di berkas kotanya (`game/scripts/world/lyon.gd`).
- Koin, toko, kartu, duel, dan rahasia tidak boleh mengubah apa yang diajarkan atau kapan diulang.
- Repo ini publik. Isi Pro (A2–B2) disimpan di repo privat terpisah; ingatkan pemilik sebelum isi Pro pertama dibuat.
- Kunci API hanya di server; nama model dari konfigurasi.

## Cara kerja

- Kerjakan satu fase, buktikan gerbangnya, laporkan, lalu berhenti menunggu persetujuan.
- Tulis satu unit untuk kelima bahasa dan luluskan semuanya sebelum unit berikutnya.
- Tes sebelum logika di `learning` dan pembayaran. Jalankan format, clippy, dan tes sebelum menyatakan selesai.
- Periksa dokumentasi resmi sebelum memakai API pustaka. `fsrs` 6.7.0 ditarik dari crates.io; jangan dipakai.
- Laporkan kegagalan apa adanya. Data palsu harus diberi label.
- Pilih sendiri hal yang mudah diubah dan catat. Tanya pemilik soal biaya, hukum, privasi, dan hal yang sulit dibatalkan.
- Pemilik punya sekitar 5 jam per minggu: minta hanya hal yang tidak bisa dikerjakan di sini, sekaligus dalam satu daftar.

## Perintah

- Tes: `cargo fmt --check && cargo clippy --workspace --all-targets -- -D warnings && cargo test --workspace`
- Validasi isi: `cargo run -p cli -- validate content/a1-01`
- Uji buta: `cargo run -p cli -- quiz content/a1-01 > quiz.json`, minta konteks baru menjawab ke `answers.json`, lalu `cargo run -p cli -- grade content/a1-01 answers.json`
- Cek kamus: `python3 evals/check_sources.py content/a1-01 <folder kamus>`
- Uji suara (sekitar 1 jam tanpa GPU, butuh memori 12 GB): `python3 evals/voice_test.py <folder model> <folder hasil>`; tes alatnya: `python3 -m unittest discover evals`
- Rekam pelajaran (sekitar 1 jam tanpa GPU, butuh memori 12 GB): `python3 evals/record_lessons.py <folder model> <folder kerja> content/a1-01`
- Permainan: `sh game/build.sh <godot 4.8>`, lalu `<godot> --path game`
- Tamatkan bab otomatis (sekitar 1 menit): `<godot> --headless --path game res://tests/play.tscn`, tambah `-- clumsy` untuk pemain yang sering salah
- Foto layar: `<godot> --path game res://tests/tour.tscn -- <awalan gambar> city bag:map duel`, langkah lain di `game/tests/tour.gd`
- Suara warga baru: `python3 evals/cast_citizens.py <folder model> <folder kerja> content/a1-01/french.toml`
- Lukisan (sekitar 1 menit per gambar tanpa GPU): `python3 art/jobs.py jobs.json`, `python3 art/generate.py <folder model> <lukisan> jobs.json`, lalu `python3 art/prepare.py <lukisan> <birefnet-lite.onnx> content/img`
- Musik: `python3 art/music.py content/audio/music`
