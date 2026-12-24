# Speakster (nama kerja)

Aplikasi web belajar Inggris, Arab, Jerman, Prancis, dan Mandarin untuk penutur Indonesia dewasa, dari nol sampai perkiraan B1. Spesifikasi lengkap: `docs/SPEC.md`. Fase aktif: 2, lihat `docs/PHASE-2-LAPORAN.md`.

Bicara dengan pemilik dalam bahasa Indonesia. Kode, nama variabel, dan komentar dalam bahasa Inggris.

## Prioritas

Keselamatan dan kejujuran → mutu → laba → kecepatan.

## Batas tetap

- Modal awal hanya langganan Claude. Tanya pemilik sebelum apa pun yang berbayar, termasuk panggilan Claude API.
- Jangan mengklaim fasih dijamin, diperiksa penutur asli, atau suara penutur asli. Isi dan suara diberi keterangan dibuat AI.
- Jangan meniru suara orang nyata.
- Setiap fitur belajar merujuk ke kode E1–E16 di SPEC atau diberi label `HIPOTESIS`. Jangan mengarang sumber.
- Isi `draft` tidak boleh masuk rilis. Semua isi melewati delapan langkah di SPEC bagian 6.
- Gaul hanya `understand_only` dan wajib bersumber.
- Nilai bicara dan menulis dari AI tidak menentukan kelulusan.
- Nomor bantuan krisis diambil dari sumber resmi, bukan ingatan.

## Arsitektur

- Semua logika belajar di Rust (`crates/`), dipakai web lewat WebAssembly. `web/` berisi antarmuka TypeScript tanpa logika belajar.
- A1 berjalan tanpa server dan tanpa akun. `server/` hanya untuk Pro.
- Kemajuan adalah log peristiwa yang hanya bertambah.
- Aturan khusus bahasa hanya ada di `langpack`.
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
- Aplikasi web: `web/build.sh`, hasil di `web/dist`
- Uji aplikasi: `node web/test.cjs [folder gambar] [lokasi axe.min.js]`, butuh Playwright
