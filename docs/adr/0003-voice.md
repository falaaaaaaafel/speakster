# 0003: VoxCPM2 menggantikan OmniVoice, dengan emosi dan tempo per level

Status: diterima. Uji telinga dilewati atas keputusan pemilik (24 Desember 2026), jadi emosi dan kealamiannya belum dinilai manusia.

**OmniVoice gugur.** Pembuatnya menyatakan bobotnya CC-BY-NC, tidak boleh dipakai komersial, dan belum ada versi komersial (k2-fsa/OmniVoice, issue 60 dan 258). Klipnya tidak dipakai di aplikasi. Hasil uji 23 Desember 2026: 78 dari 80 cocok; Levant 9 dari 10, Mesir 9 dari 10. Klip Prancis dan Teluk punya latar -13 sampai -27 dB pada sebagian besar klip, kemungkinan dengung.

**VoxCPM2 dipilih** karena berlisensi Apache-2.0 dan emosi serta temponya bisa diarahkan dengan kalimat. Pengembangnya menulis bahwa pemakaian komersial diizinkan dan tidak ada syarat atas audio yang dihasilkan (OpenBMB/VoxCPM, issue 415 dan 475). Risiko: data latih dirahasiakan (issue 238 dan 478).

**Tempo dibuat dari satu rekaman, bukan dua.** Satu baris direkam utuh, dipanjangkan tanpa mengubah nada, lalu jeda antarkalimatnya diperlebar. Jeda hanya ditambah di tempat pembicara memang berhenti (senyap ≥150 ms). Merekam tiap kalimat terpisah dicoba dulu dan ditinggalkan: emosinya terputus di tengah baris.

**Emosi diatur di Rust** (`crates/content/src/voice.rs`). Validasi menolak emosi yang mulai di level lebih tinggi, kalimat tanpa emosi, dan kata tunggal dengan emosi.

**Suara acuan harus datar.** Emosi klip acuan terbawa ke semua rekaman. Dengan acuan yang ramah, "minta maaf" di Inggris dan Jerman tetap terdengar gembira menurut pengenal emosi. Dengan acuan datar, hasilnya baru berbeda.

**Kata-kata harus sejalan dengan emosinya.** VoxCPM2 mengikuti isi kalimat lebih kuat daripada arahan gaya. Kalimat netral yang sama untuk semua emosi gagal terdengar berbeda, dengan arahan lemah maupun kuat. Karena itu uji emosi memakai kalimat yang isinya cocok dengan emosinya, seperti di pelajaran. Akibatnya, ujinya lebih mudah: pendengar yang paham bahasanya bisa menebak dari kata.

**Setiap tokoh dipilih lewat casting.** Kecepatan, kejelasan, dan tinggi suara satu klip acuan menurun ke semua kalimat tokoh itu. Karena itu dibuat sampai 8 calon, lalu diambil yang ucapannya benar, temponya tenang, dan berbeda ≥5 semiton dari tokoh satunya. Tanpa langkah ini, sebagian kalimat Jerman dan Prancis hampir dua kali lebih cepat daripada yang lain, dan 3 dari 10 kalimat Fusha salah ucap.

**Rekaman yang jelek diulang, paling banyak 5 kali.** Diperiksa otomatis: kata yang dikenali, dengung, kemiripan suara, dan kecepatan. Yang sedikit terlalu cepat dipelankan paling banyak 1,2×. Batas kecepatan per bahasa adalah pilihan sendiri (`HIPOTESIS`), kira-kira median kecepatan di uji pertama, kecuali Mandarin yang sengaja dibuat lebih pelan karena mediannya terlalu cepat untuk pemula.

**Pengenal emosi otomatis (emotion2vec+) hanya petunjuk.** Hasilnya sering tidak masuk akal, misalnya kalimat ramah dibaca sebagai takut. Emosi hanya bisa diluluskan oleh telinga manusia, dan itu belum terjadi.
