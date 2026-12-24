# Laporan Fase 0

23 Desember 2026, diperbarui 24 Desember. Pemilik memutuskan melewati uji telinga dan langsung membangun aplikasi. Uji yang dilewati **bukan lulus**: tiga gerbang ponsel dan uji telinga tetap tanpa bukti, dan satu gerbang mengubah batas Pro.

| # | Gerbang | Status | Bukti |
|---|---|---|---|
| 1 | Suara | **Lulus pemeriksaan otomatis; uji telinga dilewati atas keputusan pemilik** | 78 dari 80 kalimat cocok dan bersih, semua ragam ≥9 dari 10, dua tokoh berbeda 6–16 semiton. Tidak ada manusia yang mendengarkan 24 klip emosi, jadi belum terbukti emosinya terdengar. OmniVoice gugur karena bobotnya nonkomersial |
| 2 | Inti Rust di web | **Lulus di Chrome desktop, menunggu ponsel** | Siap dalam 24–29 ms; jawaban terlama 2,9 ms dari 42 (batas 100 ms), diukur di server |
| 3 | Aksara | **Lulus di Chrome desktop, menunggu ponsel** | 37 soal dan 5 dialog dijalankan otomatis; tidak ada yang meluber di lebar 320–1280 px |
| 4 | Isi | **Langkah 1–6 lulus, audio belum** | Jawaban buta: 0 dari 37 berbeda, dua putaran. Semua isi tetap `draft` |
| 5 | Suara perangkat | **Menunggu ponsel** | Server uji tidak punya suara bawaan |
| 6 | Biaya | **Gagal pada 15 menit/hari dengan Sonnet** | Sisa sekitar 31% bila 200 token berpikir per giliran; batas aman 8–13 menit. Angka taksiran |

## Batas hasil suara

- Hasil 78 dari 80 dicapai setelah tiga kali memperbaiki resep pada kalimat uji yang sama, dan tiap kalimat boleh diulang sampai 5 kali. Pada kalimat pelajaran yang baru, angka gagalnya bisa lebih tinggi.
- Kalimat uji emosi isinya sejalan dengan emosinya, bukan lagi kalimat netral yang sama seperti rencana awal, karena model tidak bisa membedakan emosi pada kalimat netral. Tebakan pada bahasa yang dipahami pemilik jadi bukti yang lebih lemah.
- Pengenal emosi otomatis membaca ketiga klip Teluk sebagai sedih. Itu petunjuk lemah, jadi Teluk paling berisiko. Dialek itu dibuat paling akhir; dengarkan dulu sebelum dimulai.

## Yang ditemukan pemeriksaan isi

- Uji buta dan peninjauan menemukan beberapa soal yang akan menolak jawaban benar lain, salam perpisahan yang tidak masuk akal di semua dialog, dan beberapa aturan yang terlalu mutlak. Semua diperbaiki, lalu diuji lagi.
- Putaran kedua masih menemukan 1 kesalahan pada soal Prancis, sudah diperbaiki. Artinya satu putaran tinjauan tidak cukup; mulai unit berikutnya, tinjauan diulang sampai satu putaran bersih.
- Setelah putaran kedua ada perubahan yang belum ditinjau ulang: perbaikan kecil pada isi Prancis, Jerman, dan Arab, label emosi di semua bahasa, dan peran pelajar di Inggris, Prancis, dan Mandarin yang berganti dari Dewi menjadi Budi agar cocok dengan tokoh kedua.
- Kamus mencocokkan 90 dari 91 pemakaian kata. Sisanya, "tschüss", ditemukan di daftar kata Jerman lain. Kamus hanya membuktikan kata itu ada, bukan bahwa kalimatnya benar.
- Tidak ada penutur asli yang memeriksa isi ini.

## Risiko terbuka

- VoxCPM2: pembuatnya menyatakan boleh komersial, tetapi merahasiakan sumber data latih dan tidak memberi jaminan atasnya. Kata-kata dialek Arab dikenali mesin (Levant 9, Mesir 9, Teluk 10 dari 10), tetapi ketepatan logatnya belum diperiksa siapa pun.
- Beberapa kamus pembanding (Arramooz GPL-2, Maknuune tanpa lisensi yang ditemukan) hanya dipakai untuk mengecek, tidak ikut dikirim di aplikasi.
- Merek dan domain "Speakster" belum dicek di DJKI.

## Keputusan yang dibutuhkan

Tidak ada. Pemilik memilih lanjut ke Fase 1 dan 2; hasilnya ada di `PHASE-2-LAPORAN.md`.
