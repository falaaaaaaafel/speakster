# Spesifikasi Speakster (nama kerja)

Versi 3, 24 Desember 2026. Versi ini menjadikan aplikasi sebuah permainan dan menaikkan tujuan ke B2. Keputusan pemilik ditandai **[P]**; pilihan pelaksana ditandai **[K]** dan boleh diubah; dugaan yang belum terbukti ditandai `HIPOTESIS`.

## 1. Misi dan prioritas

Permainan web yang membawa penutur Indonesia dewasa dari nol sampai perkiraan B2 dalam lima bahasa, siap menghadapi ujian resmi, dengan tutor AI yang konsisten, enak diajak bicara, dan cerdas.

Permainannya hanya kendaraan. Setiap misi melatih satu kemampuan bahasa, dan pilihan "Langsung belajar" selalu ada [P].

Bila bertabrakan, urutannya: **keselamatan dan kejujuran → mutu → laba → kecepatan rilis**.

## 2. Keputusan

| Bagian | Keputusan |
|---|---|
| Tujuan | Bisnis mandiri [P] |
| Modal awal | Hanya langganan Claude yang sudah ada [P] |
| Pelanggan | Semua orang dewasa (18+): inti sama, lalu pilih tujuan kerja, studi, agama, atau santai [P] |
| Bahasa | Inggris, Arab, Jerman, Prancis, Mandarin; dibuat berdampingan [P] |
| Arab | Fusha + satu dialek pilihan. Urutan pembuatan: Levant, Mesir, Teluk [P] |
| Platform | Web dulu [P]; Android dan desktop menyusul |
| Gratis | Semua A1 dan dialog bercabang [P] |
| Bentuk | Permainan: bola dunia, lima kota pop-up 3D, tokoh lukisan 2D, misi, koin, dan koleksi [P] |
| Cerita | Pelancong yang makin mandiri: menyapa (A1), kos dan belanja (A2), kerja dan teman (B1), ujian dan wawancara (B2) [P] |
| Ujian yang dituju | IELTS, Goethe-Zertifikat, DELF, HSK, dan TOAFL [P]; tidak berafiliasi dengan penyelenggaranya |
| Pro | Rp149.000 per bulan: A2–B2 dan tutor AI langsung [P] |
| Suara pelajaran | Dua tokoh sintetis tetap per bahasa, dibuat dengan VoxCPM2 bila lulus uji [P] |
| Ekspresi dan tempo | Mengikuti konteks dan level, lihat bagian 8 [P] |
| Suara tutor langsung | Teks, dibacakan suara perangkat bila tersedia; ekspresi lewat pilihan kata [P] |
| Pembuat dan pemeriksa isi | Claude; tanpa penutur asli [P] |
| Pengembalian dana | 14 hari tanpa alasan sejak pembayaran pertama, atau sejak Pro terbuka untuk prapesan [P/K] |
| Teknologi | Inti dan server Rust; antarmuka TypeScript [K] |
| Waktu pemilik | Dianggap di bawah 5 jam per minggu [K] |

## 3. Klaim yang dilarang

- "Dijamin mahir", "pasti fasih", "seperti penutur asli", atau yang setara.
- "Diperiksa penutur asli" atau "suara penutur asli". Suara dan isi harus diberi keterangan **dibuat AI**.
- "Menggantikan kursus", "tidak perlu kursus", atau "pasti lulus ujian" sebelum ada data sendiri.
- Nama ujian resmi dipakai hanya untuk menyebut ujian yang dituju. Soalnya dibuat sendiri; soal resmi ditautkan, tidak disalin.
- Hasil tes sebagai sertifikat. Tulis "perkiraan CEFR".

Jaminan produk adalah proses: peta kemampuan yang jelas, naik tingkat lewat tes, perkiraan jam sebagai rentang, dan pengembalian dana 14 hari.

## 4. Dasar bukti

Status **A** = hanya abstrak atau ringkasan yang dibaca. Status **B** = dibaca lewat ringkasan otomatis teks penuh. Jangan mengutip angka berstatus A ke pengguna sebelum makalahnya dibaca.

