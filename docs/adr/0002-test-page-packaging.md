# 0002: WebAssembly dikirim sebagai modul base64 di halaman uji

Status: diterima untuk halaman uji saja.

Host halaman uji belum tentu menyajikan `.wasm` dan `.json`, jadi keduanya dibungkus sebagai modul JavaScript (403 KB sebelum kompresi). Aplikasi A1 akan memuat `.wasm` langsung, karena lebih kecil dan bisa disimpan untuk pemakaian luring.
