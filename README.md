# PrintReceipt

[![App Version](https://img.shields.io/github/v/release/cuoraex/PrintReceipt?style=for-the-badge&logo=github&label=APP&color=2ea043)](https://github.com/cuoraex/PrintReceipt/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/cuoraex/PrintReceipt/total?style=for-the-badge&label=DOWNLOADS&color=9c9c1c)](https://github.com/cuoraex/PrintReceipt/releases)

Aplikasi cetak struk thermal Bluetooth **100% offline** untuk usaha konter & **Toko UMKM** (Bukti Transfer, Struk Penjualan, Token Listrik, dan Tagihan) berbasis **Flutter & Material 3**.

---

## Fitur Utama

- **Cetak Struk Thermal Bluetooth** — Mendukung printer ESC/POS ukuran kertas **58mm** dan **80mm** dengan auto-reconnect ke printer terakhir.
- **4 Jenis Transaksi**
  - Bukti Transfer
  - Struk Penjualan (dengan daftar produk & keranjang)
  - Token Listrik (PLN 20 digit + info kWh)
  - Tagihan (PDAM, BPJS, dll.)
- **Scan OCR Struk** — Ekstrak teks otomatis dari foto/screenshot bukti transfer menggunakan Google ML Kit (on-device, offline).
- **Manajemen Produk** — Simpan dan kelola daftar produk beserta harga untuk transaksi penjualan cepat.
- **Riwayat & Laporan** — Pencarian dan filter riwayat transaksi serta laporan pendapatan harian, mingguan, dan bulanan.
- **Penyimpanan Lokal** — Seluruh data struk, produk, setelan, dan printer tersimpan offline menggunakan SQLite (`sqflite`).
- **Kustomisasi Tampilan & Struk** — Mendukung mode Terang/Gelap/Sistem, 6 palet warna aksen, logo toko, ukuran nama toko, biaya admin default, dan catatan footer.
- **Orientasi Portrait Terkunci** — Dirancang khusus untuk penggunaan satu tangan di perangkat mobile.

---

## Tech Stack

- **Flutter** & **Dart** (`^3.14.4`)
- `sqflite` — Database SQLite lokal offline
- `print_bluetooth_thermal` — Koneksi & cetak Bluetooth ESC/POS
- `google_mlkit_text_recognition` — OCR offline untuk scan bukti transaksi
- `image_picker` & `image` — Pengambilan & pengolahan gambar/logo
- `permission_handler` — Manajemen izin Bluetooth & perangkat
- `google_fonts` — Tipografi Google Sans

---

## Menjalankan Project

```bash
git clone https://github.com/cuoraex/PrintReceipt.git
cd PrintReceipt
flutter pub get
flutter run
```

Untuk build APK release:

```bash
flutter build apk --release
```

---

## Unduh Aplikasi

File APK terbaru tersedia di halaman [Releases](https://github.com/cuoraex/PrintReceipt/releases).

> Badge versi dan jumlah unduhan akan otomatis terisi setelah GitHub Release pertama (misalnya `v1.0.0`) dipublikasikan.