| Kode | Status | Aturan produk |
|---|---|---|
| E1 pengulangan berjarak (Kim & Webb 2022) | A | Semua butir memakai penjadwal; ukur ingatan tertunda |
| E2 belajar kata sengaja (Webb dkk. 2020) | A | Kenali → arti ke kata → pakai dalam kalimat |
| E3 paparan bermakna (Webb dkk. 2023) | B | Ada bacaan atau simakan di setiap sesi |
| E4 pengajaran eksplisit (Goo dkk. 2015) | A | Penjelasan singkat, lalu langsung dipakai |
| E5 koreksi memancing (Li 2010; Lyster & Saito 2010) | A | Pelajar mencoba memperbaiki sebelum melihat jawaban |
| E6 dialog bertujuan, g = 0,61 (Hou & Min 2025) | B | Percakapan selalu punya tujuan; ketepatan dilatih terpisah |
| E7 pengenalan suara (Ngo dkk. 2024) | A | Tidak menilai intonasi tanpa validasi |
| E8 mengulang tugas bicara (Lambert dkk. 2017) | A | Tugas bicara diulang dengan variasi |
| E9 AI tanpa pagar (Bastani dkk. 2025; ada koreksi yang belum dibaca) | A | Petunjuk bertingkat; tes tanpa bantuan AI |
| E10 banyak peserta gugur (Nielson 2011) | A | Sesi pendek, kembali tanpa hukuman |
| E11 pemakaian chatbot tinggi (Fang dkk. 2025) | A | Peran sahabat dibatasi; waktu layar bukan ukuran sukses |
| E12 pragmatik (Ren dkk. 2022) | A | Ragam santai dan sopan diajarkan dengan situasi |
| E13 ucapan bersambung (Omar dkk. 2022) | A | Ucapan cepat dikenalkan sejak A1 |
| E14 risiko gaul (DuBois 2019; Ensz 1986) | A | Pahami dulu; setiap butir punya label risiko |
| E15 Fusha + dialek (Huntley 2024) | A | Keduanya bersama, berlabel jelas; ukur bebannya |
| E16 AI lemah menghasilkan dialek (AL-QASIDA) | A | Dialek melewati gerbang tersendiri dan boleh gagal rilis |

## 5. Mesin belajar

- **Model pelajar:** lacak mengenali, menghasilkan, dan memakai spontan secara terpisah. Kosakata disimpan sebagai arti dan gabungan kata. Jawaban dengan bantuan bukan penguasaan mandiri.
- **Penjadwal:** crate `fsrs` di balik trait `Scheduler`, target ingatan awal 0,90. Butir baru berkurang saat tunggakan menumpuk; setelah jeda panjang, tunggakan disebar.
- **Sesi 25 dan 45 menit** (`HIPOTESIS`, dapat dikonfigurasi): mengingat 20%, masukan 30%, bentuk 15%, produksi 30%, refleksi 5%.
- **Sesi A1 sekarang:** satu bagian unit (paling banyak lima ungkapan baru) atau semua ulangan yang jatuh tempo, bukan pilihan menit. Setiap ungkapan dikenalkan, dikenali lewat suara, lalu dipakai. Yang salah muncul sekali lagi di akhir tanpa dihitung dua kali. Pilihan 10, 25, dan 45 menit dipasang setelah isinya cukup untuk mengisinya.
- **Sesi 10 menit:** ulangan singkat + satu bacaan atau simakan yang diikuti satu tugas. Ini menjaga E3. Tampilkan sebagai penjaga kebiasaan, bukan jalur cepat.
- **Tingkat kesulitan teks:** dari A2, sekitar 95–98% kata sudah dikenal. Di A1 aturan ini tidak mungkin berlaku; pakai dialog sangat pendek, maksimal lima butir baru, dengan gambar atau terjemahan (`HIPOTESIS`).
- **Kisah budaya:** satu bacaan pendek bersumber di setiap unit, diikuti satu pertanyaan (E3).
- **Kata benda di ruangan:** mengetuk benda memperdengarkan namanya. Ini hanya paparan: tidak ditanyakan, tidak dihitung, tidak memberi koin (`HIPOTESIS`).
- **Tujuan pengguna:** mengubah contoh, kosakata tambahan, dan skenario, bukan urutan inti. Ditanyakan setelah ada isi yang bisa berubah karenanya.
- **Perkiraan waktu:** tampilkan rentang jam dan lama kalendernya pada kecepatan pengguna. Angka FSI adalah jam kelas untuk penutur Inggris, bukan ramalan bagi penutur Indonesia.

### Tes

