# PrintReceipt

[![Versi Aplikasi](https://img.shields.io/github/v/release/cuoraex/PrintReceipt?display_name=tag&style=flat-square&logo=github&label=APP&color=2ea043)](https://github.com/cuoraex/PrintReceipt/releases/latest)
[![Jumlah Unduhan](https://img.shields.io/github/downloads/cuoraex/PrintReceipt/total?style=flat-square&label=DOWNLOADS&color=9c9c1c)](https://github.com/cuoraex/PrintReceipt/releases)

**PrintReceipt** adalah aplikasi cetak struk thermal Bluetooth **100% offline** untuk **Toko, agen transfer/PPOB, warung, dan UMKM** di Indonesia. Tanpa internet, tanpa akun, dan semua data tersimpan aman di perangkat.

- Donasi via Tako: <https://tako.id/Cuoraex>

> **Versi v1.1** — Menemukan struk bank/e-wallet yang kurang rapi terbaca? Kirim file dari menu **Setelan → Simpan Log OCR (.txt)** melalui [GitHub Issues](https://github.com/cuoraex/PrintReceipt/issues).

---

## Tampilan Aplikasi

<table>
  <tr>
    <td align="center"><img src="screenshots/beranda.jpg" width="180" alt="Beranda"/><br/><sub>Beranda</sub></td>
    <td align="center"><img src="screenshots/struk-penjualan.jpg" width="180" alt="Struk Penjualan"/><br/><sub>Struk Penjualan</sub></td>
    <td align="center"><img src="screenshots/laporan.jpg" width="180" alt="Laporan Struk"/><br/><sub>Laporan & Excel</sub></td>
    <td align="center"><img src="screenshots/produk.jpg" width="180" alt="Produk & Stok"/><br/><sub>Produk & Stok</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="screenshots/printer.jpg" width="180" alt="Printer Bluetooth"/><br/><sub>Printer Bluetooth</sub></td>
    <td align="center"><img src="screenshots/setelan-profil.jpg" width="180" alt="Profil Toko"/><br/><sub>Profil & Logo Toko</sub></td>
    <td align="center"><img src="screenshots/setelan-tema.jpg" width="180" alt="Tema Warna"/><br/><sub>Tema Warna Aksen</sub></td>
    <td align="center"><img src="screenshots/setelan-backup.jpg" width="180" alt="Cadangkan & Pulihkan"/><br/><sub>Backup Offline</sub></td>
  </tr>
</table>

---

## Fitur Utama

- **Cetak Bluetooth 58mm & 80mm** — Deteksi putus & auto-reconnect ke printer terakhir, lengkap dengan indikator dot hijau/merah.
- **4 Jenis Struk** — Bukti Transfer, Struk Penjualan, Token Listrik PLN (`IDPEL`, `TRF/DAYA`, `NOMINAL TOKEN`, kode 20 digit), dan Tagihan.
- **Scan Screenshot Otomatis (OCR)** — Pilih dari galeri atau langsung **Share** screenshot. Tanggal transaksi asli, `No Ref` / `SN`, dan peringatan duplikat terdeteksi otomatis.
- **Bagikan Gambar Struk (PNG)** — Kirim struk rapi ke WhatsApp/aplikasi lain (transaksi hanya disimpan jika share berhasil terkirim).
- **Biaya Admin Fleksibel** — Admin tetap untuk Token & Tagihan, admin dinamis per rentang nominal untuk Transfer, plus toggle aktif/nonaktifkan cepat.
- **Produk & Stok** — Simpan daftar barang beserta stok; stok otomatis berkurang saat Struk Penjualan baru disimpan.
- **Laporan & Ekspor Excel (`.xlsx`)** — Rekap harian, mingguan, dan bulanan lengkap dengan ekspor Excel multi-sheet (`Semua`, `Transfer`, `Penjualan`, `Token`, `Tagihan`).
- **Kelola Data Praktis** — Geser kiri untuk hapus atau tekan tahan untuk pilih banyak (+ Select All) di Riwayat, Produk, dan Admin Dinamis.
- **Backup & Auto Backup Offline** — Cadangkan riwayat, produk, setelan, dan **logo toko terkompresi** ke 1 file JSON.
- **Tampilan Kustom** — 6 pilihan tema warna aksen, mode Terang/Gelap/Sistem, logo & ukuran nama toko.

---

## Dukungan Screenshot Bank & E-Wallet

- **Bank (Sudah Dites):** myBCA, BCA mobile, Blu by BCA, Livin' by Mandiri, BRImo, BNI Mobile, BJB Mobile, SeaBank
- **E-Wallet & Agen (Sudah Dites):** ShopeePay, GoPay / GoBills, DANA, OVO, Flip, Mitra Bukalapak
- **Lainnya:** *Not tested* (tetap dicoba dibaca lewat pembaca umum)

---

## Syarat Singkat

- Android 5.0+ (disarankan Android 8.0+), RAM min. 2 GB
- Printer thermal Bluetooth **58mm** atau **80mm**
- Hanya meminta izin **Bluetooth** (tanpa internet, lokasi, atau kamera)

---

## Cara Install

1. Download APK terbaru di halaman [Releases](https://github.com/cuoraex/PrintReceipt/releases).
2. Saat install, Google Play Protect akan menampilkan **Scan Play Protect** (*"Pindai aplikasi?"*) — ini **normal** untuk APK yang diunduh di luar Play Store. Aktifkan izin **Install dari sumber tidak dikenal**, pilih **Pindai aplikasi** (tunggu beberapa detik), lalu lanjutkan **Install / Tetap install**.
3. *Pair* printer thermal lewat pengaturan Bluetooth HP.
4. Buka **PrintReceipt → Printer**, hubungkan printer, lalu siap mencetak!
