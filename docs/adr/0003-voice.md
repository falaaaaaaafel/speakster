# 0003: VoxCPM2 menggantikan OmniVoice, dengan emosi dan tempo per level

Status: diterima; model menunggu uji Colab.

**OmniVoice gugur.** Pembuatnya menyatakan bobotnya CC-BY-NC, tidak boleh dipakai komersial, dan belum ada versi komersial (k2-fsa/OmniVoice, issue 60 dan 258). Klipnya tidak dipakai di aplikasi. Hasil uji 23 Desember 2026: 78 dari 80 cocok; Levant 9 dari 10, Mesir 9 dari 10. Klip Prancis dan Teluk punya latar -13 sampai -27 dB pada sebagian besar klip, kemungkinan dengung.

**VoxCPM2 dipilih** karena berlisensi Apache-2.0 dan emosi serta temponya bisa diarahkan dengan kalimat. Pengembangnya menulis bahwa pemakaian komersial diizinkan dan tidak ada syarat atas audio yang dihasilkan (OpenBMB/VoxCPM, issue 415 dan 475). Risiko: data latih dirahasiakan (issue 238 dan 478).

**Tempo dibuat dari satu rekaman, bukan dua.** Setiap kalimat direkam terpisah, dipanjangkan tanpa mengubah nada, lalu disambung dengan jeda terukur. Mencari titik senyap di rekaman utuh dicoba dulu dan gagal: sebagian klip tidak punya senyap, dan titik senyap terpanjang tidak selalu di batas kalimat.

**Emosi diatur di Rust** (`crates/content/src/voice.rs`). Validasi menolak emosi yang mulai di level lebih tinggi, kalimat tanpa emosi, dan kata tunggal dengan emosi.

**Kalimat uji emosi sengaja netral dan sama** untuk semua emosi, supaya yang ditebak adalah nadanya, bukan artinya.