- Soal baru, tanpa bantuan, dan sebagian diulang setelah 30 hari.
- **Gedung ujian** di setiap kota memuat simulasi berbatas waktu di akhir A1, A2, B1, dan B2, dengan empat keterampilan dan susunan yang mengikuti ujian aslinya. Hasilnya menunjukkan bagian yang lemah dan misi yang memperbaikinya. Gedung ini baru dibuka setelah semua unit tingkat itu jadi [P].
- Bagian baca, simak, dan bentuk dinilai otomatis. Bicara dan menulis mendapat umpan balik, tetapi **tidak menentukan kelulusan** karena penilai AI belum divalidasi.
- Kecurangan tidak bisa dicegah di perangkat pengguna. Karena itu hasil tes tidak dihubungkan dengan uang.

## 6. Isi buatan Claude

Claude memeriksa Claude tidak setara dengan penutur asli: keduanya bisa salah dengan cara yang sama. Gerbang berikut mengurangi kesalahan, bukan menghilangkannya.

1. **Rancang** unit dari kemampuan akhir, bukan daftar kata.
2. **Tulis** dalam TOML dengan sumber tiap aturan dan status `draft`.
3. **Tinjau** di konteks baru, tanpa melihat alasan penulis.
4. **Kerjakan buta:** konteks baru menjawab semua soal tanpa kunci. Setiap beda dengan kunci diselidiki.
5. **Cek sumber:** kosakata, gender, nada, harakat, dan gaul dicocokkan dengan kamus atau korpus yang lisensinya mengizinkan. Butir tanpa sumber tidak dirilis.
6. **Validasi mesin:** skema, tautan butir, kata yang belum diajarkan, aksara, pinyin, dan emosi yang belum boleh muncul di level itu.
7. **Cek audio:** ubah kembali menjadi teks dan bandingkan. Ini menguji keterbacaan, bukan kealamian.
8. **Rilis** sebagai `published_ai` dengan tombol "Laporkan kesalahan" di setiap butir.

Ambang awal (`HIPOTESIS`): beda jawaban buta ≤2% dan nol kesalahan kunci yang diketahui. Butir yang dilaporkan dan terbukti salah ditarik, lalu pola yang sama dicari di kelima bahasa.

### Paket bahasa

Setiap bahasa adalah `LanguagePack` berisi data dan aturan; tidak ada `if language ==` di luar `langpack`.

| Bahasa | Fokus | Ragam |
|---|---|---|
| Inggris | Kala, artikel, gugus konsonan, tekanan kata | Amerika |
| Arab | Kanan ke kiri, harakat, akar kata, konsonan tebal | Fusha + Levant, Mesir, atau Teluk |
| Jerman | Gender, kasus, urutan kata | Jerman; du dan Sie |
| Prancis | Bunyi sengau, liaison, ejaan | Prancis; tu dan vous |
| Mandarin | Nada, pinyin, lalu hanzi | Putonghua, aksara sederhana |

Pengguna Arab melihat satu dialek saja. Setiap kalimat Arab berlabel "Fusha" atau nama dialeknya.

### Gaul

- Setiap butir wajib punya sumber, wilayah, padanan netral, situasi aman dan berbahaya, tingkat kekasaran, `last_verified`, dan `review_due`.
- Semua berstatus `understand_only`. Tidak ada latihan mengucapkannya.
- Tinjau tiap 12 bulan; istilah internet tiap 6 bulan. Hinaan terhadap kelompok tidak dilatih.

## 7. Tutor

Satu tokoh tetap per bahasa, dengan nama, sifat, gaya bicara, dan pengetahuan yang tersimpan di berkas berversi. Tokoh yang sama dipakai di dialog gratis, audio, dan tutor Pro.

- **Mode guru, mentor, sahabat** dipilih kode Rust, bukan model.
- **Gratis:** dialog bercabang yang ditulis lebih dulu, dengan variasi jawaban dan tujuan jelas. Jangan menyebutnya AI yang memahami jawaban bebas.
- **Pro:** Claude API lewat server. Prompt ada di `prompts/tutor.md`.
- **Model awal:** Claude Sonnet 5.6 untuk percakapan dan Claude Haiku 5.5 untuk tugas sederhana. Nama model berasal dari konfigurasi. Ubah hanya setelah dibandingkan pada percakapan uji yang sama.
- **Keluaran** divalidasi skema; satu kali ulang, lalu jawaban cadangan. Catatan `evidence` hanya usulan; Rust yang memutuskan.
- **Ingatan:** data belajar, ditambah topik pribadi hanya dengan izin. Semua dapat dilihat, diubah, dan dihapus.

