# PrintReceipt

[![Versi Aplikasi](https://img.shields.io/github/v/release/cuoraex/PrintReceipt?style=flat-square&logo=github&label=APP&color=2ea043)](https://github.com/cuoraex/PrintReceipt/releases/latest)
[![Jumlah Unduhan](https://img.shields.io/github/downloads/cuoraex/PrintReceipt/total?style=flat-square&label=DOWNLOADS&color=9c9c1c)](https://github.com/cuoraex/PrintReceipt/releases)

## Tautan

- Donasi via Tako: <https://tako.id/Cuoraex>

**PrintReceipt** adalah aplikasi cetak struk thermal Bluetooth **100% offline** yang dibuat khusus untuk **usaha konter** dan **Toko UMKM** di Indonesia.

> **Status: Beta** — Aplikasi ini masih dalam tahap pengembangan dan masih memerlukan banyak perbaikan. Jika kamu menemukan bug atau kendala saat pemakaian, silakan laporkan lewat [GitHub Issues](https://github.com/cuoraex/PrintReceipt/issues) — laporanmu sangat membantu!

*Hanya dioptimasi untuk kawasan Indonesia.*

---

## Aplikasi Ini Buat Apa?

Cocok buat kamu yang punya konter pulsa, agen PPOB/bank, warung, atau Toko UMKM dan butuh mencetak struk transaksi langsung dari HP **tanpa internet** dan **tanpa ribet**. Cukup hubungkan HP ke printer thermal Bluetooth, isi data transaksi (atau pilih screenshot bukti transaksi dari galeri), lalu langsung cetak.

---

## Kebutuhan Perangkat

- **OS:** Android 5.0+ (API 21, disarankan Android 8.0 ke atas)
- **RAM:** Minimal 2 GB (disarankan 3 GB+)
- **Penyimpanan:** ±200 MB ruang kosong (ukuran APK ~86 MB, sudah termasuk OCR & font offline)
- **Hardware:** Bluetooth (untuk cetak ke printer thermal ESC/POS **58mm** / **80mm**)
- **Koneksi:** 100% offline, tidak membutuhkan internet
- **Izin:** Hanya **Bluetooth** (tanpa lokasi, tanpa kamera, tanpa akses galeri penuh)

---

## Fitur Utama

- **Cetak Struk Thermal Bluetooth**  
  Mendukung printer ESC/POS ukuran kertas **58mm** dan **80mm**. Bisa otomatis terhubung kembali ke printer terakhir yang dipakai.
- **4 Jenis Struk Transaksi**
  - **Bukti Transfer** (bank, VA, virtual card, QRIS & e-wallet)
  - **Struk Penjualan** (bisa tambah banyak barang sekaligus)
  - **Token Listrik PLN** (nomor token 20 digit + info kWh)
  - **Tagihan** (PLN Pascabayar, PDAM, BPJS, internet, dan lainnya — lengkap dengan IDPEL & BL/TH)
- **Baca Screenshot Otomatis (OCR Offline)**  
  Pilih screenshot bukti transaksi dari galeri, aplikasi akan otomatis membaca teks dan mengisi form struk secara offline (mendukung ShopeePay, DANA, GoPay, myBCA, Blu, BRImo, BNI Mobile, BJB Mobile, Flip, dll.).
- **Biaya Admin Tetap & Dinamis**  
  Bisa disembunyikan, pakai tarif tetap per jenis transaksi, atau tarif dinamis otomatis sesuai rentang nominal.
- **ID Transaksi Unik & SN**  
  Setiap struk dilengkapi nomor **SN / Referensi** dari bukti transaksi serta **ID unik** buatan aplikasi agar mudah dicari kembali.
- **Daftar Produk**  
  Simpan nama barang dan harga supaya bikin struk penjualan jadi lebih cepat.
- **Riwayat Transaksi**  
  Semua struk tersimpan rapi di HP, lengkap dengan fitur pencarian (nama, bank, SN, ID) dan filter per jenis transaksi.
- **Laporan Pendapatan**  
  Pantau total transaksi dan biaya admin secara **harian, mingguan, maupun bulanan**.
- **Atur Tampilan & Struk Sesuka Hati**
  - Mode **Terang**, **Gelap**, atau ikut **Sistem**
  - **6 pilihan warna aksen** (default **Sage Mint**)
  - Pasang **logo toko**, atur nama, alamat, nomor HP, ukuran nama toko, dan catatan di bawah struk
- **100% Offline & Hemat Kuota**  
  Semua data tersimpan lokal di perangkat (SQLite). Tidak perlu login, tidak perlu akun, dan tidak butuh koneksi internet.

---

## Cara Unduh & Pakai

1. Buka halaman [Rilis Terbaru](https://github.com/cuoraex/PrintReceipt/releases).
2. Unduh file APK versi terbaru dan pasang di HP Android kamu.
3. Pairing printer thermal Bluetooth lewat setelan HP terlebih dahulu.
4. Buka **PrintReceipt**, masuk ke menu **Printer**, hubungkan printer, dan langsung mulai cetak struk.

---

## Teknologi yang Dipakai

- **Flutter** & **Dart** (tampilan Material 3)
- **SQLite** (`sqflite`) untuk penyimpanan offline di HP
- **Bluetooth ESC/POS** (`print_bluetooth_thermal`) untuk cetak struk
- **Google ML Kit** untuk baca teks screenshot secara offline (OCR)
- **Image Picker & Image** untuk ambil dan olah gambar/logo toko
