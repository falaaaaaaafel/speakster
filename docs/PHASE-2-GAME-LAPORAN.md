# Laporan Fase 2: Bab 1 di Lyon

24 Desember 2026. Satu bab kecil yang utuh dari RPG dunia terbuka, bahasa Prancis A1, untuk Linux. Menggantikan aplikasi web dari `docs/PHASE-2-LAPORAN.md`.

## Gerbang

| Gerbang | Status | Bukti |
|---|---|---|
| Bab bisa ditamatkan dari awal sampai cap paspor | **Lulus oleh robot** | `game/tests/play.gd` memainkan seluruh bab dua kali: pemain teliti (146 pemeriksaan) dan pemain yang selalu salah dulu (181 pemeriksaan). Tidak ada yang gagal |
| Paketnya bisa dipasang dan melanjutkan permainan | **Lulus di layar tiruan** | Paket jadi dibongkar, pengenal suara terunduh, game terbuka, dan permainan yang tersimpan bisa dilanjutkan. Dicoba di Ubuntu 24.04 tanpa kartu suara |
| Aturan belajar benar | **Lulus** | 61 tes Rust di `crates/content`, `crates/ears`, dan `crates/learning`; clippy tanpa peringatan |
| Fakta budaya bersumber | **Lulus, dua lewat ringkasan pencarian** | Lihat "Fakta" di bawah |
| Lancar di laptop tanpa kartu grafis | **Belum diuji** | Mesin pembuatnya tidak punya layar atau GPU. Permainan mengukur dirinya sendiri dalam empat detik pertama dan memilih gambar Ringan bila di bawah 45 gambar per detik |
| Pemilik mencoba dan menyetujui | **Belum** | Menunggu pemilik |

Robot membuktikan bahwa alurnya tidak macet. Robot tidak membuktikan bahwa permainannya seru, nyaman, atau membuat orang mahir.

## Yang ada di Bab 1

1. Camille menyambut di jalan yang pucat dan mengajar kata-kata pertama.
2. Membeli roti di toko Madame Renaud. Toko mendapat warnanya lagi.
3. Belajar menyebut asal, lalu menyewa sepeda dari Paul. Tepi sungai berwarna.
4. Bekerja di kafe Antoine: mendengar pesanan, mengantar ke meja, menerima koin. Lampu menyala.
5. Duel kata dengan Monsieur Girard, penjual buku yang dingin, dengan kalimat yang belum pernah muncul di pelajaran.
6. Seluruh jalan berwarna, musik dan pesta, cap pertama di paspor.

Ditambah: lorong rahasia dan boneka Guignol, benda berlabel kata, obrolan dengan Léa, toko suvenir, lemari pakaian, enam kekuatan, kartu ungkapan, ulangan sebagai titik warna di jalan, dan tombol "Langsung belajar" yang selalu ada.

Semua jawaban bisa diklik, dipilih dengan tombol 1–4, diketik di soal ketik, atau diucapkan.

## Bicara

Pengenalan suara berjalan di komputer pemakai dengan whisper.cpp. Dua ukuran model dicoba pada 17 rekaman pelajaran:

| Model | Ukuran | Cocok dengan kalimatnya | Waktu per kalimat, 2 inti server |
|---|---|---|---|
| base | 60 MB | 9 dari 17 | 0,5–0,9 detik |
| small (dipakai) | 190 MB | 14 dari 17 | 1,6–3,0 detik |

Permainan hanya mencocokkan ucapan dengan pilihan yang tampil, jadi "Ce m'appelle Boody" tetap dikenali sebagai "Je m'appelle Budi". Yang tidak tertangkap tidak pernah dihitung salah. Suara tidak disimpan dan tidak dikirim.

Ini diuji dengan suara buatan yang bersih, bukan dengan mikrofon, logat Indonesia, atau ruangan yang ramai. Di laptop lama bisa lebih lambat.

## Suara

123 kalimat Prancis direkam oleh 7 suara buatan (VoxCPM2), masing-masing dalam tempo pelan dan tempo asli. Setiap kalimat diperiksa mesin; yang gagal direkam lagi:

