# Laporan Fase 1 dan 2

24 Desember 2026. Fase 1 (inti belajar) dan Fase 2 (satu unit A1 per bahasa di web) dibangun bersama atas permintaan pemilik.

## Gerbang

| Fase | Gerbang | Status | Bukti |
|---|---|---|---|
| 1 | Simulasi 180 hari terkendali | **Lulus** | `crates/learning/src/plan.rs`: beban harian tetap terkendali, dan libur tiga minggu terserap dalam sebulan |
| 1 | Log yang diputar ulang menghasilkan keadaan sama | **Lulus** | `crates/learning/src/event.rs`: urutan acak, log dari dua perangkat, dan pencatatan satu per satu memberi hasil yang sama |
| 2 | Kelima unit lolos SPEC bagian 6 | **Langkah 1–7 dijalankan, langkah 8 belum** | Lihat "Isi" di bawah. Semua unit tetap `draft` |
| 2 | Aksesibilitas | **Lulus pemeriksaan otomatis** | axe, WCAG 2 A dan AA, terang dan gelap, lebar 320 dan 360 px, kelima bahasa. Belum diuji dengan pembaca layar sungguhan |
| 2 | Pemilik mencoba semuanya | **Belum** | Menunggu pemilik |

## Isi

| Langkah | Hasil |
|---|---|
| Jawaban buta | 36 dari 37 sama dengan kunci. Satu beda (2,7%, di atas ambang 2%) adalah "gaoxing" tanpa tanda nada, yang menurut soalnya boleh dan diterima aplikasi. Kunci yang salah: 0 |
| Tinjauan kedua | 9 masalah dan 5 saran; tidak ada kesalahan ejaan, tata bahasa, harakat, atau pinyin. Semuanya diperbaiki |
| Tinjauan atas perubahan | Satu petunjuk soal Arab kurang membantu, sudah diganti; selain itu tidak ada kesalahan. Penggantinya belum ditinjau lagi |
| Cek kamus | 90 dari 91 pemakaian kata ditemukan. Sisanya, "tschüss", ditemukan di daftar kata Jerman lain |
| Validasi mesin | Kelima unit lulus |
| Audio | 87 dari 87 baris lulus pemeriksaan otomatis. Hasil per baris ada di `content/audio/<unit>/checks.json` |

Yang diperbaiki setelah tinjauan kedua:

- Kalimat tentang diri pelajar, seperti "Nama saya Budi", sekarang diucapkan suara tokoh pelajar, bukan suara lawan bicaranya.
- Tulisan Arab dengan sebagian harakat dianggap benar. Sebelumnya مرحبًا ditandai kurang lengkap.
- Lima petunjuk soal membocorkan jawabannya, dan empat penjelasan terlalu mutlak atau kurang lengkap.
- Pelajar di unit Inggris bernama Arif, karena suara Inggris membaca "Budi" seperti "booty".

## Audio

87 dari 87 baris lulus, dan pada 86 di antaranya mesin membaca teks yang persis sama. Pada satu baris Mandarin mesin mendengar 大 (dà), bukan 哪 (nǎ), dalam 你是哪国人; itu masih di dalam batas, tetapi perlu didengarkan. Kata Arab "marhaban" semula gagal karena model mengucapkannya dua kali; sekarang hanya ucapan pertama yang diambil, lalu diperiksa ulang.

Pemeriksaan ini menguji apakah kata-katanya terbaca oleh mesin, bukan apakah suaranya alami atau emosinya terasa. Tidak ada manusia yang mendengarkannya. Uji telinga dilewati atas keputusan pemilik, bukan lulus.

## Kecepatan

Aplikasi semula menghitung ulang seluruh riwayat pada setiap jawaban. Dengan 22 ribu jawaban, kira-kira setahun belajar, itu 0,36–0,40 detik per jawaban ditambah 0,41 detik untuk menyimpan. Sekarang mencatat jawaban kurang dari 1 milidetik, dan riwayat hanya digabung ulang bila tab lain mengubahnya. Membuka aplikasi dengan riwayat sebesar itu sekitar 0,4 detik. Semua diukur di server, bukan di ponsel.

## Batas yang masih ada

- Baru satu unit per bahasa, sekitar dua pelajaran, ditambah ulangannya.
- Belum dicoba di ponsel sungguhan. Uji otomatis memakai Chrome dengan ukuran layar ponsel.
- Kemajuan hanya tersimpan di browser yang dipakai. Ada cadangan berupa teks yang disalin sendiri.
- Belum ada: tombol "Laporkan kesalahan", tujuan belajar, bacaan, latihan bicara, dan halaman Pro. Tombol lapor wajib ada sebelum isi dirilis sebagai `published_ai`.
- Isi dan suara dibuat AI. Tidak ada penutur asli yang memeriksanya.

## Keputusan yang dibutuhkan

Setuju atau tidak melanjutkan ke Fase 3: A1 lengkap untuk lima bahasa, Arab dengan dialek Levant, lalu prapesan Pro.
