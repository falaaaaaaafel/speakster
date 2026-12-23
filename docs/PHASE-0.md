# Fase 0: uji risiko

Tujuan: menemukan alasan rencana ini gagal sebelum banyak yang dibangun. Tidak ada belanja di fase ini.

| # | Uji | Lulus bila | Bila gagal |
|---|---|---|---|
| 1 | **Suara.** 10 kalimat per ragam (80 klip) dan 24 klip tebak emosi dengan VoxCPM2 di Colab | Lisensi mengizinkan pemakaian komersial; ≥9 dari 10 klip per ragam cocok dan bersih; dua tokoh berbeda ≥4 semiton; tebakan emosi ≥19 dari 24 dan ≥2 dari 3 per ragam | Coba Chatterbox untuk bahasa yang gagal; dialek yang gagal ditunda |
| 2 | **Inti Rust di web.** `fsrs` dan log peristiwa dikompilasi ke WebAssembly | Berjalan di Chrome Android dan satu peramban desktop; jawaban dinilai <100 ms | Bungkus penjadwal lain di balik `Scheduler` |
| 3 | **Aksara.** Halaman uji Arab campur Indonesia, harakat, pinyin, hanzi | Urutan dan tampilan benar; papan ketik Arab dan pinyin bisa dipakai di ponsel nyata | Sederhanakan jenis soal; catat sebagai ADR |
| 4 | **Isi.** Satu unit `draft` per bahasa melewati delapan langkah di SPEC bagian 6 | Beda jawaban buta ≤2%; semua butir bersumber | Perbaiki alur, ulangi pada unit baru |
| 5 | **Suara perangkat.** Coba suara peramban untuk kelima bahasa dan dialek | Tercatat apa yang tersedia di ponsel pemilik | Tutor langsung tampil sebagai teks saja |
| 6 | **Biaya.** Hitung ulang token dengan prompt tutor yang sebenarnya | Pemakaian 15 menit per hari menyisakan ≥40% dari harga, sebelum biaya lain | Turunkan batas atau pindahkan tugas ke Haiku |

## Yang dibutuhkan dari pemilik

1. Menjalankan notebook Colab untuk uji 1 dan mendengarkan hasilnya. Kontainer ini tidak punya GPU dan tidak bisa membuka Hugging Face.
2. Membuka halaman uji di ponsel untuk uji 2, 3, dan 5.
3. Repositori GitHub untuk menyimpan kode, karena kontainer ini sementara.

## Batas uji

- Teks yang cocok setelah diubah kembali tidak membuktikan suara terdengar alami atau dialeknya tepat.
- Uji 6 tetap perkiraan sampai ada saldo API. Panggilan berbayar baru dilakukan setelah pemilik setuju.

Akhiri fase dengan laporan: yang selesai, bukti tiap gerbang, risiko, dan keputusan yang dibutuhkan. Lalu berhenti.
