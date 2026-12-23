# Laporan Fase 0

23 Desember 2026. Fase belum lulus: tiga gerbang menunggu perangkat pemilik, dan satu gerbang mengubah batas Pro.

| # | Gerbang | Status | Bukti |
|---|---|---|---|
| 1 | Suara | **OmniVoice gugur, VoxCPM2 menunggu Colab** | OmniVoice: 78 dari 80 klip cocok, tetapi bobotnya nonkomersial. Notebook baru: `evals/uji_ekspresi_speakster.ipynb`, alurnya lolos uji dengan model tiruan |
| 2 | Inti Rust di web | **Lulus di Chrome desktop, menunggu ponsel** | Siap dalam 24–29 ms; jawaban terlama 2,9 ms dari 42 (batas 100 ms), diukur di server |
| 3 | Aksara | **Lulus di Chrome desktop, menunggu ponsel** | 37 soal dan 5 dialog dijalankan otomatis; tidak ada yang meluber di lebar 320–1280 px |
| 4 | Isi | **Langkah 1–6 lulus, audio belum** | Jawaban buta: 0 dari 37 berbeda, dua putaran. Semua isi tetap `draft` |
| 5 | Suara perangkat | **Menunggu ponsel** | Server uji tidak punya suara bawaan |
| 6 | Biaya | **Gagal pada 15 menit/hari dengan Sonnet** | Sisa sekitar 31% bila 200 token berpikir per giliran; batas aman 8–13 menit. Angka taksiran |

## Yang ditemukan pemeriksaan isi

- Uji buta dan peninjauan menemukan beberapa soal yang akan menolak jawaban benar lain, salam perpisahan yang tidak masuk akal di semua dialog, dan beberapa aturan yang terlalu mutlak. Semua diperbaiki, lalu diuji lagi.
- Putaran kedua masih menemukan 1 kesalahan pada soal Prancis, sudah diperbaiki. Artinya satu putaran tinjauan tidak cukup; mulai unit berikutnya, tinjauan diulang sampai satu putaran bersih.
- Setelah putaran kedua ada perubahan yang belum ditinjau ulang: perbaikan kecil pada isi Prancis, Jerman, dan Arab, label emosi di semua bahasa, dan peran pelajar di Inggris, Prancis, dan Mandarin yang berganti dari Dewi menjadi Budi agar cocok dengan tokoh kedua.
- Kamus mencocokkan 90 dari 91 pemakaian kata. Sisanya, "tschüss", ditemukan di daftar kata Jerman lain. Kamus hanya membuktikan kata itu ada, bukan bahwa kalimatnya benar.
- Tidak ada penutur asli yang memeriksa isi ini.

## Risiko terbuka

- VoxCPM2: pembuatnya menyatakan boleh komersial, tetapi merahasiakan sumber data latih dan tidak memberi jaminan atasnya. Mutu dialek Arab belum diketahui.
- Beberapa kamus pembanding (Arramooz GPL-2, Maknuune tanpa lisensi yang ditemukan) hanya dipakai untuk mengecek, tidak ikut dikirim di aplikasi.
- Merek dan domain "Speakster" belum dicek di DJKI.
- Kode belum tersimpan di luar kontainer sementara ini.

## Keputusan yang dibutuhkan

1. Repositori GitHub untuk menyimpan proyek.
2. Setelah hasil ponsel dan Colab masuk: lanjut ke A1 atau perbaiki dulu.
