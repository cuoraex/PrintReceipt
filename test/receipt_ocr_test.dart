import 'package:flutter_test/flutter_test.dart';
import 'package:print_receipt/models/receipt_record.dart';
import 'package:print_receipt/services/receipt_ocr_service.dart';

void main() {
  const ocr = ReceiptOcrService();

  group('ReceiptOcrService.parseText - Real Receipt Samples', () {
    test('ShopeePay -> SeaBank', () {
      const raw = '''
S Pay
Rp 250.000
Berhasil
Waktu Selesai: 29 Des 2026, 09:27
Dikirim Dari rochinkuSAHRUL
ASEP RONAL PRAYOGA
Kirim
SeaBank: 901182038798
Sumber Dana S Saldo ShopeePay
Jumlah Pembayaran Rp250.000
Jumlah Kirim Rp250.000
Rincian Referensi
UWSYP3W3A55AXR3QW
Order SN
6D5MJXKHZDNI
''';
      final result = ocr.parseText(raw, ReceiptType.transfer);
      expect(result.provider, 'SeaBank');
      expect(result.customerName, 'ASEP RONAL PRAYOGA');
      expect(result.accountNumber, '901182038798');
      expect(result.amount, 250000);
      expect(result.referenceNumber, isNotEmpty);
    });

    test('ShopeePay -> DANA (DNID) with multi-line Transaksi SN', () {
      const raw = '''
<Rincian Transfer
-Rp100.000
Berhasil
Rincian Transfer
Dikirim Dari rochn SAHRUL
Kirim Ke O DNID ABDXX HRIX
DANA 6281210808255
Waktu Selesai 22 Des 2026 17:06
Sumber Dana Saldo ShopeePay
Transaksi SN UWSRFEEHG65IN4CM1M
3JEDCNEFH4E
No. Referensi 6001205500281923284
''';
      final result = ocr.parseText(raw, ReceiptType.transfer);
      expect(result.provider, 'DANA');
      expect(result.customerName, 'DNID ABDXX HRIX');
      expect(result.accountNumber, '6281210808255');
      expect(result.amount, 100000);
      expect(result.referenceNumber, '6001205500281923284');
    });

    test('GoPay -> BCA with O->0 OCR confusion in account number', () {
      const raw = '''
Rp2.500.000
Ditransfer ke Sahrul Mubarok
BCA 157O292052
Status Selesai
Metode pembayaran Tabungan by Jago&
ID transaksi 0820261229010753VaFx.
Jumlah Rp2.500.000
Total Rp2.500.000
''';
      final result = ocr.parseText(raw, ReceiptType.transfer);
      expect(result.provider, 'BCA');
      expect(result.customerName, 'Sahrul Mubarok');
      expect(result.accountNumber, '1570292052');
      expect(result.amount, 2500000);
    });

    test('Blu by BCA -> BCA (name must NOT include account number)', () {
      const raw = '''
Transaksi Berhasil
22 Des 2026 | O8:58:45 WIB
Nominal
Rp 810.352,00
"Gantin uang thr pak nirwan"
SAHRUL MUBAROK
BCA
BCA -1570 347O 35
Tipe Transaksi BI-FAST
Kategori Uang Keluar
No. Ref blu 1797 9047 2565 1324 E
''';
      final result = ocr.parseText(raw, ReceiptType.transfer);
      expect(result.provider, 'BCA');
      expect(result.customerName, 'SAHRUL MUBAROK');
      expect(result.accountNumber, '1570347035');
      expect(result.amount, 810352);
      expect(result.referenceNumber, '1797904725651324');
    });

    test('Blu Virtual Card', () {
      const raw = '''
Transaksi Berhasil
15 Okt 2026 | 03:52:54 WIB
Total Bayar
Rp 183.090,00
GITHUB, INC.
bluVirtual Card - ........ .... 8379
Tipe Transaksi Debit Online
No. Ref blu 1014 5271 1902
''';
      final result = ocr.parseText(raw, ReceiptType.transfer);
      expect(result.provider, 'Blu Virtual Card');
      expect(result.customerName, 'GITHUB, INC.');
      expect(result.accountNumber, '••••8379');
      expect(result.amount, 183090);
      expect(result.referenceNumber, '101452711902');
    });

    test('myBCA Virtual Account', () {
      const raw = '''
BCA
GRUP BCA
Transfer Berhasil
29 Des 2026 08:08:28
IDR 3,150,000.00
No. BCA Virtual Account 122085155161090
Nama SAHXXX MUBXXXX
Nama Produk SHOPEEPAY
Dari Rekening 157 - 0** - **52
Total Bayar IDR 3,150,000.00
No. Referensi 952712026122908082
8918TVA7103273900
''';
      final result = ocr.parseText(raw, ReceiptType.transfer);
      expect(result.provider, 'BCA Virtual Account');
      expect(result.customerName, 'SAHXXX MUBXXXX');
      expect(result.accountNumber, '122085155161090');
      expect(result.amount, 3150000);
    });

    test('Flip -> BCA', () {
      const raw = '''
flip
ID #FT525517876
Transaksi berhasil diproses
01 August 2024 10:39:15 WIB
Rp300.000
Penerima Sahrul Mubarok
Bank Penerima BCA
Nomor Rekening 1570347035
Pengirim Diki Agam Mutaqin
''';
      final result = ocr.parseText(raw, ReceiptType.transfer);
      expect(result.provider, 'BCA');
      expect(result.customerName, 'Sahrul Mubarok');
      expect(result.accountNumber, '1570347035');
      expect(result.amount, 300000);
      expect(result.referenceNumber, 'FT525517876');
    });

    test('BJB Mobile -> Bank Central Asia', () {
      const raw = '''
Transfer BI Fast
SUKSES
NO. REF 0513996862626848
Atas Nama Rekening Asal NIRWAN NURJAMAN
Ke Nomer Rekening 1570347035
Nama Penerima SAHRUL MUBAROK
Bank Tujuan BANK CENTRAL ASIA
Jumlah Transfer IDR 3.100.000,00
Biaya Transfer IDR 2.500,00
Total Nominal IDR 3.102.500,00
''';
      final result = ocr.parseText(raw, ReceiptType.transfer);
      expect(result.provider, 'BCA');
      expect(result.customerName, 'SAHRUL MUBAROK');
      expect(result.accountNumber, '1570347035');
      expect(result.amount, 3100000);
    });

    test('ShopeePay -> BJB with garbled logo prefix (wấn)', () {
      const raw = '''
< Rincian Transfer Bank
-Rp100.000
Berhasil
Rincian Transfer Bank
Dikirim Dari SAHRUL * * * * * * *
Kirim Ke wấn NIRWAN NURJAMAN
Bank Jabar & Banten (BJB) >
0126092504100
Waktu Selesai 29 Des 2026 15:01
Total Pembayaran Rp100.000
Jumlah Kirim Uang Rp100.000
Biaya Admin Rp2.500 Gratis
Sumber Dana Saldo ShopeePay
Order SN UWSVBGVWHMPNHL2WR
HM3PGQC5HCSU
No. Referensi 10465157681
''';
      final result = ocr.parseText(raw, ReceiptType.transfer);
      expect(result.provider, 'BJB');
      expect(result.customerName, 'NIRWAN NURJAMAN');
      expect(result.accountNumber, '0126092504100');
      expect(result.amount, 100000);
      expect(result.referenceNumber, '10465157681');
    });

    test('ShopeePay -> BCA with garbled logo prefix (ncA)', () {
      const raw = '''
< Rincian Transfer Bank
-Rp500.000
Berhasil
Rincian Transfer Bank
Dikirim Dari schil SAHRUL * ** k * * *
Kirim Ke ncA JULIANA GANDA SAPUTRA
BCA 2630931315
Waktu Selesai 26 Des 2026 12:32
Total Pembayaran Rp500.000
Jumlah Kirim Uang Rp500.000
Biaya Admin Rp2.500 Gratis
Sumber Dana S Saldo ShopeePay
Order SN UWSYZOJKTUUTZWUOYJ
2MZGDFS15ZY
No. Referensi 10443683020
''';
      final result = ocr.parseText(raw, ReceiptType.transfer);
      expect(result.provider, 'BCA');
      expect(result.customerName, 'JULIANA GANDA SAPUTRA');
      expect(result.accountNumber, '2630931315');
      expect(result.amount, 500000);
      expect(result.referenceNumber, '10443683020');
    });

    test('ShopeePay -> BRI with garbled logo prefix (BBBRI)', () {
      const raw = '''
< Rincian Transfer Bank
-Rp648.000
Berhasil
Rincian Transfer Bank
Dikirim Dari roehie SAHRUL * ** * * * *
Kirim Ke BBBRI YUDA
BRI 444601012804507
Waktu Selesai 25 Des 2026 20:03
Total Pembayaran Rp648.000
Jumlah Kirim Uang Rp648.000
Biaya Admin Rp2.500 Gratis
Sumber Dana Saldo ShopeePay
Order SN UWS1JPFVXYDSVOPMHZ
EU3CZVWO5Z1Y
No. Referensi 10440086296
''';
      final result = ocr.parseText(raw, ReceiptType.transfer);
      expect(result.provider, 'BRI');
      expect(result.customerName, 'YUDA');
      expect(result.accountNumber, '444601012804507');
      expect(result.amount, 648000);
      expect(result.referenceNumber, '10440086296');
    });

    test('ShopeePay -> GoPay with wrapped name & Transaksi SN', () {
      const raw = '''
< Rincian Transfer
-Rp175.000
Berhasil
16 Des 2026, 21:10
Diterima oleh Penerima
16 Des 2026, 21:10
Rincian Transfer
Dikirim Dari rochinku SAHRUL
Kirim Ke GOPAY TOPU-RXXX
NXXXXXXX
GoPay 6282115598939
Waktu Selesai 16 Des 2026 21:10
Sumber Dana Saldo ShopeePay
Deskripsi Transfer Dana
Transaksi SN UWS5YLIPWNSSGI3K52SF
Y6FAV6DAY
No. Referensi 6000205501542577915
''';
      final result = ocr.parseText(raw, ReceiptType.transfer);
      expect(result.provider, 'GoPay');
      expect(result.customerName, 'GOPAY TOPU-RXXX NXXXXXXX');
      expect(result.accountNumber, '6282115598939');
      expect(result.amount, 175000);
      expect(result.referenceNumber, '6000205501542577915');
    });

    test('myBCA QRIS payment', () {
      const raw = '''
BCA
Pembayaran QRIS Berhasil
13 Des 2026 08:00:16
IDR 274,725.00
Pembayaran ke MyTelkomsel -
Postpaid In
Pengakuisisi GOPAY
RRN 120973655
Jenis Transaksi Pembayaran QRIS
Lokasi Merchant JAKARTA SELAT,
12710, ID
Merchant PAN 936009143893658223
9
Terminal ID A01
Sumber Dana TAHAPAN
157- 0****35
Customer PAN 936000141017264991
4
Total Bayar IDR 274,725. 00
No. Referensi 952712026121308001
4043QRS1685840366
''';
      final result = ocr.parseText(raw, ReceiptType.transfer);
      expect(result.provider, 'QRIS');
      expect(result.customerName, 'MyTelkomsel - Postpaid In');
      expect(result.amount, 274725);
      expect(result.referenceNumber, '9527120261213080014043QRS1685840366');
    });

    test('myBCA Transfer ke Rekening BCA with O01 OCR confusion', () {
      const raw = '''
)BCA
GRUP BCA
Transfer Berhasil
29 Des 2026 10:21:13
IDR 120,000.00
Nama Penerima CIN BUN ANDI LAMIATI
Rekening Tujuan 692 - O01 - 5369
Jenis Transaksi Transfer ke Rekening
BCA
Dari Rekening 157- 0** **35
Nominal Tujuan IDR 120,000.00
Berita benang 6pcs
No. Referensi 9527120261229102113
812TRF1951587998
''';
      final result = ocr.parseText(raw, ReceiptType.transfer);
      expect(result.provider, 'BCA');
      expect(result.customerName, 'CIN BUN ANDI LAMIATI');
      expect(result.accountNumber, '692-001-5369');
      expect(result.amount, 120000);
      expect(result.referenceNumber, '9527120261229102113812TRF1951587998');
    });

    test('GoBills PLN Token', () {
      const raw = '''
F4 GoBills - PLN Token -8...
PLN Token
3258-6157-8214-3215-8054
Klik untuk salin nomor
Rincian transaksi
Status Selesai
Metode pembayaran Tabungan by Jago O
Waktu 17:16
Tanggal 24 Mar 2026
ID transaksi 0220260324101653aFD9..
ID Transaksi Gojek 1444347558-230880-G...
Nomor referensi clh2h82969c26490131d99..
Jumlah Rp20.000
Diskon -Rp250
Biaya admin Rp1.900
Total Rp21.650
''';
      final result = ocr.parseText(raw, ReceiptType.tokenListrik);
      expect(result.provider, 'PLN Prabayar');
      expect(result.tokenCode, '32586157821432158054');
      expect(result.amount, 21650);
    });

    test('BNI Mobile -> DANA', () {
      const raw = '''
A BNI
Transaksi Berhasil
Jenis Layanan DANA
Nomor Referensi 20250301144043684669
Nomor Journal 998576
Tanggal Transaksi 01-03-2025
Waktu Transaksi 14:40:58 WIB
Nomor 085158596009
Handphone
Nama Da**-DN** SA***X MU****X
Rekening Debet *******897
Batas Maksimum
Nominal 66.654
Biaya Admin
Total 66.654
''';
      final result = ocr.parseText(raw, ReceiptType.transfer);
      expect(result.provider, 'DANA');
      expect(result.customerName, 'Da**-DN** SA***X MU****X');
      expect(result.accountNumber, '085158596009');
      expect(result.amount, 66654);
      expect(result.referenceNumber, '20250301144043684669');
    });

    test('Token Listrik PLN', () {
      const raw = '''
Token Listrik PLN Prabayar
ID Pelanggan 14235678901
Nama Pelanggan BUDI SANTOSO
Tarif/Daya R1/1300VA
Jml kWh 66.5
Nominal Rp100.000
Token 1234-5678-9012-3456-7890
''';
      final result = ocr.parseText(raw, ReceiptType.tokenListrik);
      expect(result.tokenCode, '12345678901234567890');
      expect(result.accountNumber, '14235678901');
      expect(result.amount, 100000);
    });

    test('Tagihan BPJS reads Periode (month name & duration)', () {
      const rawMonth = '''
Pembayaran BPJS Kesehatan
No. VA 8888801234567890
Nama Pelanggan BUDI SANTOSO
Periode Desember 2026
Total Bayar Rp105.000
''';
      final resMonth = ocr.parseText(rawMonth, ReceiptType.tagihan);
      expect(resMonth.provider, 'BPJS');
      expect(resMonth.kwhInfo, 'DESEMBER 2026');
      expect(resMonth.amount, 105000);

      const rawBulan = '''
BPJS Kesehatan
IDPEL 0001234567890
Nama Pelanggan SITI AMINAH
Periode: 1 Bulan
Total Rp35.000
''';
      final resBulan = ocr.parseText(rawBulan, ReceiptType.tagihan);
      expect(resBulan.provider, 'BPJS');
      expect(resBulan.kwhInfo, '1 BULAN');
      expect(resBulan.amount, 35000);
    });

    test('Mitra Bukalapak Telkom tagihan', () {
      const raw = '''
mitra
bukalapak
Bukti Transaksi
Sahrul Cell
Telkom
TGL TRANSAKSI 3 SEP 2026
11:20 WIB
NOMOR TELEPON 0131175139102
NAMA LENGKAP SAHRUL MUBAROK
PERIODE Sep 2026
TOTAL Rp263.850
''';
      final result = ocr.parseText(raw, ReceiptType.tagihan);
      expect(result.provider, 'Telkom');
      expect(result.customerName, 'SAHRUL MUBAROK');
      expect(result.accountNumber, '0131175139102');
      expect(result.kwhInfo, 'SEP 2026');
      expect(result.amount, 263850);
    });

    test('ShopeePay Token PLN 50.000', () {
      const raw = '''
Rincian Pesanan
Token PLN 50.000
Nomor Token
5302 3052 4777 2397 7231 SALIN
IDPEL 535312271708
Nomor Meter 14400594223
Nama RISA MURSITA
Tarif/Daya R1 / 450 VA
Nominal Token PLN 50.000
Informasi Pembayaran
Metode Pembayaran Saldo ShopeePay
Total Pesanan Rp50.000
Biaya Admin Rp1.000
Voucher Sudah Terpakai - Rp1.500
Total Pembayaran Rp49.500
No. Pesanan 2797751218256520514 SALIN
''';
      final result = ocr.parseText(raw, ReceiptType.tokenListrik);
      expect(result.sourceApp, OcrSourceApp.shopeePay);
      expect(result.provider, 'PLN Prabayar');
      expect(result.tokenCode, '53023052477723977231');
      expect(result.customerName, 'RISA MURSITA');
      expect(result.accountNumber, '14400594223');
      expect(result.idpel, '535312271708');
      expect(result.kwhInfo, 'R1 / 450 VA');
      expect(result.referenceNumber, '2797751218256520514');
    });

    test('GoPay -> GoPay (masked ****6623)', () {
      const raw = '''
Rp47.000
Ditransfer ke Yoga Waluya
GoPay ****6623
Rincian transaksi
Status Selesai
Metode pembayaran Tabungan by Jago
ID transaksi 0920261228100413fULW...
Jumlah Rp47.000
Total Rp47.000
''';
      final result = ocr.parseText(raw, ReceiptType.transfer);
      expect(result.sourceApp, OcrSourceApp.goPay);
      expect(result.provider, 'GoPay');
      expect(result.customerName, 'Yoga Waluya');
      expect(result.accountNumber, '****6623');
      expect(result.amount, 47000);
    });

    test('GoPay -> Tabungan by Jago', () {
      const raw = '''
Rp135.000
Ditransfer ke Dinar Hendy Saputra
Tabungan by Jago 106409634514
Rincian transaksi
Status Selesai
Metode pembayaran Tabungan by Jago
ID transaksi 1520261223084329TOK8...
Jumlah Rp135.000
Total Rp135.000
''';
      final result = ocr.parseText(raw, ReceiptType.transfer);
      expect(result.sourceApp, OcrSourceApp.goPay);
      expect(result.provider, 'Jago');
      expect(result.customerName, 'Dinar Hendy Saputra');
      expect(result.accountNumber, '106409634514');
      expect(result.amount, 135000);
    });

    test('GoPay QRIS merchant payment', () {
      const raw = '''
Rp50.000
Sahrul Cell
Rincian transaksi
Status Selesai
Metode pembayaran Tabungan by Jago
ID transaksi 0920261223065032wVK...
Acquirer Name gopay
Merchant Name Sahrul Cell
Merchant Location BANDUNG
Merchant PAN 9360091436143779317
Terminal ID A01
Jumlah Rp50.000
Total Rp50.000
''';
      final result = ocr.parseText(raw, ReceiptType.transfer);
      expect(result.sourceApp, OcrSourceApp.goPay);
      expect(result.provider, 'QRIS');
      expect(result.customerName, 'Sahrul Cell');
      expect(result.amount, 50000);
    });

    test('DANA -> BCA with External Serial Number', () {
      const raw = '''
18 Dec 2026 • 16:22 DANA ID 0851 • • • 6009
Transaction success!
Send Money Rp2.785.000 to SAHRUL MUBAROK - BCA • • • • 2052
Total Payment Rp2.785.000
Payment Method DANA Balance (SmartPay)
Receiver Detail
Name SAHRUL MUBAROK
Bank Account BCA • • • • 2052
Transaction Detail
Transaction ID 2026121810121410010100166798133531892
External Serial Number 2026121825981179
''';
      final result = ocr.parseText(raw, ReceiptType.transfer);
      expect(result.sourceApp, OcrSourceApp.dana);
      expect(result.provider, 'BCA');
      expect(result.customerName, 'SAHRUL MUBAROK');
      expect(result.accountNumber, '••••2052');
      expect(result.amount, 2785000);
      expect(result.referenceNumber, '2026121825981179');
    });

    test('DANA -> DANA', () {
      const raw = '''
02 Dec 2026 • 16:31 DANA ID 0851 • • • 6009
Transaction success!
Total Payment Rp5.000
Payment Method DANA Balance (SmartPay)
Receiver Detail
Name Andra
DANA Account 083176164535
Transaction ID 2026120210121420010100166798124484556
''';
      final result = ocr.parseText(raw, ReceiptType.transfer);
      expect(result.sourceApp, OcrSourceApp.dana);
      expect(result.provider, 'DANA');
      expect(result.customerName, 'Andra');
      expect(result.accountNumber, '083176164535');
      expect(result.amount, 5000);
    });

    test('GoBills PLN Pascabayar', () {
      const raw = '''
Rp43.508
GoBills - PLN Pascabayar - 535310593787
#1284055240-353232-GOBILLS
Rincian transaksi
Status Selesai
Metode pembayaran Tabungan by Jago
ID transaksi 0420260101042803rz2q...
Nomor referensi 3TOK25VS1936142EC2A4...
Jumlah Rp42.008
Biaya admin Rp1.500
Total Rp43.508
''';
      final result = ocr.parseText(raw, ReceiptType.tagihan);
      expect(result.sourceApp, OcrSourceApp.goPay);
      expect(result.provider, 'PLN Pascabayar');
      expect(result.accountNumber, '535310593787');
      expect(result.amount, 43508);
    });

    test('Mitra Bukalapak BPJS Kesehatan (NOMOR VA KK)', () {
      const raw = '''
mitra
bukalapak
Bukti Transaksi
Sahrul Cell
BPJS Kesehatan
TGL TRANSAKSI 1 SEP 2026
08:48 WIB
NAMA IMAT
NOMOR VA KK 8888803625636836
JML KELUARGA 2
PERIODE September 2026
TOTAL Rp72.500
''';
      final result = ocr.parseText(raw, ReceiptType.tagihan);
      expect(result.sourceApp, OcrSourceApp.mitraBukalapak);
      expect(result.provider, 'BPJS');
      expect(result.customerName, 'IMAT');
      expect(result.accountNumber, '8888803625636836');
      expect(result.kwhInfo, 'SEPTEMBER 2026');
      expect(result.amount, 72500);
    });

    test('Mitra Bukalapak Token Listrik Prabayar', () {
      const raw = '''
Bukti transaksi
Token Listrik Prabayar 20000
TOKEN LISTRIK
1285-3253-9491-0726-4926
NAMA AYI
NOMOR METER 56224719379
IDPEL 535311801300
TARIF/DAYA R1/450 VA
NO. REFERENSI 2BK125BA2F90BB897D454A
8E29CB98B2
JML KWH 45,5 KWh
TOTAL Rp24.000
BUKALAPAK - A2
''';
      final result = ocr.parseText(raw, ReceiptType.tokenListrik);
      expect(result.provider, 'PLN Prabayar');
      expect(result.tokenCode, '12853253949107264926');
      expect(result.customerName, 'AYI');
      expect(result.accountNumber, '56224719379');
      expect(result.idpel, '535311801300');
      expect(result.kwhInfo, contains('R1/450 VA'));
      expect(result.kwhInfo, contains('45,5 KWh'));
      expect(result.amount, 24000);
      expect(result.referenceNumber, '2BK125BA2F90BB897D454A8E29CB98B2');
    });

    test('Mitra Bukalapak Tagihan Listrik PLN', () {
      const raw = '''
mitra
bukalapak
Bukti Transaksi
Sahrul Cell
Tagihan Listrik PLN
TGL TRANSAKSI 25 NOV 2026
PERIODE November 2026
STAND METER 00014018-00014069
NAMA EPON KOMARA
IDPEL 535311408752
TARIF/DAYA R1/450 VA
TOTAL Rp23.935
''';
      final result = ocr.parseText(raw, ReceiptType.tagihan);
      expect(result.sourceApp, OcrSourceApp.mitraBukalapak);
      expect(result.provider, 'PLN');
      expect(result.customerName, 'EPON KOMARA');
      expect(result.accountNumber, '535311408752');
      expect(result.kwhInfo, 'NOVEMBER 2026');
      expect(result.amount, 23935);
    });

    test('ShopeePay Tagihan PLN (BL/TH)', () {
      const raw = '''
Rincian Pesanan
Tagihan PLN
IDPEL 535311408752
Nama EPON KOMARA
Total Lembar Tagihan 1
BL/TH DES26
RP TAG PLN Rp19.398
Total Tagihan Rp20.398
Metode Pembayaran Saldo ShopeePay
Total Pembayaran Rp19.398
''';
      final result = ocr.parseText(raw, ReceiptType.tagihan);
      expect(result.sourceApp, OcrSourceApp.shopeePay);
      expect(result.provider, 'Tagihan PLN');
      expect(result.customerName, 'EPON KOMARA');
      expect(result.accountNumber, '535311408752');
      expect(result.kwhInfo, 'DES26');
      expect(result.amount, 19398);
    });

    test('GoBills PLN Token (expanded header)', () {
      const raw = '''
Rp21.650
GoBills - PLN Token - 86255289133
#1444347558-230880-GOBILLS
PLN Token
3258-6157-8214-3215-8054
Rincian transaksi
Status Selesai
Metode pembayaran Tabungan by Jago
Jumlah Rp20.000
Total Rp21.650
''';
      final result = ocr.parseText(raw, ReceiptType.tokenListrik);
      expect(result.sourceApp, OcrSourceApp.goPay);
      expect(result.provider, 'PLN Prabayar');
      expect(result.accountNumber, '86255289133');
      expect(result.tokenCode, '32586157821432158054');
      expect(result.amount, 21650);
    });

    test('BRImo -> BANK BRI', () {
      const raw = '''
BRImo
Transaksi Berhasil
Tanggal 2021-01-16 08:34:48 WIB
Nomor Referensi 216585189836
Sumber Dana CEPTARINA PELAWI
3274 **** **** 537
Jenis Transaksi Transfer Bank BRI
Bank Tujuan BANK BRI
Nomor Tujuan 530601034438533
Nama Tujuan CEPTARINA PELAWI
Keterangan Aku
Nominal Rp5.000.000
Biaya Admin Rp0
Total Rp5.000.000
''';
      final result = ocr.parseText(raw, ReceiptType.transfer);
      expect(result.sourceApp, OcrSourceApp.brimo);
      expect(result.provider, 'BRI');
      expect(result.customerName, 'CEPTARINA PELAWI');
      expect(result.accountNumber, '530601034438533');
      expect(result.amount, 5000000);
      expect(result.referenceNumber, '216585189836');
    });

    test('BCA mobile m-Transfer -> BLU by BCA DIGITAL', () {
      const raw = '''
m-Transfer:
Berhasil
07/02 11:15:44
NO REF 378901234432124134
Ke Rekening Tujuan
ANDHIKA PUTRA
BLU by BCA DIGITAL
12345123
NOMINAL TRANSFER Rp 50,000.00
BIAYA Rp 2,500.00
LAYANAN BI FAST
BERITA Arisan
TUJUAN TRANSAKSI Investasi
''';
      final result = ocr.parseText(raw, ReceiptType.transfer);
      expect(result.sourceApp, OcrSourceApp.bcaMobile);
      expect(result.provider, 'Blu');
      expect(result.customerName, 'ANDHIKA PUTRA');
      expect(result.accountNumber, '12345123');
      expect(result.amount, 50000);
      expect(result.referenceNumber, '378901234432124134');
    });

    test('Livin by Mandiri -> Bank Mandiri', () {
      const raw = '''
livin'
by mandiri
Transfer
Transfer Berhasil!
01 Feb 2023 • 16:37:23 WIB • No. Ref.
2302011122589390259
Penerima
HANDAL SEMESTA BERJANGKA
Bank Mandiri - 1220009928502
Detail Transaksi
Metode Transfer Sesama Bank Mandiri
Total Transaksi Rp. 2.400.000
Rekening Sumber
Bank Mandiri - •••••••••2821
Keterangan Transaksi
-
''';
      final result = ocr.parseText(raw, ReceiptType.transfer);
      expect(result.sourceApp, OcrSourceApp.livinMandiri);
      expect(result.provider, 'Mandiri');
      expect(result.customerName, 'HANDAL SEMESTA BERJANGKA');
      expect(result.accountNumber, '1220009928502');
      expect(result.amount, 2400000);
      expect(result.referenceNumber, '2302011122589390259');
    });

    test('OVO transfer receipt', () {
      const raw = '''
Transaksi Berhasil
Rp200.000
OVO
IMAS CICAH
Nominal Transfer Rp200.000
Pesan
-
Detail Transaksi
OVO Cash Terpakai Rp200.000
Tanggal 04 Aug 2026
Waktu 18:04
No. Referensi p01-260804-c6fbabd7-96...
Nominal Transfer Rp200.000
Total Rp200.000
PT. Visionet Internasional
NPWP: 01.654.600.4-063.000
No. Seri Faktur:
p01-260804-c6fbabd7-96d9-4fdc-998e-697cdc0069f0
''';
      final result = ocr.parseText(raw, ReceiptType.transfer);
      expect(result.sourceApp, OcrSourceApp.ovo);
      expect(result.provider, 'OVO');
      expect(result.customerName, 'IMAS CICAH');
      expect(result.amount, 200000);
      expect(result.referenceNumber, 'p01-260804-c6fbabd7-96d9-4fdc-998e-697cdc0069f0');
    });

    test('Tagihan PLN Pascabayar', () {
      const raw = '''
Tagihan PLN Pascabayar
IDPEL 538712345678
Nama Pelanggan SITI AMINAH
BL/TH DES26
Total Bayar Rp245.500
''';
      final result = ocr.parseText(raw, ReceiptType.tagihan);
      expect(result.accountNumber, '538712345678');
      expect(result.kwhInfo, 'DES26');
      expect(result.amount, 245500);
    });
  });
}