| Yang diperiksa | Batas | Hasil |
|---|---|---|
| Kata-katanya terbaca oleh pengenal suara (tanda baca diabaikan) | salah paling banyak 10% | 123 dari 123 lolos, 117 di antaranya tanpa salah satu huruf pun |
| Terdengar seperti tokoh yang sama | kemiripan minimal 0,45 | terendah 0,46, tengah 0,67 |
| Nadanya tidak melompat jauh dari suara asli tokoh | paling tinggi 1,7 kali | tertinggi 1,70 |

Suara Paul dan Monsieur Girard dirancang ulang karena yang pertama terdengar terlalu tinggi untuk pria. Girard masih sedikit mirip suara Budi (0,46, tepat di atas batas 0,45). Batas nada adalah aturan baru dan baru diterapkan pada bahasa Prancis; suara empat bahasa lain diperiksa dengan aturan ini saat kotanya dibuat.

Pemeriksaan ini menguji kata, tokoh, dan nada, bukan apakah suaranya alami. Tidak ada manusia yang mendengarkannya.

## Fakta

| Fakta | Sumber | Diperiksa |
|---|---|---|
| Fourvière dibangun mulai 1872 | lyon.fr | Halamannya dibaca |
| Uang sumbangan warga, diresmikan 1896 | fourviere.org | Lewat ringkasan pencarian |
| Jam astronomi Saint-Jean tercatat sejak 1383 | atlasobscura.com | Halamannya dibaca |
| Guignol sekitar 1808, Laurent Mourguet | visiterlyon.com | Lewat ringkasan pencarian; situsnya menolak dibuka otomatis |
| Sekitar 500 traboule, sekitar 50 terbuka | visiterlyon.com | Lewat ringkasan pencarian. Sumber lain menyebut 40 sampai 80 yang terbuka |
| "Bonjour" saat masuk toko, "au revoir" saat pergi | connexionfrance.com, thegoodlifefrance.com | Halamannya dibaca |

Semua kata baru dalam bahasa Prancis ditemukan di kamus Lexique 3.83. Itu berarti katanya ada, bukan bahwa kalimatnya pasti alami. **Belum ada penutur asli yang memeriksa materi ini**, dan semua isi tetap berstatus `draft`.

## Kelemahan yang sudah diketahui

- Tampilan hanya dilihat lewat potongan gambar dari mesin tanpa GPU, belum dimainkan orang.
- Air kolam di alun-alun agak gelap, dan tepi emas di tempat yang baru berwarna mungkin terlalu kuat.
- Wajah dan tubuh warga sederhana karena dibuat ringan.
- Perlu Linux dengan glibc 2.38 atau lebih baru (Ubuntu 24.04, Fedora 39, atau Arch), dan prosesor dengan AVX2 untuk tombol "Ucapkan".
- Belum ada: empat peran, pelukis saingan, simulasi ujian, tes sebelum dan sesudah, dan tombol "Laporkan kesalahan". Tombol lapor wajib ada sebelum isi dirilis sebagai `published_ai`.

## Bahan dari orang lain

Semua gratis dan boleh dipakai untuk dijual. Teks lengkapnya ikut di `LISENSI.txt` pada setiap paket.

| Bahan | Lisensi |
|---|---|
| Tubuh dan gerak tokoh, Quaternius | CC0 1.0 |
| Godot Engine, whisper.cpp, model Whisper | MIT |
| godot-rust | MPL-2.0 |
| EB Garamond, Source Sans 3 | OFL 1.1 |
| FLUX.2 [klein] 4B dan VoxCPM2, hanya alat pembuat | Apache-2.0 |

Biaya: Rp0.

## Keputusan yang dibutuhkan

Pemilik mencoba Bab 1 di laptopnya, lalu menilai: apakah lancar, apakah seru, dan apakah gayanya sudah cocok. Setelah itu yang pertama dibuat adalah kawasan Lyon yang lebih luas dengan misi sampingan (dipilih pemilik pada 24 Desember 2026).
