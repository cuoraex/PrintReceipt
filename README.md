# PrintReceipt

[![Versi Aplikasi](https://img.shields.io/github/v/release/cuoraex/PrintReceipt?style=for-the-badge&logo=github&label=APP&color=2ea043)](https://github.com/cuoraex/PrintReceipt/releases/latest)
[![Jumlah Unduhan](https://img.shields.io/github/downloads/cuoraex/PrintReceipt/total?style=for-the-badge&label=DOWNLOADS&color=9c9c1c)](https://github.com/cuoraex/PrintReceipt/releases)

**PrintReceipt** adalah aplikasi cetak struk thermal Bluetooth **100% offline** yang dibuat khusus untuk **usaha konter** dan **Toko UMKM** di Indonesia.

---

## Aplikasi Ini Buat Apa?

Cocok buat kamu yang punya konter pulsa, agen PPOB/bank, warung, atau Toko UMKM dan butuh mencetak struk transaksi langsung dari HP **tanpa internet** dan **tanpa ribet**. Cukup hubungkan HP ke printer thermal Bluetooth, isi data transaksi (atau scan screenshot bukti transfer), lalu langsung cetak.

---

## Fitur Utama

- **Cetak Struk Thermal Bluetooth**  
  Mendukung printer ESC/POS ukuran kertas **58mm** dan **80mm**. Bisa otomatis terhubung kembali ke printer terakhir yang dipakai.
- **4 Jenis Struk Transaksi**
  - **Bukti Transfer** (bank / e-wallet)
  - **Struk Penjualan** (bisa tambah banyak barang sekaligus)
  - **Token Listrik PLN** (nomor token 20 digit + info kWh)
  - **Tagihan** (PDAM, BPJS, internet, dan lainnya)
- **Scan Bukti Transfer Otomatis (OCR)**  
  Ambil foto atau pilih screenshot bukti transfer, aplikasi akan otomatis membaca teks dan mengisi form transaksi secara offline.
- **Daftar Produk**  
  Simpan nama barang dan harga supaya bikin struk penjualan jadi lebih cepat.
- **Riwayat Transaksi**  
  Semua struk tersimpan rapi di HP, lengkap dengan fitur pencarian dan filter per jenis transaksi.
- **Laporan Pendapatan**  
  Pantau total transaksi dan biaya admin secara **harian, mingguan, maupun bulanan**.
- **Atur Tampilan & Struk Sesuka Hati**
  - Mode **Terang**, **Gelap**, atau ikut **Sistem**
  - **6 pilihan warna aksen**
  - Pasang **logo toko**, atur nama, alamat, nomor HP, ukuran nama toko, biaya admin bawaan, dan catatan di bawah struk
- **100% Offline & Hemat Kuota**  
  Semua data tersimpan lokal di perangkat (SQLite). Tidak perlu login, tidak perlu akun, dan tidak butuh koneksi internet.

---

## Cara Unduh & Pakai

1. Buka halaman [Rilis Terbaru](https://github.com/cuoraex/PrintReceipt/releases).
2. Unduh file APK versi terbaru dan pasang di HP Android kamu.
3. Pairing printer thermal Bluetooth lewat setelan HP terlebih dahulu.
4. Buka **PrintReceipt**, masuk ke menu **Printer**, hubungkan printer, dan langsung mulai cetak struk.

> *Catatan: Badge versi dan jumlah unduhan di bagian atas akan otomatis terisi setelah rilis pertama (misalnya `v1.0.0`) dipublikasikan di GitHub.*

---

## Teknologi yang Dipakai

- **Flutter** & **Dart** (tampilan Material 3)
- **SQLite** (`sqflite`) untuk penyimpanan offline di HP
- **Bluetooth ESC/POS** (`print_bluetooth_thermal`) untuk cetak struk
- **Google ML Kit** untuk baca teks foto/screenshot secara offline (OCR)
- **Image Picker & Image** untuk ambil dan olah gambar/logo toko

---

## Untuk Pengembang

Jika ingin menjalankan kode sumbernya sendiri:

```bash
git clone https://github.com/cuoraex/PrintReceipt.git
cd PrintReceipt
flutter pub get
flutter run
```

Untuk membuat file APK siap pasang:

```bash
flutter build apk --release
```