### Keselamatan

Saat `safety_flag` menyala: latihan berhenti, layar bantuan dalam bahasa Indonesia tampil, dan sesi tidak dilanjutkan otomatis. Layar menyatakan bahwa tidak ada manusia yang membaca. Nomor bantuan harus dicek ke sumber resmi sebelum rilis dan setiap tiga bulan; jangan menulis nomor dari ingatan. Isi pesan pemicu tidak dimasukkan ke ingatan atau analitik.

## 8. Suara

- **Pelajaran:** audio dibuat sekali, disimpan sebagai berkas statis. Calon model: VoxCPM2, kode dan bobot Apache-2.0 menurut pembuatnya, emosi dan tempo bisa diarahkan. Data latihnya dirahasiakan, dan dialek Arab tidak disebut di dokumentasinya. Alasan meninggalkan OmniVoice ada di `docs/adr/0003-voice.md`.
- **Tokoh:** dua per bahasa. Tokoh utama adalah lawan bicara; tokoh kedua membacakan bagian pelajar (Budi, Dewi, atau Arif). Suaranya dirancang dari deskripsi, lalu satu klip acuan bernada datar dipakai untuk semua audio, karena emosi acuan terbawa ke semua rekaman. Dilarang meniru suara orang nyata tanpa izin tertulis.
- **Ekspresi:** setiap baris dialog dan kalimat contoh punya satu `mood` yang sejalan dengan isinya. Model mengikuti isi kalimat lebih kuat daripada arahan gaya, jadi emosi yang berlawanan dengan kata-katanya tidak akan terdengar. Kata yang berdiri sendiri dibaca netral dan jelas (`HIPOTESIS`; satu studi pada penutur asli dewasa menemukan emosi mengganggu belajar kata benda, dan itu bukan studi bahasa kedua).
- **Dialek yang gagal uji** ditunda. Tidak diganti suara Fusha.

| Level | Emosi yang boleh muncul | Lama ucapan | Jeda antarkalimat |
|---|---|---|---|
| A1 | Ramah, senang, kaget, minta maaf | 1,2× | 500 ms |
| A2 | Ditambah ragu, kecewa, antusias | 1,1× | 350 ms |
| B1 | Ditambah menyindir, bercanda, sungkan | asli | asli |

"Menyindir" di B1 justru berlawanan dengan kata-katanya, jadi kemungkinan besar gagal dengan model ini. Uji khusus dulu sebelum isi B1 dibuat.

Angka tempo adalah `HIPOTESIS`. Satu studi pada pelajar menengah bawah di Jepang (2016) menemukan jeda 450 ms membantu pemahaman, sedangkan ucapan yang dipelankan belum tentu; baru ringkasannya yang dibaca (status A). Setiap baris direkam sekali, lalu dipanjangkan dan jedanya diperlebar, jadi versi level dan tempo asli berasal dari rekaman yang sama. A1 dan A2 selalu punya tombol "Dengar tempo asli" (E13). Kalimat panjang di A2 butuh tanda batas frasa sebelum direkam.

**Uji:** kecocokan kata, dengung, kemiripan suara tokoh dengan acuannya, dan beda suara dua tokoh diukur otomatis. Tebakan emosi oleh pemilik (24 klip, lulus bila ≥19 benar) dilewati atas keputusannya, jadi jangan menulis bahwa emosi atau kealamian suara sudah teruji.
- **Bicara:** pengguna merekam dan membandingkan sendiri. Rekaman tetap di perangkat. Tidak ada nilai pelafalan pada versi pertama. Setiap tugas bicara punya pilihan mengetik.

## 9. Arsitektur

```text
crates/
  learning/   penjadwal, model pelajar, sesi, tes
  content/    skema, paket bahasa, validasi, penilaian jawaban
  tutor/      mode, konteks, validasi keluaran
  wasm/       jembatan inti ke web
  server/     hanya untuk Pro: akun, pembayaran, tutor
  cli/        validasi dan simulasi
web/          antarmuka TypeScript; peta 3D memakai three.js dan dimuat hanya bila WebGL ada
art/          daftar lukisan, pelukis, pemotong gambar, dan musik
content/  prompts/  evals/  docs/
```

