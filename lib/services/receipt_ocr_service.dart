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
/// Reconstructs two-column banking receipts (BCA, myBCA, BRI, Mandiri, BNI,
/// DANA, OVO, GoPay, ShopeePay, PLN) by vertical row position so labels stay
/// paired with their values.
class ReceiptOcrService {
  const ReceiptOcrService();

  static const _transferProviders = [
    'ShopeePay',
    'LinkAja',
    'SeaBank',
    'Mandiri',
    'Permata',
    'GoPay',
    'CIMB',
    'DANA',
    'BCA',
    'BRI',
    'BNI',
    'BSI',
    'BTN',
    'Jago',
    'OVO',
    'QRIS',
  ];

  static const _billProviders = [
    'Listrik Pascabayar',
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

  /// Groups ML Kit text lines by their vertical center Y coordinate so
  /// two-column bank receipts stay on the same row:
  ///   `Nama Penerima   SAHRUL MUBAROK`
  ///   `Rekening Tujuan 157-034-7035`
  List<String> _reconstructRows(RecognizedText recognized) {
    final allLines = <TextLine>[];
    for (final block in recognized.blocks) {
      allLines.addAll(block.lines);
    }
    if (allLines.isEmpty) return const [];

    allLines.sort(
      (a, b) => a.boundingBox.center.dy.compareTo(b.boundingBox.center.dy),
    );

    final rows = <List<TextLine>>[];
    for (final line in allLines) {
      final centerY = line.boundingBox.center.dy;
      final height = line.boundingBox.height.clamp(12.0, 80.0);
      final tolerance = height * 0.65;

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

    final provider = _detectProvider(rawText, type);
    final amount = _extractAmount(lines, rawText);
    final reference = _extractReference(lines);
    final customerName = _extractCustomerName(lines);
    final accountNumber = _extractAccountNumber(lines, type);
    final tokenCode =
        type == ReceiptType.tokenListrik ? _extractTokenCode(rawText) : '';
    final kwhInfo =
        type == ReceiptType.tokenListrik ? _extractKwhInfo(rawText) : '';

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

  String _detectProvider(String rawText, ReceiptType type) {
    if (type == ReceiptType.tokenListrik) return 'PLN Prabayar';
    final upper = rawText.toUpperCase();
    final list =
        type == ReceiptType.transfer ? _transferProviders : _billProviders;
    for (final p in list) {
      if (upper.contains(p.toUpperCase())) return p;
    }
    return '';
  }

  int _extractAmount(List<String> lines, String rawText) {
    // 1. Direct currency prefix (supports both "IDR 100,000.00" and "Rp 100.000")
    final currencyRegex = RegExp(
      r'(?:IDR|Rp\.?)\s*([\d.,]{4,20})',
      caseSensitive: false,
    );
    int bestCurrency = 0;
    for (final m in currencyRegex.allMatches(rawText)) {
      final parsed = _normalizeCurrency(m.group(1) ?? '');
      if (parsed >= 1000 && parsed < 500000000 && parsed > bestCurrency) {
        bestCurrency = parsed;
      }
    }
    if (bestCurrency > 0) return bestCurrency;

    // 2. Labeled amount fallback
    final labeledPattern = RegExp(
      r'(?:total\s*bayar|total\s*pembayaran|total\s*transaksi|nominal|jumlah\s*transfer|jumlah\s*bayar|total|tagihan)\D{0,14}(?:IDR|Rp\.?)?\s*([\d.,]{4,20})',
      caseSensitive: false,
    );
    for (final line in lines) {
      final match = labeledPattern.firstMatch(line);
      if (match != null) {
        final parsed = _normalizeCurrency(match.group(1) ?? '');
        if (parsed >= 1000 && parsed < 500000000) return parsed;
      }
    }
    return 0;
  }

  int _normalizeCurrency(String raw) {
    var cleaned = raw.trim();
    // Strip decimal cents like ".00" or ",00" at the end
    cleaned = cleaned.replaceAll(RegExp(r'[,.]\d{2}$'), '');
    return ReceiptFormatter.parseDigits(cleaned);
  }

  String _extractReference(List<String> lines) {
    final pattern = RegExp(
      r'(?:no\.?\s*ref(?:erensi)?(?:\s*/\s*journal)?|nomor\s*referensi|ref(?:erensi)?\s*id|partner\s*receipt\s*id|order\s*(?:sn|id)(?:\s*/\s*ref)?|id\s*transaksi|no\.?\s*transaksi|kode\s*ref|journal|ref)\s*[:\-]?\s*([A-Z0-9\-]{6,30})',
      caseSensitive: false,
    );
    for (int i = 0; i < lines.length; i++) {
      final match = pattern.firstMatch(lines[i]);
      if (match != null) {
        final value = (match.group(1) ?? '').trim();
        if (value.isNotEmpty) return value;
      }
      if (RegExp(
              r'^(no\.?\s*ref(?:erensi)?|nomor\s*referensi|order\s*sn|id\s*transaksi|no\.?\s*transaksi|ref)$',
              caseSensitive: false)
          .hasMatch(lines[i]) &&
          i + 1 < lines.length) {
        final candidate = lines[i + 1].replaceAll(RegExp(r'\s+'), '');
        if (candidate.length >= 6 && candidate.length <= 30) {
          return candidate;
        }
      }
    }
    return '';
  }

  String _extractCustomerName(List<String> lines) {
    final labelRegex = RegExp(
      r'^(?:nama\s*penerima|penerima|nama\s*pelanggan|pelanggan|kepada|nama\s*tujuan|ke\s*rekening|ke|nama)\s*[:\-]?\s*(.*)$',
      caseSensitive: false,
    );
    for (int i = 0; i < lines.length; i++) {
      final match = labelRegex.firstMatch(lines[i]);
      if (match != null) {
        var inline = (match.group(1) ?? '').trim();
        // Strip trailing parenthesized account numbers e.g. "Budi (123456789)"
        inline = inline.replaceAll(RegExp(r'\s*\([\d\s\-*]+\)\s*$'), '').trim();
        if (inline.length >= 2 && !_looksLikeNumberOnly(inline)) {
          return inline;
        }
        if (i + 1 < lines.length) {
          final next = lines[i + 1].trim();
          if (next.length >= 2 && !_looksLikeNumberOnly(next)) {
            return next;
          }
        }
      }
    }
    return '';
  }

  String _extractAccountNumber(List<String> lines, ReceiptType type) {
    final labelRegex = RegExp(
      r'(?:no\.?\s*rekening(?:\s*tujuan)?|rekening\s*tujuan|tujuan\s*rekening|rek\.?\s*tujuan|ke\s*rekening|nomor\s*hp\s*/\s*tujuan|no\.?\s*tujuan|nomor\s*tujuan|tujuan|id\s*pel(?:anggan)?|no\.?\s*meter|nomor\s*meter|idpel|no\.?\s*tagihan|nomor\s*va|virtual\s*account)\s*[:\-]?\s*([\d\s\-*]{6,28})',
      caseSensitive: false,
    );
    for (int i = 0; i < lines.length; i++) {
      final match = labelRegex.firstMatch(lines[i]);
      if (match != null) {
        final raw = (match.group(1) ?? '').trim();
        final digits = raw.replaceAll(RegExp(r'[^0-9*]'), '');
        if (digits.length >= 6) return raw.replaceAll(RegExp(r'\s+'), '');
      }
      if (RegExp(
              r'(rekening\s*tujuan|tujuan\s*rekening|no\.?\s*rekening|no\.?\s*tujuan|nomor\s*hp|id\s*pel|idpel|no\.?\s*meter|no\.?\s*tagihan|nomor\s*va)',
              caseSensitive: false)
          .hasMatch(lines[i]) &&
          i + 1 < lines.length) {
        final digits = lines[i + 1].replaceAll(RegExp(r'[^0-9*]'), '');
        if (digits.length >= 6 && digits.length <= 22) {
          return lines[i + 1].replaceAll(RegExp(r'\s+'), '');
        }
      }
    }

    // Fallback: Indonesian e-wallet phone number (08xxxxxxxxxx) or PLN IDPEL/meter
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
    final kwh = RegExp(r'(\d+(?:[.,]\d+)?\s*kWh)', caseSensitive: false)
        .firstMatch(rawText);
    final daya = RegExp(
      r'(R\d\s*/\s*\d+\s*VA|\d{3,4}\s*VA)',
      caseSensitive: false,
    ).firstMatch(rawText);
    final parts = <String>[
      if (daya != null) daya.group(1)!.trim(),
      if (kwh != null) kwh.group(1)!.trim(),
    ];
    return parts.join(' • ');
  }

  bool _looksLikeNumberOnly(String s) {
    final stripped = s.replaceAll(RegExp(r'[\d\s\-.,/*:]'), '');
    return stripped.isEmpty;
  }
}
