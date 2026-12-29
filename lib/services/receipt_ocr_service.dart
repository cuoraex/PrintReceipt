import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import '../models/receipt_record.dart';
import 'receipt_formatter.dart';

class ParsedReceiptData {
  const ParsedReceiptData({
    required this.rawText,
    this.provider = '',
    this.customerName = '',
    this.accountNumber = '',
    this.amount = 0,
    this.referenceNumber = '',
    this.tokenCode = '',
    this.kwhInfo = '',
    this.notes = '',
  });

  final String rawText;
  final String provider;
  final String customerName;
  final String accountNumber;
  final int amount;
  final String referenceNumber;
  final String tokenCode;
  final String kwhInfo;
  final String notes;
}

/// 100% offline OCR service powered by Google ML Kit Text Recognition.
/// Reconstructs two-column banking & e-wallet receipts (ShopeePay, SeaBank,
/// BCA, myBCA, BRI, Mandiri, BNI, DANA, OVO, GoPay, PLN) by vertical row
/// position so labels stay paired with their values.
class ReceiptOcrService {
  const ReceiptOcrService();

  static const _transferProviders = [
    'Bank Jabar & Banten',
    'Bank Jabar',
    'SeaBank',
    'ShopeePay',
    'LinkAja',
    'Mandiri',
    'Permata',
    'Danamon',
    'Maybank',
    'GoPay',
    'CIMB',
    'DANA',
    'OCBC',
    'Mega',
    'Panin',
    'BTPN',
    'Jenius',
    'Allo',
    'Superbank',
    'Krom',
    'Bank DKI',
    'Bank Jatim',
    'Bank Jateng',
    'Bank Sumut',
    'Bank Nagari',
    'BJB',
    'BCA',
    'BRI',
    'BNI',
    'BSI',
    'BTN',
    'BNC',
    'Jago',
    'OVO',
    'Blu',
    'QRIS',
  ];

  static const _billProviders = [
    'Listrik Pascabayar',
    'PLN Pascabayar',
    'Tagihan PLN',
    'Google Play',
    'Multifinance',
    'IndiHome',
    'Telkomsel',
    'BPJS',
    'PDAM',
    'PLN',
    'XL',
    'Tri',
    'IM3',
    'FIF',
    'Adira',
    'WOM',
  ];

  static final _ignoredSenderRegex = RegExp(
    r'dikirim\s*dari|pengirim|nama\s*pengirim|atas\s*nama\s*rekening\s*asal|dari\s*rekening|rekening\s*sumber|rekening\s*debet|sumber\s*dana|bluaccount|wondr\s*savers|diterima\s*oleh|dikirim\s*ke\s*bank|dikirim\s*ke\s*e-?wallet|nama\s*penerbit|nama\s*produk|metode\s*pembayaran|payment\s*method|dana\s*id|dana\s*balance|smartpay|download\s*aplikasi|gratis\s*biaya\s*admin|chat\s*dengan\s*cs|bagi\s*jatah\s*bayar|jenis\s*transaksi',
    caseSensitive: false,
  );