- **Gratis tanpa server dan tanpa akun:** isi statis, kemajuan disimpan di perangkat, dengan ekspor dan impor. Beri tahu pengguna bahwa menghapus data peramban menghapus kemajuan.
- **Kemajuan** adalah log peristiwa yang hanya bertambah, sehingga keadaan bisa dihitung ulang dan nanti disinkronkan.
- **Kunci API** hanya ada di server.
- **Mutu kode:** `clippy` tanpa peringatan, galat bertipe, tanpa `unwrap()` di jalur produksi, tes sebelum logika di `learning` dan pembayaran.

## 10. Desain dan permainan

Buku pop-up bergaya lukisan Renaisans [P].

### Dunia

- **Bola dunia → kota → tempat.** Bola dunia bergaya peta tua memuat Lyon, New York, Berlin, Beirut, dan Beijing. Setiap kota adalah halaman buku yang bangunannya berdiri saat dibuka, dengan cahaya jam kota itu; malam tiba mengikuti jam pengguna.
- **Satu kawasan utuh per kota** untuk versi pertama: empat tempat misi, gedung ujian, toko suvenir, dua bangunan terkenal, dua rahasia, warga, hewan, kendaraan, dan cuaca. Kawasan lain dibuka bersama unit berikutnya.
- **Bergerak:** ketuk tempat, pelancong berjalan ke sana. Peta bisa digeser, diputar, dan diperbesar, dan setiap gerakan jari punya tombol penggantinya.
- **Tanpa WebGL** kota tampil sebagai lukisan dengan daftar tempat. Semua hal tetap bisa dilakukan.

### Tokoh

- Lukisan dua dimensi. Pakaian sehari-hari modern dengan motif tradisional; pakaian adat lengkap hanya saat perayaan [P].
- Pengguna menyusun pelancongnya sendiri: tubuh, warna kulit, rambut atau hijab atau peci, dan pakaian. Namanya tampil di paspor dan sapaan. Kalimat latihan tetap memakai Budi, Dewi, dan Arif supaya sama dengan suaranya.

### Misi dan hadiah

- Bagian unit menjadi misi: ungkapan bagian pertama di tempat A, kisah budaya di B, ungkapan bagian kedua di C, dialog di sekolah. Ulangan datang sebagai surat. Urutan dan jadwal belajar ditentukan inti belajar, bukan permainan.
- Latihan menjadi permainan kecil di tempatnya: menyusun kata seperti menata dagangan, menyimak dengan mencari siapa yang mengatakannya, mengetik di kartu pos.
- **Koin** hanya dari jawaban benar tanpa bantuan, satu per jawaban. Koin tidak dijual dan hanya bisa ditukar suvenir atau pakaian (`HIPOTESIS`: koleksi kecil membuat orang kembali tanpa terburu-buru).
- Tanpa nyawa, hitungan hari hangus, papan peringkat, hukuman, atau pengingat bernada menyalahkan.

### Aturan tampilan

- Satu tujuan dan satu tindakan utama per layar; mode terang dan gelap.
- Tata letak kanan ke kiri dan campuran Arab–Indonesia. Arab dan hanzi lebih besar dari Latin. Harakat dan pinyin bisa dimatikan.
- Teks isi minimal 16 px dan bisa diperbesar 200%. Memenuhi WCAG 2.2 AA. Benar atau salah tidak ditandai warna saja.
- Semua gerakan bisa dimatikan dan mengikuti setelan perangkat. Umpan balik soal lokal di bawah 100 ms.
- Musik dan suara kota hanya di peta, tidak pernah saat belajar, dan bisa dimatikan.

### Gambar, musik, dan fakta

- Lukisan dibuat dengan FLUX.2 [klein] 4B (Apache-2.0) di komputer sendiri dan diberi keterangan dibuat AI. Tidak menggambarkan orang nyata.
- Bangunan terkenal, makanan, dan tradisi memakai foto asli berlisensi bebas bila ada, lengkap dengan kreditnya. Sampai foto itu ada, lukisannya disebut lukisan.
- Musik digubah dan dibunyikan dengan `art/music.py`, tanpa rekaman orang lain.
- Setiap fakta budaya punya sumber yang bisa dibuka dari layarnya.

## 11. Uang

Tidak ada jaminan untung. Yang bisa dijaga adalah margin per pelanggan.

Perkiraan per pelanggan Pro per bulan, kurs Rp18.393, 2 giliran per menit, dihitung `evals/token_cost.py` dari prompt tutor yang sebenarnya. Riwayat percakapan yang terus tumbuh sudah termasuk. Jumlah token ditaksir dari panjang teks, jadi meleset ±30% masih mungkin. Harga token per 10 Desember 2026.

Sonnet 5.6 selalu berpikir sebelum menjawab dan itu tidak bisa dimatikan. Token berpikir ikut dibayar, dan jumlahnya baru diketahui setelah ada panggilan sungguhan.

| Model | Token berpikir per giliran | 5 menit/hari | 15 menit/hari | 30 menit/hari | Batas agar sisa ≥40% |
|---|---|---|---|---|---|
| Sonnet 5.6 | 200 | Rp33 ribu | Rp103 ribu | Rp227 ribu | 13 menit |
| Sonnet 5.6 | 500 | Rp54 ribu | Rp171 ribu | Rp379 ribu | 8 menit |
| Haiku 5.5 | 200 | Rp2 ribu | Rp6 ribu | Rp14 ribu | 106 menit |
| Haiku 5.5 | 500 | Rp3 ribu | Rp10 ribu | Rp23 ribu | 77 menit |

Sisa itu belum dipotong biaya pembayaran, pajak, server, dan pengembalian dana.

- **Batas awal (`HIPOTESIS`):** percakapan Sonnet setara 8 menit per hari, dapat ditabung dalam sebulan; setelah itu Haiku. Batas ditampilkan sebelum membeli. Pembagian akhir diputuskan setelah kedua model dibandingkan pada percakapan uji yang sama.
- **Rem darurat:** batas belanja API harian untuk seluruh aplikasi. Bila tercapai, dialog bercabang tetap berjalan.
- **Modal kerja:** Pro tidak dibuka sebelum prapesan menutup saldo API bulan pertama dan cadangan pengembalian dana. Uang prapesan tidak dibelanjakan sebelum Pro terbuka.
- Harga, perpanjangan, dan cara berhenti tampil sebelum membayar. Berhenti semudah berlangganan.

## 12. Privasi dan hukum

Pesan tutor Pro dikirim ke Anthropic untuk diproses; ini disebut sebelum dipakai. Sediakan ekspor dan hapus akun. Perlu ahli hukum: syarat pengembalian dana, prapesan, UU Pelindungan Data Pribadi, pajak, dan merek "Speakster".

## 13. Ukuran keberhasilan

Utama: kemampuan baru yang masih lulus tanpa bantuan setelah 30 hari, per jam belajar. Pendukung: menyelesaikan unit pertama, kembali di minggu 4, laporan kesalahan per 1.000 jawaban, serta margin per pelanggan Pro. Laporkan per bahasa dan sebutkan jumlah yang berhenti.

Pengguna gratis tidak punya akun, jadi pengukuran anonim memerlukan izin. Beta awal ini tidak bisa membuktikan keampuhan: tidak ada kelompok pembanding, dan pesertanya memilih sendiri.

## 14. Fase

| Fase | Isi | Gerbang |
|---|---|---|
| 0 | Uji risiko | Lihat `PHASE-0.md` |
| 1 | Inti belajar dan validator isi | Simulasi 180 hari terkendali; log yang diputar ulang menghasilkan keadaan sama |
| 2 | Satu unit A1 per bahasa di web, dalam bentuk permainan | Kelima unit lolos bagian 6; aksesibilitas lolos; pemilik mencoba semuanya |
| 3 | A1 lengkap sampai siap ujian, Arab dengan Levant, gedung ujian A1, dan prapesan | **10 pembayar dari 300 pencoba dalam 60 hari** |
| 4 | A2–B2 yang dirilis per tingkat, akun, pembayaran, tutor Pro | Uji tutor, keselamatan, pembelian, dan hapus akun lolos |
| 5 | Pro dibuka | Margin nyata positif selama satu bulan |
| 6 | Dialek Mesir, lalu Teluk; Android | Diputuskan per bagian dari data |

"Pencoba" adalah orang yang menyelesaikan unit pertama. Bila gerbang Fase 3 gagal, ubah harga atau isi dan uji sekali lagi sebelum membangun A2–B2. Dialek yang gagal gerbang ditunda tanpa menahan bahasa lain.

Unit berikutnya tidak ditulis sebelum unit yang sama lolos di kelima bahasa.