  /// Opens the gallery and returns the chosen image file path (no OCR yet).
  Future<String?> pickImageFromGallery() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    return picked?.path;
  }

  /// Runs offline OCR on an already-selected image file path.
  Future<ParsedReceiptData> parseImageFile(
    String path,
    ReceiptType type,
  ) async {
    final inputImage = InputImage.fromFilePath(path);
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final recognized = await recognizer.processImage(inputImage);
      final orderedLines = _reconstructRows(recognized);
      final combinedText =
          orderedLines.isNotEmpty ? orderedLines.join('\n') : recognized.text;
      debugPrint('=== OCR RAW LINES ===\n$combinedText\n=====================');
      return parseText(combinedText, type);
    } finally {
      await recognizer.close();
    }
  }

  /// Opens the gallery, runs offline OCR on the chosen image, and returns
  /// parsed fields for [type]. Returns `null` if the user cancels.
  Future<ParsedReceiptData?> pickAndParse(ReceiptType type) async {
    final path = await pickImageFromGallery();
    if (path == null) return null;
    return parseImageFile(path, type);
  }

  /// Returns `true` when an ML Kit [TextLine] is tilted (e.g. diagonal
  /// `-30°..-45°` watermarks like `ShopeePay`, `peePo`, `DANA`) so we drop
  /// watermarks completely before row reconstruction.
  bool _isTiltedWatermark(TextLine line) {
    final angle = line.angle;
    if (angle != null && angle.abs() > 12.0) return true;
    final pts = line.cornerPoints;
    if (pts.length >= 2) {
      final dx = (pts[1].x - pts[0].x).toDouble();
      final dy = (pts[1].y - pts[0].y).toDouble();
      if (dx.abs() > 4 || dy.abs() > 4) {
        final deg = (math.atan2(dy, dx) * 180.0 / math.pi).abs();
        if (deg > 12.0 && deg < 168.0) return true;
      }
    }
    return false;
  }

  /// Groups horizontal ML Kit text lines by their vertical center Y coordinate
  /// so two-column bank receipts stay on the same row while diagonal watermarks
  /// are filtered out cleanly:
  ///   `Kirim Ke            ASEP RONAL PRAYOGA`
  ///   `                    SeaBank 901182038798`
  List<String> _reconstructRows(RecognizedText recognized) {
    final allLines = <TextLine>[];
    for (final block in recognized.blocks) {
      for (final line in block.lines) {
        if (!_isTiltedWatermark(line)) {
          allLines.add(line);
        }
      }
    }
    if (allLines.isEmpty) return const [];

    allLines.sort(
      (a, b) => a.boundingBox.center.dy.compareTo(b.boundingBox.center.dy),
    );

    final rows = <List<TextLine>>[];
    for (final line in allLines) {
      final centerY = line.boundingBox.center.dy;
      final height = line.boundingBox.height.clamp(12.0, 60.0);
      final tolerance = (height * 0.52).clamp(8.0, 34.0);

      List<TextLine>? matchedRow;
      for (final row in rows) {
        final avgY = row
                .map((l) => l.boundingBox.center.dy)
                .reduce((a, b) => a + b) /
            row.length;
        if ((centerY - avgY).abs() <= tolerance) {
          matchedRow = row;
          break;
        }
      }

      if (matchedRow != null) {
        matchedRow.add(line);
      } else {
        rows.add([line]);
      }
    }

    return rows.map((row) {
      row.sort((a, b) => a.boundingBox.left.compareTo(b.boundingBox.left));
      return row.map((l) => l.text.trim()).where((t) => t.isNotEmpty).join(' ');
    }).toList();
  }

  /// Extracts structured fields from reconstructed OCR text.
  ParsedReceiptData parseText(String rawText, ReceiptType type) {
    final lines = rawText
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final destLines = _extractDestinationLines(lines);
    final provider = _detectProvider(lines, destLines, rawText, type);
    final amount = _extractAmount(lines, rawText);
    final reference = _extractReference(lines);
    final customerName = _extractCustomerName(lines, destLines);
    final accountNumber = _extractAccountNumber(lines, destLines, type);
    final tokenCode =
        type == ReceiptType.tokenListrik ? _extractTokenCode(rawText) : '';
    final kwhInfo = type == ReceiptType.tokenListrik
        ? _extractKwhInfo(rawText)
        : (type == ReceiptType.tagihan ? _extractBillPeriod(rawText) : '');

    return ParsedReceiptData(
      rawText: rawText,
      provider: provider,
      customerName: customerName,
      accountNumber: accountNumber,
      amount: amount,
      referenceNumber: reference,
      tokenCode: tokenCode,
      kwhInfo: kwhInfo,
    );
  }

  /// Isolates the recipient/destination block (e.g. `Kirim Ke` + next 2 lines)
  /// so source bank/wallet watermarks never hijack recipient bank detection.
  List<String> _extractDestinationLines(List<String> lines) {
    // High-priority phrases allowed anywhere on the line (survives diagonal
    // watermarks like "Pay Kirim Ke ASEP RONAL PRAYOGA" or "S Kirim Ke ...").
    final priorityRegex = RegExp(
      r'(?:kirim\s*ke|bayar\s*ke|transfer\s*ke|ditransfer\s*ke|payment\s*to|receiver\s*detail|tujuan\s*transfer|tujuan\s*transaksi|rekening\s*tujuan|bank\s*tujuan)\s*[:\-]?\s*(.*)$',
      caseSensitive: false,
    );
    // Lower-priority anchored labels (must be at start of line).
    // Includes standalone "Kirim" when ML Kit drops "Ke" under a watermark.
    final fallbackRegex = RegExp(
      r'^(?:kirim|jenis\s*layanan|tujuan|penerima|nama\s*penerima|ke)\b[:\-]?\s*(.*)$',
      caseSensitive: false,
    );

    int matchIndex = -1;
    String inline = '';

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (_ignoredSenderRegex.hasMatch(line)) continue;
      final m = priorityRegex.firstMatch(line);
      if (m != null) {
        matchIndex = i;
        inline = (m.group(1) ?? '').trim();
        break;
      }
    }

    if (matchIndex < 0) {
      for (int i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (_ignoredSenderRegex.hasMatch(line)) continue;
        final m = fallbackRegex.firstMatch(line);
        if (m != null) {
          matchIndex = i;
          inline = (m.group(1) ?? '').trim();
          break;
        }
      }
    }

    if (matchIndex < 0) {
      // Blu by BCA Digital & similar card-style receipts have no "Kirim Ke"
      // label — locate `<Bank> - <digits>` or `bluVirtual Card` and include
      // the recipient/merchant line right above it.
      for (int i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (RegExp(
          r'(?:bluvirtual\s*card|^[A-Za-z][A-Za-z\s]{1,20}\s*[-–]\s*[\d\s•*Oo]{6,})',
          caseSensitive: false,
        ).hasMatch(line)) {
          final collected = <String>[];
          for (int k = i - 1; k >= 0 && k >= i - 2; k--) {
            final prev = lines[k].trim();
            final isBankLogo = _transferProviders.any(
              (p) => p.toUpperCase() == prev.toUpperCase(),
            );
            if (isBankLogo) continue;
            final isQuoteOrCurrency = prev.startsWith('"') ||
                RegExp(r'^(?:[-+]?\s*)?(?:IDR|Rp\.?)\s*[\d.,]+',
                        caseSensitive: false)
                    .hasMatch(prev);
            if (prev.length >= 2 &&
                !isQuoteOrCurrency &&
                !_ignoredSenderRegex.hasMatch(prev)) {
              collected.add(prev);
              break;
            }
          }
          collected.add(line);
          return collected;
        }
      }
      return const [];
    }

    final collected = <String>[];
    // On ShopeePay/DANA receipts, `Kirim Ke` is vertically centered between
    // the recipient name lines. If ML Kit paired `Kirim Ke` with line 2 of a
    // wrapped name (e.g. "AWAXXXX") OR with the bank line below it, always
    // peek at the immediately preceding line for line 1 (e.g. "DNID ZIHXX PUTXX").
    if (matchIndex > 0) {
      final prev = lines[matchIndex - 1].trim();
      final isPrevLabel = RegExp(
        r'^(?:dikirim|dari|pengirim|sumber|waktu|tanggal|status|rincian|berhasil|selesai|jumlah|total|nominal|metode|penerima|nama\s*pengirim|rekening\s*sumber|transaction\s*success|payment\s*success|transfer\s*berhasil|transaksi\s*berhasil)\b',
        caseSensitive: false,
      ).hasMatch(prev);
      final looksLikeWatermark = RegExp(
        r'^(?:shopeepay|pay|s|dana|gopay|berhasil|selesai)$',
        caseSensitive: false,
      ).hasMatch(prev);
      final looksLikeCurrency = RegExp(
        r'^(?:[-+]?\s*)?(?:IDR|Rp\.?)\s*[\d.,]+',
        caseSensitive: false,
      ).hasMatch(prev);
      if (prev.length >= 2 &&
          !isPrevLabel &&
          !looksLikeWatermark &&
          !looksLikeCurrency &&
          !_ignoredSenderRegex.hasMatch(prev) &&
          !_looksLikeNumberOnly(prev) &&
          !_looksLikeBankAccountLine(prev)) {
        collected.add(prev);
      }
    }
    if (inline.isNotEmpty) collected.add(inline);
    for (int j = matchIndex + 1; j < lines.length && collected.length < 5; j++) {
      final next = lines[j];
      if (_ignoredSenderRegex.hasMatch(next)) break;
      if (RegExp(
        r'^(?:waktu|tanggal|sumber|jumlah|total|nominal|rincian|order\s*sn|no\.?\s*ref|deskripsi|catatan|biaya)\b',
        caseSensitive: false,
      ).hasMatch(next)) {
        break;
      }
      collected.add(next);
    }
    return collected;
  }

  String _detectProvider(
    List<String> lines,
    List<String> destLines,
    String rawText,
    ReceiptType type,
  ) {
    if (type == ReceiptType.tokenListrik) return 'PLN Prabayar';
    final fullUpper = rawText.toUpperCase();

    // Explicit "<Bank> Virtual Account" / "<Bank> Virtual Card"
    // (e.g. "No. BCA Virtual Account", "bluVirtual Card").
    if (type == ReceiptType.transfer) {
      if (fullUpper.contains('BLUVIRTUAL CARD')) {
        return 'Blu Virtual Card';
      }
      final vaMatch = RegExp(
        r'\b(BCA|BRI|BNI|BSI|BTN|Blu|Mandiri|Permata|CIMB|Danamon|SeaBank|Jago|BJB)\s+Virtual\s+(Account|Card)\b',
        caseSensitive: false,
      ).firstMatch(rawText);
      if (vaMatch != null) {
        final rawBank = vaMatch.group(1)!;
        final bank = rawBank.toLowerCase() == 'blu'
            ? 'Blu'
            : rawBank.toUpperCase();
        final kind = vaMatch.group(2)!.toLowerCase() == 'card'
            ? 'Card'
            : 'Account';
        return '$bank Virtual $kind';
      }
    }

    final list =
        type == ReceiptType.transfer ? _transferProviders : _billProviders;

    // 2. Also normalize well-known full official bank names & regional aliases.
    final destUpper = destLines.join(' ').toUpperCase();
    if (destUpper.contains('CENTRAL ASIA')) return 'BCA';
    if (destUpper.contains('RAKYAT INDONESIA')) return 'BRI';
    if (destUpper.contains('NEGARA INDONESIA')) return 'BNI';
    if (destUpper.contains('SYARIAH INDONESIA')) return 'BSI';
    if (destUpper.contains('TABUNGAN NEGARA')) return 'BTN';
    if (destUpper.contains('JABAR') || destUpper.contains('BJB')) {
      return 'BJB';
    }

    // 1. Prioritize destination block (`Kirim Ke` / `Tujuan` / `Penerima`).
    if (destLines.isNotEmpty) {
      for (final p in list) {
        if (destUpper.contains(p.toUpperCase())) return p;
      }
    }

    // Detect QRIS payments (ID & EN: `Nama Pengakuisisi`, `Lokasi Merchant`,
    // `Acquirer Name`, `Merchant Location`, `RRN QRIS`).
    if (fullUpper.contains('PENGAKUISISI') ||
        fullUpper.contains('LOKASI MERCHANT') ||
        fullUpper.contains('ACQUIRER NAME') ||
        fullUpper.contains('MERCHANT LOCATION') ||
        fullUpper.contains('RRN QRIS')) {
      return 'QRIS';
    }

    // 2. Fallback: scan non-sender, non-watermark lines.
    final filteredUpper = lines
        .where((l) => !_ignoredSenderRegex.hasMatch(l))
        .join(' ')
        .toUpperCase();
    for (final p in list) {
      if (filteredUpper.contains(p.toUpperCase())) return p;
    }

    // 3. Final fallback: full raw text.
    final upper = rawText.toUpperCase();
    for (final p in list) {
      if (upper.contains(p.toUpperCase())) return p;
    }
    return '';
  }

  int _extractAmount(List<String> lines, String rawText) {
    final ignoredAmountLine = RegExp(
      r'biaya\s*admin|admin\s*bank|voucher|diskon|koin\s*shopee|penghematan|cashback|promo|gratis|ppn|meterai|pbjt|angsuran',
      caseSensitive: false,
    );

    // 1. Priority explicit payment/transfer labels (ID & EN across banks/e-wallets).
    final labeledPattern = RegExp(
      r'(?:kamu\s*membayar|jumlah\s*kirim\s*uang|jumlah\s*pembayaran|total\s*pembayaran|total\s*payment|total\s*dibayar|total\s*debet|total\s*nominal|total\s*bayar|rp\s*bayar|total\s*transaksi|nominal\s*transfer|nominal|jumlah\s*transfer|jumlah\s*bayar|jumlah\s*nominal|jumlah\s*uang|harga\s*token|tagihan|total)\D{0,16}(?:IDR|Rp\.?)?\s*([\d.,]{4,20})',
      caseSensitive: false,
    );
    for (final line in lines) {
      if (ignoredAmountLine.hasMatch(line)) continue;
      final match = labeledPattern.firstMatch(line);
      if (match != null) {
        final parsed = _normalizeCurrency(match.group(1) ?? '');
        if (parsed >= 1000 && parsed < 500000000) return parsed;
      }
    }

    // 2. Direct currency prefix on non-fee/non-promo lines
    //    (supports "-Rp250.000", "IDR 100,000.00", "Rp 250.000").
    final currencyRegex = RegExp(
      r'(?:IDR|Rp\.?)\s*([\d.,]{4,20})',
      caseSensitive: false,
    );
    int bestCurrency = 0;
    for (final line in lines) {
      if (ignoredAmountLine.hasMatch(line)) continue;
      for (final m in currencyRegex.allMatches(line)) {
        final parsed = _normalizeCurrency(m.group(1) ?? '');
        if (parsed >= 1000 && parsed < 500000000 && parsed > bestCurrency) {
          bestCurrency = parsed;
        }
      }
    }
    if (bestCurrency > 0) return bestCurrency;

    // 3. Final fallback across full rawText.
    for (final m in currencyRegex.allMatches(rawText)) {
      final parsed = _normalizeCurrency(m.group(1) ?? '');
      if (parsed >= 1000 && parsed < 500000000 && parsed > bestCurrency) {
        bestCurrency = parsed;
      }
    }
    return bestCurrency;
  }

  int _normalizeCurrency(String raw) {
    var cleaned = raw.trim();
    // Strip decimal cents like ".00" or ",00" at the end
    cleaned = cleaned.replaceAll(RegExp(r'[,.]\d{2}$'), '');
    return ReceiptFormatter.parseDigits(cleaned);
  }

  String _extractReference(List<String> lines) {
    String cleanRef(String raw) => raw
        .replaceAll(RegExp(r'\s*SALIN\s*$', caseSensitive: false), '')
        .replaceAll(RegExp(r'\.+$'), '')
        .replaceAll(RegExp(r'[\s\[\]|•]+$'), '')
        .trim();

    bool isSnContinuation(String rawLine) {
      final compact = rawLine
          .replaceAll(RegExp(r'\s+'), '')
          .replaceAll(RegExp(r'[\[\]|•]+$'), '');
      if (compact.length < 5 || compact.length > 28) return false;
      if (!RegExp(r'^[A-Za-z0-9\-]+$').hasMatch(compact)) return false;
      // Must contain at least one digit so plain words (e.g. "Download") never append.
      if (!RegExp(r'\d').hasMatch(compact)) return false;
      return !RegExp(
        r'^(?:download|aplikasi|shopee|berhasil|selesai|waktu|tanggal|status|sumber|jumlah|total|nominal|rincian|gratis|biaya|admin|referensi|deskripsi|catatan|no\.?ref|npwp)',
        caseSensitive: false,
      ).hasMatch(compact);
    }

    String stitchContinuation(String base, int startIdx) {
      var result = base;
      for (int k = startIdx; k < lines.length && k < startIdx + 3; k++) {
        final next = lines[k].trim();
        // Skip diagonal watermark noise between wrapped SN lines.
        if (RegExp(r'^(?:shopeepay|pay|s|dana|gopay)$', caseSensitive: false)
            .hasMatch(next)) {
          continue;
        }
        if (isSnContinuation(next)) {
          final compact = next
              .replaceAll(RegExp(r'\s+'), '')
              .replaceAll(RegExp(r'[\[\]|•]+$'), '');
          result = '$result$compact';
        } else {
          break;
        }
      }
      return result;
    }

    bool isValidRefToken(String value) {
      if (value.length < 6 || value.length > 48) return false;
      // Real SN / ref codes always contain at least one digit — reject pure
      // watermark words like "SShopeePay", "ShopeePay", "Download", etc.
      if (!RegExp(r'\d').hasMatch(value)) return false;
      if (RegExp(
        r'shopeepay|download|aplikasi|berhasil|selesai|terima|kasih',
        caseSensitive: false,
      ).hasMatch(value)) {
        return false;
      }
      return true;
    }

    // 1. Prioritize SN (`Order SN`, `Transaksi SN`, `External Serial Number`,
    //    `Serial Number`) — including 2-to-3 line wrapped alphanumeric codes.
    final snPattern = RegExp(
      r'(?:order\s*sn|transaksi\s*sn|external\s*serial\s*number|serial\s*number|\bsn\b)\s*[:\-]?\s*([A-Za-z0-9\-]{6,48})',
      caseSensitive: false,
    );
    for (int i = 0; i < lines.length; i++) {
      final match = snPattern.firstMatch(lines[i]);
      if (match != null) {
        final base = cleanRef(match.group(1) ?? '');
        if (isValidRefToken(base)) return stitchContinuation(base, i + 1);
      }
      if (RegExp(
            r'^(order\s*sn|transaksi\s*sn|external\s*serial\s*number|serial\s*number|sn)$',
            caseSensitive: false,
          ).hasMatch(lines[i])) {
        // On ShopeePay Share images, "Order SN" sits vertically centered
        // between Part 1 (line i - 1) and Part 2 (line i + 1)!
        final parts = <String>[];
        if (i > 0) {
          final prev = cleanRef(lines[i - 1].replaceAll(RegExp(r'\s+'), ''));
          if (isValidRefToken(prev)) parts.add(prev);
        }
        if (i + 1 < lines.length) {
          final next = cleanRef(lines[i + 1].replaceAll(RegExp(r'\s+'), ''));
          if (isValidRefToken(next)) parts.add(next);
        }
        if (parts.isNotEmpty) {
          return stitchContinuation(parts.join(), i + 2);
        }
      }
    }

    // 2. Fallback: `ID #FT...` (Flip), `No. Ref blu`, `No. Referensi`, etc.
    final flipIdMatch = RegExp(
      r'\bID\s*#\s*([A-Z0-9]{6,24})\b',
      caseSensitive: false,
    ).firstMatch(lines.join('\n'));
    if (flipIdMatch != null) {
      final candidate = cleanRef(flipIdMatch.group(1)!);
      if (isValidRefToken(candidate)) return candidate;
    }

    final refBluMatch = RegExp(
      r'no\.?\s*ref\s*blu\s*[:\-]?\s*([\d\s]{8,28})',
      caseSensitive: false,
    ).firstMatch(lines.join('\n'));
    if (refBluMatch != null) {
      final compact = refBluMatch.group(1)!.replaceAll(RegExp(r'\s+'), '');
      if (isValidRefToken(compact)) return compact;
    }

    final refFallbackPattern = RegExp(
      r'(?:no\.?\s*ref(?:\s*pln|erensi)?(?:\s*/\s*journal)?|id\s*referensi|nomor\s*referensi|ref(?:erensi)?\s*id|partner\s*receipt\s*id|no\.?\s*pesanan|kode\s*ref|journal|rrn(?:\s*qris)?|order\s*id|id\s*transaksi|transaction\s*id|no\.?\s*transaksi|ref)\s*[:\-]?\s*([A-Za-z0-9\-]{6,48})',
      caseSensitive: false,
    );
    for (int i = 0; i < lines.length; i++) {
      final match = refFallbackPattern.firstMatch(lines[i]);
      if (match != null) {
        final base = cleanRef(match.group(1) ?? '');
        if (isValidRefToken(base)) return stitchContinuation(base, i + 1);
      }
      if (RegExp(
            r'^(no\.?\s*ref(?:erensi)?|nomor\s*referensi|referensi|id\s*transaksi|no\.?\s*transaksi|ref)$',
            caseSensitive: false,
          ).hasMatch(lines[i])) {
        final parts = <String>[];
        if (i > 0) {
          final prev = cleanRef(
            lines[i - 1]
                .replaceAll(RegExp(r'^nomor\s+', caseSensitive: false), '')
                .replaceAll(RegExp(r'\s+'), ''),
          );
          if (isValidRefToken(prev)) parts.add(prev);
        }
        if (i + 1 < lines.length) {
          final next = cleanRef(lines[i + 1].replaceAll(RegExp(r'\s+'), ''));
          if (isValidRefToken(next)) parts.add(next);
        }
        if (parts.isNotEmpty) {
          return stitchContinuation(parts.join(), i + 2);
        }
      }
    }
    return '';
  }

  String _cleanName(String raw) {
    var s = raw.trim();
    // Remove leading/trailing arrow/chevron icons and UI copy buttons
    s = s.replaceAll(RegExp(r'\s*SALIN\s*$', caseSensitive: false), '');
    s = s.replaceAll(RegExp(r'^[>•\-:()\[\]]+\s*'), '');
    s = s.replaceAll(RegExp(r'\s*[>•]+$'), '');
    // Strip stray diagonal watermark words/fragments like "ShopeePay", "peePo", "hopee"
    s = s.replaceAll(RegExp(r'\b(?:s?ho)?pee[a-z]{0,5}\b', caseSensitive: false), '');
    s = s.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
    // Strip tiny bank logo text or inline field labels accidentally kept at start
    // (e.g. "bank bjb ", "hank bib ", "BUBRI ", "Name ", "Nama ", "KBRI ", "BRI ", "S ")
    s = s.replaceAll(
      RegExp(
        r'^(?:nama\s*tujuan|nama\s*penerima|name|nama|[bh]ank\s+[a-z0-9]{2,6}|b[ru]bri|k?bri|bca|bni|bsi|s|o)\s*[:\-]?\s+',
        caseSensitive: false,
      ),
      '',
    );
    // Strip trailing parenthesized account numbers e.g. "Budi (123456789)"
    s = s.replaceAll(RegExp(r'\s*\([\d\s\-*]+\)\s*$'), '').trim();
    return s;
  }

  bool _looksLikeBankAccountLine(String s) {
    final upper = s.toUpperCase();
    // Catch Blu virtual card lines (e.g. "bluVirtual Card - ........ .... 8379")
    if (upper.contains('BLUVIRTUAL')) return true;
    // Catch standalone bank name lines (e.g. "Bank Jabar & Banten (BJB) >")
    if (RegExp(r'^BANK\s+', caseSensitive: false).hasMatch(s.trim()) &&
        s.length <= 40) {
      return true;
    }
    final hasDigits =
        RegExp(r'\d{6,}').hasMatch(s.replaceAll(RegExp(r'[\s\-]'), ''));
    if (!hasDigits) return false;
    return _transferProviders.any((p) => upper.contains(p.toUpperCase()));
  }

  String _extractCustomerName(List<String> lines, List<String> destLines) {
    // 1. From destination block (`Kirim Ke`), joining wrapped multi-line names
    //    (e.g. "DNID ZIHXX PUTXX" + "AWAXXXX") while skipping bank/account lines.
    if (destLines.isNotEmpty) {
      final nameParts = <String>[];
      for (final d in destLines) {
        if (_looksLikeBankAccountLine(d) || _ignoredSenderRegex.hasMatch(d)) {
          if (nameParts.isNotEmpty) break;
          continue;
        }
        final cleaned = _cleanName(d);
        if (cleaned.length < 2) continue;
        if (_looksLikeNumberOnly(cleaned) ||
            _looksLikeBankAccountLine(cleaned) ||
            _ignoredSenderRegex.hasMatch(cleaned)) {
          if (nameParts.isNotEmpty) break;
          continue;
        }
        nameParts.add(cleaned);
      }
      if (nameParts.isNotEmpty) return nameParts.join(' ');
    }

    // 2. Fallback: explicit labeled name lines across receipt (ID & EN, skipping sender/source).
    final labelRegex = RegExp(
      r'^(?:kirim\s*ke|bayar\s*ke|transfer\s*ke|ditransfer\s*ke|payment\s*to|merchant\s*name|nama\s*penerima|penerima|nama\s*pelanggan|pelanggan|kepada|nama\s*tujuan|ke\s*rekening|ke|nama|name)\s*[:\-]?\s*(.*)$',
      caseSensitive: false,
    );
    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (_ignoredSenderRegex.hasMatch(line)) continue;
      final match = labelRegex.firstMatch(line);
      if (match != null) {
        final inline = _cleanName(match.group(1) ?? '');
        if (inline.length >= 2 &&
            !_looksLikeNumberOnly(inline) &&
            !_looksLikeBankAccountLine(inline)) {
          return inline;
        }
        if (i + 1 < lines.length) {
          final next = _cleanName(lines[i + 1]);
          if (next.length >= 2 &&
              !_looksLikeNumberOnly(next) &&
              !_looksLikeBankAccountLine(next) &&
              !_ignoredSenderRegex.hasMatch(next)) {
            return next;
          }
        }
      }
    }
    return '';
  }

  String _extractAccountNumber(
    List<String> lines,
    List<String> destLines,
    ReceiptType type,
  ) {
    // 1. Check destination block lines first: handles `SeaBank: 901182038798`,
    //    `SeaBank 901182038798`, `BCA 157O292052` (fixes OCR O->0 confusion!).
    for (final d in destLines) {
      if (d.toUpperCase().contains('BLUVIRTUAL')) {
        final last4 = RegExp(r'(\d{4})\s*$').firstMatch(d);
        if (last4 != null) return '••••${last4.group(1)}';
      }
      final normalized = d.replaceAllMapped(
        RegExp(r'(?<=\d)[Oo](?=\d|\s|$)'),
        (_) => '0',
      );
      final match = RegExp(r'([\d][\d\s\-*•]{5,26}[\d*])').firstMatch(normalized);
      if (match != null) {
        final raw = (match.group(1) ?? '').trim();
        final digits = raw.replaceAll(RegExp(r'[^0-9*•]'), '');
        if (digits.length >= 6 ||
            (raw.contains('•') && digits.replaceAll('•', '').length >= 3)) {
          return raw.replaceAll(RegExp(r'\s+'), '');
        }
      }
    }

    // 2. Explicit account/meter/VA labels (ID & EN) + GoBills inline IDPEL.
    final goBillsMatch = RegExp(
      r'gobills\s*[-–]\s*[^\n\-–]+\s*[-–]\s*(\d{8,16})',
      caseSensitive: false,
    ).firstMatch(lines.join('\n'));
    if (goBillsMatch != null) return goBillsMatch.group(1) ?? '';

    final labelRegex = RegExp(
      r'(?:ke\s*nom[oe]r\s*rekening|no\.?\s*rekening(?:\s*tujuan)?|rekening\s*tujuan|tujuan\s*rekening|rek\.?\s*tujuan|ke\s*rekening|bank\s*account|dana\s*account|nomor\s*hp\s*/\s*tujuan|no\.?\s*tujuan|nomor\s*tujuan|tujuan|id\s*pel(?:anggan)?|no\.?\s*meter|nomor\s*meter|idpel|no\.?\s*tagihan|nomor\s*va|no\.?\s*(?:[a-z]{2,10}\s+)?virtual\s*account|virtual\s*account)\s*[:\-]?\s*(?:[A-Za-z]+\s*)?([\d•*\s\-]{4,28})',
      caseSensitive: false,
    );
    for (int i = 0; i < lines.length; i++) {
      final match = labelRegex.firstMatch(lines[i]);
      if (match != null) {
        final raw = (match.group(1) ?? '').trim();
        final digits = raw.replaceAll(RegExp(r'[^0-9*•]'), '');
        if (digits.length >= 6 ||
            (raw.contains('•') && digits.replaceAll('•', '').length >= 3)) {
          return raw.replaceAll(RegExp(r'\s+'), '');
        }
      }
      if (RegExp(
            r'(rekening\s*tujuan|tujuan\s*rekening|no\.?\s*rekening|no\.?\s*tujuan|nomor\s*hp|id\s*pel|idpel|no\.?\s*meter|no\.?\s*tagihan|nomor\s*va)',
            caseSensitive: false,
          ).hasMatch(lines[i]) &&
          i + 1 < lines.length) {
        final digits = lines[i + 1].replaceAll(RegExp(r'[^0-9*]'), '');
        if (digits.length >= 6 && digits.length <= 22) {
          return lines[i + 1].replaceAll(RegExp(r'\s+'), '');
        }
      }
    }

    // 3. Fallback: Indonesian e-wallet phone number or PLN IDPEL/meter.
    if (type == ReceiptType.tokenListrik) {
      final match = RegExp(r'\b(\d{11,12})\b').firstMatch(lines.join(' '));
      if (match != null) return match.group(1) ?? '';
    } else if (type == ReceiptType.transfer) {
      final phone = RegExp(r'\b(08\d{8,11})\b').firstMatch(lines.join(' '));
      if (phone != null) return phone.group(1) ?? '';
    }
    return '';
  }

  String _extractTokenCode(String rawText) {
    final grouped = RegExp(
      r'(\d{4})[\s\-]+(\d{4})[\s\-]+(\d{4})[\s\-]+(\d{4})[\s\-]+(\d{4})',
    ).firstMatch(rawText);
    if (grouped != null) {
      return List.generate(5, (i) => grouped.group(i + 1) ?? '').join();
    }
    final plain = RegExp(r'\b(\d{20})\b').firstMatch(rawText);
    if (plain != null) return plain.group(1) ?? '';
    return '';
  }

  String _extractKwhInfo(String rawText) {
    final kwhInline = RegExp(r'(\d+(?:[.,]\d+)?\s*kWh)', caseSensitive: false)
        .firstMatch(rawText);
    final kwhLabeled = RegExp(
      r'(?:jml\.?\s*kwh|jumlah\s*kwh)\s*[:\-]?\s*([\d.,]+)',
      caseSensitive: false,
    ).firstMatch(rawText);
    final kwhText = kwhInline != null
        ? kwhInline.group(1)!.trim()
        : (kwhLabeled != null ? '${kwhLabeled.group(1)!.trim()} kWh' : null);

    final daya = RegExp(
      r'(R\d\s*/\s*\d+\s*VA|\d{3,4}\s*VA)',
      caseSensitive: false,
    ).firstMatch(rawText);
    final parts = <String>[
      if (daya != null) daya.group(1)!.trim(),
      if (kwhText != null) kwhText,
    ];
    return parts.join(' • ');
  }

  String _extractBillPeriod(String rawText) {
    final blth = RegExp(
      r'(?:bl\s*/\s*th|bulan\s*/\s*tahun|periode(?:\s*tagihan)?)\s*[:\-]?\s*([A-Z]{3}\s*\d{2,4})',
      caseSensitive: false,
    ).firstMatch(rawText);
    if (blth != null) {
      return blth.group(1)!.replaceAll(RegExp(r'\s+'), '').toUpperCase();
    }
    return '';
  }

  bool _looksLikeNumberOnly(String s) {
    final stripped = s.replaceAll(RegExp(r'[\d\s\-.,/*:]'), '');
    return stripped.isEmpty;
  }
}
