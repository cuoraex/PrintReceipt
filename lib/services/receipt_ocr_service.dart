import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../models/receipt_record.dart';
import 'receipt_formatter.dart';

/// Top-level isolate function for lightweight image preprocessing before OCR.
/// Returns a temp file path if preprocessing was needed (dark-mode screenshot
/// or low-resolution compressed image), or `null` to use the original file.
String? _preprocessImageForOcr(String sourcePath) {
  try {
    final bytes = File(sourcePath).readAsBytesSync();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;

    // Sample luminance on a fast 16x16 grid to detect dark-mode screenshots.
    double lumaSum = 0;
    int samples = 0;
    final stepX = math.max(1, decoded.width ~/ 16);
    final stepY = math.max(1, decoded.height ~/ 16);
    for (int y = 0; y < decoded.height; y += stepY) {
      for (int x = 0; x < decoded.width; x += stepX) {
        final p = decoded.getPixel(x, y);
        lumaSum += 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
        samples++;
      }
    }
    final avgLuma = samples > 0 ? lumaSum / samples : 255.0;
    final isDarkMode = avgLuma < 110.0;
    final isLowRes = decoded.width < 720;

    if (!isDarkMode && !isLowRes) return null;

    var processed = decoded;
    if (isLowRes) {
      final targetWidth = math.min(1080, decoded.width * 2);
      processed = img.copyResize(
        processed,
        width: targetWidth,
        interpolation: img.Interpolation.cubic,
      );
    }
    if (isDarkMode) {
      processed = img.invert(processed);
      processed = img.contrast(processed, contrast: 115);
    }

    final outPath =
        '${Directory.systemTemp.path}${Platform.pathSeparator}ocr_prep_${DateTime.now().microsecondsSinceEpoch}.png';
    File(outPath).writeAsBytesSync(img.encodePng(processed));
    return outPath;
  } catch (_) {
    return null;
  }
}

/// Source application or bank identified from unique screenshot fingerprints.
enum OcrSourceApp {
  shopeePay('ShopeePay'),
  goPay('GoPay'),
  dana('DANA'),
  myBca('myBCA'),
  bcaMobile('BCA mobile'),
  bluBca('Blu by BCA'),
  brimo('BRImo'),
  bniMobile('BNI Mobile'),
  bjbMobile('BJB Mobile'),
  livinMandiri('Livin\' by Mandiri'),
  ovo('OVO'),
  flip('Flip'),
  mitraBukalapak('Mitra Bukalapak'),
  unknown('Umum');

  const OcrSourceApp(this.label);
  final String label;
}

class ParsedReceiptData {
  const ParsedReceiptData({
    required this.rawText,
    this.sourceApp = OcrSourceApp.unknown,
    this.provider = '',
    this.customerName = '',
    this.accountNumber = '',
    this.amount = 0,
    this.referenceNumber = '',
    this.referenceLabel = 'SN',
    this.tokenCode = '',
    this.kwhInfo = '',
    this.idpel = '',
    this.notes = '',
    this.transactionDate,
  });

  final String rawText;
  final OcrSourceApp sourceApp;
  final String provider;
  final String customerName;
  final String accountNumber;
  final int amount;
  final String referenceNumber;
  final String referenceLabel;
  final String tokenCode;
  final String kwhInfo;
  final String idpel;
  final String notes;
  final DateTime? transactionDate;

  ParsedReceiptData copyWith({
    DateTime? transactionDate,
    String? referenceNumber,
    String? referenceLabel,
  }) => ParsedReceiptData(
    rawText: rawText,
    sourceApp: sourceApp,
    provider: provider,
    customerName: customerName,
    accountNumber: accountNumber,
    amount: amount,
    referenceNumber: referenceNumber ?? this.referenceNumber,
    referenceLabel: referenceLabel ?? this.referenceLabel,
    tokenCode: tokenCode,
    kwhInfo: kwhInfo,
    idpel: idpel,
    notes: notes,
    transactionDate: transactionDate ?? this.transactionDate,
  );
}

/// 100% offline OCR service powered by Google ML Kit Text Recognition.
/// Reconstructs two-column banking & e-wallet receipts (ShopeePay, SeaBank,
/// BCA, myBCA, BRI, Mandiri, BNI, DANA, OVO, GoPay, PLN) by vertical row
/// position so labels stay paired with their values.
class ReceiptOcrService {
  const ReceiptOcrService();

  // Reuse a single TextRecognizer instance across scans so ML Kit does not
  // reload its TFLite models from disk on every screenshot.
  static TextRecognizer? _sharedRecognizer;

  static TextRecognizer _getRecognizer() {
    return _sharedRecognizer ??=
        TextRecognizer(script: TextRecognitionScript.latin);
  }

  static Future<void> disposeSharedRecognizer() async {
    final r = _sharedRecognizer;
    _sharedRecognizer = null;
    if (r != null) {
      await r.close();
    }
  }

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
    'Telkom',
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

  /// Stores the last 30 offline OCR scan logs in memory (zero extra storage
  /// permissions needed) so users can export a `.txt` log file from Settings
  /// when reporting misread bank/e-wallet screenshots.
  static final List<String> _recentScanLogs = [];

  static int get scanLogCount => _recentScanLogs.length;

  static void clearScanLogs() => _recentScanLogs.clear();

  static String exportScanLogsText() {
    if (_recentScanLogs.isEmpty) {
      return 'Belum ada log scan OCR yang tercatat di sesi ini.\n'
          'Silakan scan screenshot bukti transaksi terlebih dahulu, lalu simpan log lagi.';
    }
    final header = StringBuffer()
      ..writeln('PrintReceipt - Log Pembacaan OCR (v1.1)')
      ..writeln('Diekspor: ${DateTime.now().toIso8601String()}')
      ..writeln('Total Log: ${_recentScanLogs.length}')
      ..writeln('========================================')
      ..writeln();
    return '$header${_recentScanLogs.reversed.join('\n\n----------------------------------------\n\n')}';
  }

  static void _recordScanLog(ReceiptType type, ParsedReceiptData parsed) {
    final now = DateTime.now();
    final stamp =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
    final entry = StringBuffer()
      ..writeln('Waktu     : $stamp')
      ..writeln('Jenis     : ${type.label}')
      ..writeln('SumberApp : ${parsed.sourceApp.label}')
      ..writeln('BANK/LAY  : ${parsed.provider}')
      ..writeln('NAMA      : ${parsed.customerName}')
      ..writeln('TUJUAN/ID : ${parsed.accountNumber}')
      ..writeln('NOMINAL   : ${parsed.amount}')
      ..writeln('SN/REF    : ${parsed.referenceNumber}')
      ..writeln('TOKEN     : ${parsed.tokenCode}')
      ..writeln('PERIODE   : ${parsed.kwhInfo}')
      ..writeln('=== OCR RAW LINES ===')
      ..writeln(parsed.rawText)
      ..write('=====================');

    _recentScanLogs.add(entry.toString());
    if (_recentScanLogs.length > 30) {
      _recentScanLogs.removeAt(0);
    }
  }

  /// Runs offline OCR on an already-selected image file path.
  Future<ParsedReceiptData> parseImageFile(
    String path,
    ReceiptType type,
  ) async {
    final combinedText = await _recognizeTextFromFile(path);
    final parsed = parseText(combinedText, type);
    _recordScanLog(type, parsed);
    return parsed;
  }

  Future<String> _recognizeTextFromFile(String path) async {
    final preprocessedPath = await compute(_preprocessImageForOcr, path);
    final effectivePath = preprocessedPath ?? path;
    try {
      final inputImage = InputImage.fromFilePath(effectivePath);
      final recognizer = _getRecognizer();
      final recognized = await recognizer.processImage(inputImage);
      final orderedLines = _reconstructRows(recognized);
      final combinedText =
          orderedLines.isNotEmpty ? orderedLines.join('\n') : recognized.text;
      return combinedText;
    } finally {
      if (preprocessedPath != null) {
        try {
          await File(preprocessedPath).delete();
        } catch (_) {}
      }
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

  /// Identifies which bank/e-wallet app produced the screenshot using
  /// unique UI phrases ("fingerprints") rather than the destination bank name.
  OcrSourceApp detectSourceApp(String rawText) {
    final lower = rawText.toLowerCase();

    if (lower.contains('mitra') && lower.contains('bukalapak') ||
        lower.contains('partner bukalapak')) {
      return OcrSourceApp.mitraBukalapak;
    }
    if (lower.contains('pt fliptech lentera') ||
        RegExp(r'\bid\s*#\s*ft\d+').hasMatch(lower) ||
        lower.contains('transaksi berhasil diproses')) {
      return OcrSourceApp.flip;
    }
    if (lower.contains('no. ref blu') ||
        lower.contains('haloblu') ||
        lower.contains('bluvirtual card')) {
      return OcrSourceApp.bluBca;
    }
    if (lower.contains('m-transfer') ||
        (lower.contains('ke rekening tujuan') &&
            lower.contains('nominal transfer'))) {
      return OcrSourceApp.bcaMobile;
    }
    if (lower.contains('grup bca') ||
        lower.contains('transfer ke bca virtual account') ||
        lower.contains('transfer ke rekening bca') ||
        lower.contains('pembayaran qris berhasil')) {
      return OcrSourceApp.myBca;
    }
    if (lower.contains('ke nomer rekening') ||
        lower.contains('tabungan tandamata') ||
        lower.contains('atas nama rekening asal') ||
        lower.contains('no. resi/trace')) {
      return OcrSourceApp.bjbMobile;
    }
    if (lower.contains('jenis layanan') &&
        (lower.contains('nomor journal') ||
            lower.contains('rekening debet') ||
            lower.contains('batas maksimum'))) {
      return OcrSourceApp.bniMobile;
    }
    if (lower.contains('livin') ||
        (lower.contains('metode transfer') &&
            lower.contains('keterangan transaksi'))) {
      return OcrSourceApp.livinMandiri;
    }
    if (lower.contains('sumber dana') &&
        lower.contains('bank tujuan') &&
        lower.contains('nomor tujuan')) {
      return OcrSourceApp.brimo;
    }
    if (lower.contains('saldo shopeepay') ||
        lower.contains('order sn') ||
        lower.contains('transaksi sn') ||
        lower.contains('rincian transfer bank')) {
      return OcrSourceApp.shopeePay;
    }
    if (lower.contains('ditransfer ke') ||
        lower.contains('tabungan by jago') ||
        lower.contains('gobills') ||
        lower.contains('dikirim dari app gopay') ||
        lower.contains('id transaksi gojek')) {
      return OcrSourceApp.goPay;
    }
    if (lower.contains('ovo cash terpakai') ||
        lower.contains('visionet internasional') ||
        lower.contains('no. seri faktur')) {
      return OcrSourceApp.ovo;
    }
    if (lower.contains('dana id') ||
        lower.contains('dana balance') ||
        lower.contains('smartpay') ||
        lower.contains('need some help?')) {
      return OcrSourceApp.dana;
    }

    return OcrSourceApp.unknown;
  }

  /// Extracts structured fields by routing to the matching per-app/per-bank
  /// parser template, with the general parser as fallback.
  ParsedReceiptData parseText(String rawText, ReceiptType type) {
    final lines = rawText
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    final sourceApp = detectSourceApp(rawText);

    final parsed = switch (sourceApp) {
      OcrSourceApp.bniMobile => _parseBniMobile(lines, rawText, type),
      OcrSourceApp.flip => _parseFlip(lines, rawText, type),
      OcrSourceApp.bjbMobile => _parseBjbMobile(lines, rawText, type),
      OcrSourceApp.bluBca => _parseBluBca(lines, rawText, type),
      OcrSourceApp.myBca => _parseMyBca(lines, rawText, type),
      OcrSourceApp.bcaMobile => _parseBcaMobile(lines, rawText, type),
      OcrSourceApp.brimo => _parseBrimo(lines, rawText, type),
      OcrSourceApp.livinMandiri => _parseLivinMandiri(lines, rawText, type),
      OcrSourceApp.ovo => _parseOvo(lines, rawText, type),
      OcrSourceApp.mitraBukalapak => _parseMitraBukalapak(lines, rawText, type),
      OcrSourceApp.shopeePay ||
      OcrSourceApp.goPay ||
      OcrSourceApp.dana ||
      OcrSourceApp.unknown =>
        _parseGeneric(lines, rawText, type, sourceApp),
    };
    final txDate = _extractTransactionDate(lines, rawText);
    final refPair = _extractReferenceWithLabel(lines);
    final useExtractedRef = refPair.$1.isNotEmpty;
    return parsed.copyWith(
      transactionDate: txDate,
      referenceNumber: useExtractedRef ? refPair.$1 : parsed.referenceNumber,
      referenceLabel: useExtractedRef
          ? refPair.$2
          : (parsed.referenceNumber.isNotEmpty ? 'No Ref' : 'SN'),
    );
  }

  static int? _parseMonthName(String raw) {
    final m = raw.toLowerCase();
    if (m.startsWith('jan')) return 1;
    if (m.startsWith('feb')) return 2;
    if (m.startsWith('mar')) return 3;
    if (m.startsWith('apr')) return 4;
    if (m.startsWith('mei') || m.startsWith('may')) return 5;
    if (m.startsWith('jun')) return 6;
    if (m.startsWith('jul')) return 7;
    if (m.startsWith('agu') || m.startsWith('agt') || m.startsWith('aug')) {
      return 8;
    }
    if (m.startsWith('sep')) return 9;
    if (m.startsWith('okt') || m.startsWith('oct')) return 10;
    if (m.startsWith('nov')) return 11;
    if (m.startsWith('des') || m.startsWith('dec')) return 12;
    return null;
  }

  static (int, int, int)? _parseTimeParts(String raw) {
    final cleaned = raw.replaceAllMapped(
      RegExp(r'[Oo](?=\d)'),
      (_) => '0',
    );
    final m = RegExp(r'\b(\d{1,2}):(\d{2})(?::(\d{2}))?\b').firstMatch(cleaned);
    if (m == null) return null;
    final h = int.tryParse(m.group(1)!) ?? -1;
    final min = int.tryParse(m.group(2)!) ?? -1;
    final sec = m.group(3) != null ? (int.tryParse(m.group(3)!) ?? 0) : 0;
    if (h < 0 || h > 23 || min < 0 || min > 59 || sec < 0 || sec > 59) {
      return null;
    }
    return (h, min, sec);
  }

  static DateTime? _safeDate(
    int year,
    int month,
    int day, [
    int hour = 0,
    int minute = 0,
    int second = 0,
  ]) {
    if (year < 2015 || year > 2035) return null;
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    final dt = DateTime(year, month, day, hour, minute, second);
    if (dt.month != month || dt.day != day) return null;
    return dt;
  }

  /// Extracts transaction date & time from common Indonesian & English receipt
  /// formats across banks/e-wallets. Returns `null` if not confidently found.
  DateTime? _extractTransactionDate(List<String> lines, String rawText) {
    // 1. ISO style: "2021-01-16 08:34:48 WIB" (BRImo)
    final isoMatch = RegExp(
      r'\b(20\d{2})-(\d{2})-(\d{2})(?:\s+(\d{1,2}:\d{2}(?::\d{2})?))?',
    ).firstMatch(rawText);
    if (isoMatch != null) {
      final y = int.parse(isoMatch.group(1)!);
      final mo = int.parse(isoMatch.group(2)!);
      final d = int.parse(isoMatch.group(3)!);
      final t = isoMatch.group(4) != null
          ? _parseTimeParts(isoMatch.group(4)!)
          : null;
      final dt = _safeDate(y, mo, d, t?.$1 ?? 0, t?.$2 ?? 0, t?.$3 ?? 0);
      if (dt != null) return dt;
    }

    // 2. Named month with optional inline time on same line:
    //    "29 Des 2026, 09:27", "22 Des 2026 | O8:58:45 WIB", "18 Dec 2026 • 16:22",
    //    "01 August 2024 10:39:15 WIB"
    final namedMonthRegex = RegExp(
      r'\b(\d{1,2})\s+([A-Za-z]{3,9})\s+(20\d{2})(?:[,|•\-\s]+([Oo\d]{1,2}:\d{2}(?::\d{2})?))?',
      caseSensitive: false,
    );
    int? foundYear;
    int? foundMonth;
    int? foundDay;
    (int, int, int)? foundTime;

    for (final line in lines) {
      final m = namedMonthRegex.firstMatch(line);
      if (m != null) {
        final mo = _parseMonthName(m.group(2)!);
        final d = int.tryParse(m.group(1)!);
        final y = int.tryParse(m.group(3)!);
        if (mo != null && d != null && y != null) {
          foundYear = y;
          foundMonth = mo;
          foundDay = d;
          if (m.group(4) != null) {
            foundTime = _parseTimeParts(m.group(4)!);
          }
          break;
        }
      }
    }

    // 3. Numeric DD-MM-YYYY / DD/MM/YYYY (e.g. BNI "Tanggal Transaksi 01-03-2025")
    if (foundYear == null) {
      final dmyMatch = RegExp(
        r'\b(\d{2})[\/\-](\d{2})[\/\-](20\d{2})\b',
      ).firstMatch(rawText);
      if (dmyMatch != null) {
        foundDay = int.tryParse(dmyMatch.group(1)!);
        foundMonth = int.tryParse(dmyMatch.group(2)!);
        foundYear = int.tryParse(dmyMatch.group(3)!);
      }
    }

    // 4. Short BCA mobile format: "07/02 11:15:44"
    if (foundYear == null) {
      final shortMatch = RegExp(
        r'\b(\d{2})\/(\d{2})\s+(\d{1,2}:\d{2}(?::\d{2})?)\b',
      ).firstMatch(rawText);
      if (shortMatch != null) {
        foundDay = int.tryParse(shortMatch.group(1)!);
        foundMonth = int.tryParse(shortMatch.group(2)!);
        foundYear = DateTime.now().year;
        foundTime = _parseTimeParts(shortMatch.group(3)!);
      }
    }

    if (foundYear == null || foundMonth == null || foundDay == null) {
      return null;
    }

    // If date didn't include inline time, look for labeled "Waktu ..." or "HH:MM WIB".
    if (foundTime == null) {
      for (final line in lines) {
        if (RegExp(r'\b(?:waktu|jam|pukul)\b', caseSensitive: false)
            .hasMatch(line)) {
          final t = _parseTimeParts(line);
          if (t != null) {
            foundTime = t;
            break;
          }
        }
      }
    }
    if (foundTime == null) {
      final wibMatch = RegExp(
        r'\b([Oo\d]{1,2}:\d{2}(?::\d{2})?)\s*(?:WIB|WITA|WIT)\b',
        caseSensitive: false,
      ).firstMatch(rawText);
      if (wibMatch != null) {
        foundTime = _parseTimeParts(wibMatch.group(1)!);
      }
    }

    return _safeDate(
      foundYear,
      foundMonth,
      foundDay,
      foundTime?.$1 ?? 0,
      foundTime?.$2 ?? 0,
      foundTime?.$3 ?? 0,
    );
  }

  String _normalizeAccountToken(String raw) => raw
      .replaceAllMapped(
        RegExp(r'(?<=[\d\s\-])[Oo](?=\d)|(?<=\d)[Oo](?=\d|\s|$)'),
        (_) => '0',
      )
      .replaceAll(RegExp(r'\s+'), '');

  String _firstLabelValue(List<String> lines, RegExp pattern) {
    for (final line in lines) {
      final m = pattern.firstMatch(line);
      if (m != null) {
        final v = (m.group(1) ?? '').trim();
        if (v.isNotEmpty) return v;
      }
    }
    return '';
  }

  ParsedReceiptData _parseBniMobile(
    List<String> lines,
    String rawText,
    ReceiptType type,
  ) {
    final fallback = _parseGeneric(lines, rawText, type, OcrSourceApp.bniMobile);
    final service = _firstLabelValue(
      lines,
      RegExp(r'^jenis\s*layanan\s*[:\-]?\s*(.+)$', caseSensitive: false),
    );
    final name = _cleanName(
      _firstLabelValue(
        lines,
        RegExp(r'^nama\s*[:\-]?\s*(.+)$', caseSensitive: false),
      ),
    );
    final ref = _firstLabelValue(
      lines,
      RegExp(r'^nomor\s*referensi\s*[:\-]?\s*([A-Za-z0-9\-]{6,48})',
          caseSensitive: false),
    );
    final phone =
        RegExp(r'\b(08\d{8,11})\b').firstMatch(lines.join(' '))?.group(1) ?? '';

    return ParsedReceiptData(
      rawText: rawText,
      sourceApp: OcrSourceApp.bniMobile,
      provider: service.isNotEmpty ? service : fallback.provider,
      customerName: name.isNotEmpty ? name : fallback.customerName,
      accountNumber: phone.isNotEmpty ? phone : fallback.accountNumber,
      amount: fallback.amount,
      referenceNumber: ref.isNotEmpty ? ref : fallback.referenceNumber,
      tokenCode: fallback.tokenCode,
      kwhInfo: fallback.kwhInfo,
    );
  }

  ParsedReceiptData _parseFlip(
    List<String> lines,
    String rawText,
    ReceiptType type,
  ) {
    final fallback = _parseGeneric(lines, rawText, type, OcrSourceApp.flip);
    final provider = _firstLabelValue(
      lines,
      RegExp(r'^bank\s*penerima\s*[:\-]?\s*(.+)$', caseSensitive: false),
    );
    final name = _cleanName(
      _firstLabelValue(
        lines,
        RegExp(r'^penerima\s*[:\-]?\s*(.+)$', caseSensitive: false),
      ),
    );
    final account = _normalizeAccountToken(
      _firstLabelValue(
        lines,
        RegExp(r'^nomor\s*rekening\s*[:\-]?\s*([\d\s\-*•]{6,26})',
            caseSensitive: false),
      ),
    );
    final flipId = RegExp(r'\bID\s*#\s*([A-Z0-9]{6,24})\b', caseSensitive: false)
            .firstMatch(rawText)
            ?.group(1) ??
        '';

    return ParsedReceiptData(
      rawText: rawText,
      sourceApp: OcrSourceApp.flip,
      provider: provider.isNotEmpty ? provider : fallback.provider,
      customerName: name.isNotEmpty ? name : fallback.customerName,
      accountNumber: account.isNotEmpty ? account : fallback.accountNumber,
      amount: fallback.amount,
      referenceNumber: flipId.isNotEmpty ? flipId : fallback.referenceNumber,
      tokenCode: fallback.tokenCode,
      kwhInfo: fallback.kwhInfo,
    );
  }

  ParsedReceiptData _parseBjbMobile(
    List<String> lines,
    String rawText,
    ReceiptType type,
  ) {
    final fallback = _parseGeneric(lines, rawText, type, OcrSourceApp.bjbMobile);
    final account = _normalizeAccountToken(
      _firstLabelValue(
        lines,
        RegExp(r'^ke\s*nom[oe]r\s*rekening\s*[:\-]?\s*([\d\s\-*•]{6,26})',
            caseSensitive: false),
      ),
    );
    final name = _cleanName(
      _firstLabelValue(
        lines,
        RegExp(r'^nama\s*penerima\s*[:\-]?\s*(.+)$', caseSensitive: false),
      ),
    );
    return ParsedReceiptData(
      rawText: rawText,
      sourceApp: OcrSourceApp.bjbMobile,
      provider: fallback.provider,
      customerName: name.isNotEmpty ? name : fallback.customerName,
      accountNumber: account.isNotEmpty ? account : fallback.accountNumber,
      amount: fallback.amount,
      referenceNumber: fallback.referenceNumber,
      tokenCode: fallback.tokenCode,
      kwhInfo: fallback.kwhInfo,
    );
  }

  ParsedReceiptData _parseBluBca(
    List<String> lines,
    String rawText,
    ReceiptType type,
  ) {
    final fallback = _parseGeneric(lines, rawText, type, OcrSourceApp.bluBca);
    final refBlu = RegExp(
      r'no\.?\s*ref\s*blu\s*[:\-]?\s*([\d\s]{8,28})',
      caseSensitive: false,
    ).firstMatch(rawText)?.group(1)?.replaceAll(RegExp(r'\s+'), '');

    return ParsedReceiptData(
      rawText: rawText,
      sourceApp: OcrSourceApp.bluBca,
      provider: fallback.provider,
      customerName: fallback.customerName,
      accountNumber: fallback.accountNumber,
      amount: fallback.amount,
      referenceNumber:
          (refBlu != null && refBlu.isNotEmpty) ? refBlu : fallback.referenceNumber,
      tokenCode: fallback.tokenCode,
      kwhInfo: fallback.kwhInfo,
    );
  }

  ParsedReceiptData _parseMyBca(
    List<String> lines,
    String rawText,
    ReceiptType type,
  ) {
    return _parseGeneric(lines, rawText, type, OcrSourceApp.myBca);
  }

  ParsedReceiptData _parseBcaMobile(
    List<String> lines,
    String rawText,
    ReceiptType type,
  ) {
    final fallback =
        _parseGeneric(lines, rawText, type, OcrSourceApp.bcaMobile);
    String name = '';
    String bankLine = '';
    String account = '';
    for (int i = 0; i < lines.length; i++) {
      if (RegExp(r'^ke\s*rekening\s*tujuan$', caseSensitive: false)
          .hasMatch(lines[i])) {
        if (i + 1 < lines.length) name = _cleanName(lines[i + 1]);
        if (i + 2 < lines.length) bankLine = lines[i + 2].trim();
        if (i + 3 < lines.length) {
          final cand = _normalizeAccountToken(lines[i + 3]);
          if (RegExp(r'^\d{6,20}$').hasMatch(cand)) account = cand;
        }
        break;
      }
    }
    final bankUpper = bankLine.toUpperCase();
    String provider = fallback.provider;
    if (bankUpper.contains('BLU')) {
      provider = 'Blu';
    } else if (bankLine.isNotEmpty) {
      for (final p in _transferProviders) {
        if (bankUpper.contains(p.toUpperCase())) {
          provider = p;
          break;
        }
      }
    }
    final ref = _firstLabelValue(
      lines,
      RegExp(r'^no\.?\s*ref\s*[:\-]?\s*([A-Za-z0-9\-]{6,48})',
          caseSensitive: false),
    );
    return ParsedReceiptData(
      rawText: rawText,
      sourceApp: OcrSourceApp.bcaMobile,
      provider: provider,
      customerName: name.isNotEmpty ? name : fallback.customerName,
      accountNumber: account.isNotEmpty ? account : fallback.accountNumber,
      amount: fallback.amount,
      referenceNumber: ref.isNotEmpty ? ref : fallback.referenceNumber,
      tokenCode: fallback.tokenCode,
      kwhInfo: fallback.kwhInfo,
    );
  }

  ParsedReceiptData _parseBrimo(
    List<String> lines,
    String rawText,
    ReceiptType type,
  ) {
    final fallback = _parseGeneric(lines, rawText, type, OcrSourceApp.brimo);
    final name = _cleanName(
      _firstLabelValue(
        lines,
        RegExp(r'^nama\s*tujuan\s*[:\-]?\s*(.+)$', caseSensitive: false),
      ),
    );
    final account = _normalizeAccountToken(
      _firstLabelValue(
        lines,
        RegExp(r'^nomor\s*tujuan\s*[:\-]?\s*([\d\s\-*•]{6,26})',
            caseSensitive: false),
      ),
    );
    return ParsedReceiptData(
      rawText: rawText,
      sourceApp: OcrSourceApp.brimo,
      provider: fallback.provider,
      customerName: name.isNotEmpty ? name : fallback.customerName,
      accountNumber: account.isNotEmpty ? account : fallback.accountNumber,
      amount: fallback.amount,
      referenceNumber: fallback.referenceNumber,
      tokenCode: fallback.tokenCode,
      kwhInfo: fallback.kwhInfo,
    );
  }

  ParsedReceiptData _parseLivinMandiri(
    List<String> lines,
    String rawText,
    ReceiptType type,
  ) {
    final fallback =
        _parseGeneric(lines, rawText, type, OcrSourceApp.livinMandiri);
    String name = '';
    String provider = fallback.provider;
    String account = '';
    for (int i = 0; i < lines.length; i++) {
      if (RegExp(r'^penerima$', caseSensitive: false).hasMatch(lines[i])) {
        if (i + 1 < lines.length) name = _cleanName(lines[i + 1]);
        if (i + 2 < lines.length) {
          final bankLine = lines[i + 2];
          final bankUpper = bankLine.toUpperCase();
          for (final p in _transferProviders) {
            if (bankUpper.contains(p.toUpperCase())) {
              provider = p;
              break;
            }
          }
          final accMatch = RegExp(r'([\d][\d\s\-]{5,24})').firstMatch(
            _normalizeAccountToken(bankLine),
          );
          if (accMatch != null) account = accMatch.group(1)!.trim();
        }
        break;
      }
    }
    String ref = '';
    for (int i = 0; i < lines.length; i++) {
      if (RegExp(r'no\.?\s*ref\.?\s*$', caseSensitive: false)
              .hasMatch(lines[i]) &&
          i + 1 < lines.length) {
        final cand = lines[i + 1].replaceAll(RegExp(r'\s+'), '');
        if (RegExp(r'^[A-Za-z0-9]{10,32}$').hasMatch(cand) &&
            RegExp(r'\d').hasMatch(cand)) {
          ref = cand;
          break;
        }
      }
    }
    return ParsedReceiptData(
      rawText: rawText,
      sourceApp: OcrSourceApp.livinMandiri,
      provider: provider,
      customerName: name.isNotEmpty ? name : fallback.customerName,
      accountNumber: account.isNotEmpty ? account : fallback.accountNumber,
      amount: fallback.amount,
      referenceNumber: ref.isNotEmpty ? ref : fallback.referenceNumber,
      tokenCode: fallback.tokenCode,
      kwhInfo: fallback.kwhInfo,
    );
  }

  ParsedReceiptData _parseOvo(
    List<String> lines,
    String rawText,
    ReceiptType type,
  ) {
    final fallback = _parseGeneric(lines, rawText, type, OcrSourceApp.ovo);
    String name = '';
    for (int i = 0; i < lines.length; i++) {
      if (RegExp(r'^nominal\s*transfer\b', caseSensitive: false)
              .hasMatch(lines[i]) &&
          i > 0) {
        final prev = _cleanName(lines[i - 1]);
        if (prev.length >= 2 &&
            prev.toUpperCase() != 'OVO' &&
            !_looksLikeNumberOnly(prev) &&
            !RegExp(r'^(?:transaksi|rp|idr|pesan|detail|no\.?\s*ref)',
                    caseSensitive: false)
                .hasMatch(prev)) {
          name = prev;
          break;
        }
      }
    }
    String ref = '';
    for (int i = 0; i < lines.length; i++) {
      if (RegExp(r'^no\.?\s*seri\s*faktur\s*:?\s*$', caseSensitive: false)
              .hasMatch(lines[i]) &&
          i + 1 < lines.length) {
        final cand = lines[i + 1].trim();
        if (cand.length >= 8 && RegExp(r'\d').hasMatch(cand)) {
          ref = cand;
          break;
        }
      }
    }
    return ParsedReceiptData(
      rawText: rawText,
      sourceApp: OcrSourceApp.ovo,
      provider: 'OVO',
      customerName: name.isNotEmpty ? name : fallback.customerName,
      accountNumber: fallback.accountNumber,
      amount: fallback.amount,
      referenceNumber: ref.isNotEmpty ? ref : fallback.referenceNumber,
      tokenCode: fallback.tokenCode,
      kwhInfo: fallback.kwhInfo,
    );
  }

  ParsedReceiptData _parseMitraBukalapak(
    List<String> lines,
    String rawText,
    ReceiptType type,
  ) {
    final fallback =
        _parseGeneric(lines, rawText, type, OcrSourceApp.mitraBukalapak);
    final name = _cleanName(
      _firstLabelValue(
        lines,
        RegExp(r'^nama(?:\s*lengkap)?\s*[:\-]?\s*(.+)$', caseSensitive: false),
      ),
    );
    final phone = _normalizeAccountToken(
      _firstLabelValue(
        lines,
        RegExp(r'^(?:nomor\s*telepon|nomor\s*va(?:\s*kk)?|idpel)\s*[:\-]?\s*([\d\s\-]{6,24})',
            caseSensitive: false),
      ),
    );
    return ParsedReceiptData(
      rawText: rawText,
      sourceApp: OcrSourceApp.mitraBukalapak,
      provider: fallback.provider,
      customerName: name.isNotEmpty ? name : fallback.customerName,
      accountNumber: phone.isNotEmpty ? phone : fallback.accountNumber,
      amount: fallback.amount,
      referenceNumber: fallback.referenceNumber,
      tokenCode: fallback.tokenCode,
      kwhInfo: fallback.kwhInfo,
    );
  }

  ParsedReceiptData _parseGeneric(
    List<String> lines,
    String rawText,
    ReceiptType type,
    OcrSourceApp sourceApp,
  ) {
    final destLines = _extractDestinationLines(lines);
    final provider = _detectProvider(lines, destLines, rawText, type);
    final amount = _extractAmount(lines, rawText);
    final reference = _extractReference(lines);
    final customerName = _extractCustomerName(lines, destLines);
    final accountNumber = type == ReceiptType.tokenListrik
        ? _extractMeterOrAccountNumber(lines, destLines, type)
        : _extractAccountNumber(lines, destLines, type);
    final idpel =
        type == ReceiptType.tokenListrik ? _extractIdpel(lines) : '';
    final tokenCode =
        type == ReceiptType.tokenListrik ? _extractTokenCode(rawText) : '';
    final kwhInfo = type == ReceiptType.tokenListrik
        ? _extractKwhInfo(rawText)
        : (type == ReceiptType.tagihan ? _extractBillPeriod(rawText) : '');

    return ParsedReceiptData(
      rawText: rawText,
      sourceApp: sourceApp,
      provider: provider,
      customerName: customerName,
      accountNumber: accountNumber,
      amount: amount,
      referenceNumber: reference,
      tokenCode: tokenCode,
      kwhInfo: kwhInfo,
      idpel: idpel,
    );
  }

  /// Isolates the recipient/destination block (e.g. `Kirim Ke` + next 2 lines)
  /// so source bank/wallet watermarks never hijack recipient bank detection.
  List<String> _extractDestinationLines(List<String> lines) {
    // High-priority phrases allowed anywhere on the line (survives diagonal
    // watermarks like "Pay Kirim Ke ASEP RONAL PRAYOGA" or "S Kirim Ke ...").
    final priorityRegex = RegExp(
      r'(?:kirim\s*ke|bayar\s*ke|pembayaran\s*ke|transfer\s*ke|ditransfer\s*ke|payment\s*to|receiver\s*detail|tujuan\s*transfer|tujuan\s*transaksi|rekening\s*tujuan|bank\s*tujuan)\s*[:\-]?\s*(.*)$',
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
        r'^(?:waktu|tanggal|sumber|jumlah|total|nominal|rincian|order\s*sn|(?:no\.?|nomor)\s*ref(?:erensi)?|nomor\s*journal|deskripsi|catatan|biaya|pengakuisisi|acquirer|rrn|lokasi\s*merchant|merchant\s*pan|terminal\s*id|customer\s*pan)\b',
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
    //    Check exact final payment labels first (so "Total Pembayaran" beats
    //    "Total Tagihan" on ShopeePay bill receipts with vouchers).
    final topPriorityAmount = RegExp(
      r'(?:total\s*pembayaran|total\s*payment|total\s*dibayar|total\s*bayar)\D{0,16}(?:IDR|Rp\.?)?\s*([\d.,]{4,20})',
      caseSensitive: false,
    );
    for (final line in lines) {
      if (ignoredAmountLine.hasMatch(line)) continue;
      final match = topPriorityAmount.firstMatch(line);
      if (match != null) {
        final parsed = _normalizeCurrency(match.group(1) ?? '');
        if (parsed >= 1000 && parsed < 500000000) return parsed;
      }
    }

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

  String _extractReference(List<String> lines) =>
      _extractReferenceWithLabel(lines).$1;

  /// Extracts reference/SN with its matching receipt label:
  /// 1. PRIORITY 1 -> `No Ref` (`No. Referensi`, `Nomor Referensi`, `No. Ref`,
  ///    `No. Ref blu`, `ID #FT...`, `ID Referensi`, `No. Pesanan`, `No. Seri Faktur`).
  /// 2. PRIORITY 2 -> `SN` (`Order SN`, `Transaksi SN`, `External Serial Number`,
  ///    `Serial Number`, `SN`).
  /// 3. PRIORITY 3 -> `No Ref` (`RRN`, `Journal`, `ID Transaksi`, `Transaction ID`, etc.).
  (String, String) _extractReferenceWithLabel(List<String> lines) {
    String cleanRef(String raw) => raw
        .replaceAll(RegExp(r'\s*SALIN\s*$', caseSensitive: false), '')
        .replaceAll(RegExp(r'\.+$'), '')
        .replaceAll(RegExp(r'[\s\[\]|•]+$'), '')
        .trim();

    bool isSnContinuation(String rawLine) {
      final trimmed = rawLine.trim();
      // Wrapped SN continuation lines are single continuous tokens with NO spaces
      // (never labeled lines like "Nomor Journal 998576").
      if (trimmed.contains(RegExp(r'\s'))) return false;
      final compact = trimmed.replaceAll(RegExp(r'[\[\]|•]+$'), '');
      if (compact.length < 5 || compact.length > 28) return false;
      if (!RegExp(r'^[A-Za-z0-9\-]+$').hasMatch(compact)) return false;
      // Must contain at least one digit so plain words (e.g. "Download") never append.
      if (!RegExp(r'\d').hasMatch(compact)) return false;
      return !RegExp(
        r'^(?:download|aplikasi|shopee|berhasil|selesai|waktu|tanggal|status|sumber|jumlah|total|nominal|rincian|gratis|biaya|admin|referensi|deskripsi|catatan|no\.?ref|nomor|journal|npwp)',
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

    // 1. PRIORITY 1 -> `No Ref`: Flip `ID #FT...`, Blu `No. Ref blu`,
    //    `No. Referensi`, `Nomor Referensi`, `No. Ref`, `ID Referensi`, `No. Pesanan`.
    final flipIdMatch = RegExp(
      r'\bID\s*#\s*([A-Z0-9]{6,24})\b',
      caseSensitive: false,
    ).firstMatch(lines.join('\n'));
    if (flipIdMatch != null) {
      final candidate = cleanRef(flipIdMatch.group(1)!);
      if (isValidRefToken(candidate)) return (candidate, 'No Ref');
    }

    final refBluMatch = RegExp(
      r'no\.?\s*ref\s*blu\s*[:\-]?\s*([\d\s]{8,28})',
      caseSensitive: false,
    ).firstMatch(lines.join('\n'));
    if (refBluMatch != null) {
      final compact = refBluMatch.group(1)!.replaceAll(RegExp(r'\s+'), '');
      if (isValidRefToken(compact)) return (compact, 'No Ref');
    }

    for (int i = 0; i < lines.length; i++) {
      if (RegExp(r'^no\.?\s*seri\s*faktur\s*:?\s*$', caseSensitive: false)
              .hasMatch(lines[i]) &&
          i + 1 < lines.length) {
        final cand = cleanRef(lines[i + 1]);
        if (isValidRefToken(cand)) return (cand, 'No Ref');
      }
    }

    final refPrimaryPattern = RegExp(
      r'(?:no\.?\s*ref(?:erensi)?(?:\s*/\s*journal)?|nomor\s*referensi|id\s*referensi|ref(?:erensi)?\s*id|no\.?\s*pesanan)\s*[:\-]?\s*([A-Za-z0-9\-]{6,48})',
      caseSensitive: false,
    );
    for (int i = 0; i < lines.length; i++) {
      final match = refPrimaryPattern.firstMatch(lines[i]);
      if (match != null) {
        final base = cleanRef(match.group(1) ?? '');
        final stitched = stitchContinuation(base, i + 1);
        if (isValidRefToken(stitched)) return (stitched, 'No Ref');
      }
      if (RegExp(
            r'^(no\.?\s*ref(?:erensi)?|nomor\s*referensi|referensi)$',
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
          return (stitchContinuation(parts.join(), i + 2), 'No Ref');
        }
      }
    }

    // 2. PRIORITY 2 -> `SN`: only when no Nomor Referensi was found!
    final snPattern = RegExp(
      r'(?:order\s*sn|transaksi\s*sn|external\s*serial\s*number|serial\s*number|\bsn\b)\s*[:\-]?\s*([A-Za-z0-9\-]{6,48})',
      caseSensitive: false,
    );
    for (int i = 0; i < lines.length; i++) {
      final match = snPattern.firstMatch(lines[i]);
      if (match != null) {
        final base = cleanRef(match.group(1) ?? '');
        final stitched = stitchContinuation(base, i + 1);
        if (isValidRefToken(stitched)) return (stitched, 'SN');
      }
      if (RegExp(
            r'^(order\s*sn|transaksi\s*sn|external\s*serial\s*number|serial\s*number|sn)$',
            caseSensitive: false,
          ).hasMatch(lines[i])) {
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
          return (stitchContinuation(parts.join(), i + 2), 'SN');
        }
      }
    }

    // 3. PRIORITY 3 -> `No Ref`: fallback IDs (`RRN`, `Journal`, `ID Transaksi`, etc.).
    final refFallbackPattern = RegExp(
      r'(?:partner\s*receipt\s*id|kode\s*ref|journal|rrn(?:\s*qris)?|order\s*id|id\s*transaksi|transaction\s*id|no\.?\s*transaksi|ref)\s*[:\-]?\s*([A-Za-z0-9\-]{6,48})',
      caseSensitive: false,
    );
    for (int i = 0; i < lines.length; i++) {
      final match = refFallbackPattern.firstMatch(lines[i]);
      if (match != null) {
        final base = cleanRef(match.group(1) ?? '');
        if (isValidRefToken(base)) return (stitchContinuation(base, i + 1), 'No Ref');
      }
      if (RegExp(
            r'^(id\s*transaksi|no\.?\s*transaksi|ref)$',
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
          return (stitchContinuation(parts.join(), i + 2), 'No Ref');
        }
      }
    }
    return ('', 'SN');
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
    // (e.g. "bank bjb ", "hank bib ", "BUBRI ", "BBBRI ", "ncA ", "Name ", "Nama ", "KBRI ", "BRI ", "S ")
    s = s.replaceAll(
      RegExp(
        r'^(?:nama\s*tujuan|nama\s*penerima|name|nama|[bh]ank\s+[a-z0-9]{2,6}|k?b{0,2}[ru]?bri|[bn]ca|bni|bsi|s|o)\s*[:\-]?\s+',
        caseSensitive: false,
      ),
      '',
    );
    // Strip leading garbled bank-logo OCR tokens containing non-ASCII chars
    // (e.g. "wấn NIRWAN NURJAMAN" from ShopeePay BJB logo icon).
    s = s.replaceAll(RegExp(r'^\S*[^\x00-\x7F]\S*\s+'), '');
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
    // Normalize OCR O->0 confusion before counting digits (e.g. "BCA -1570 347O 35", "692 - O01 - 5369")
    final normalizedDigits = s
        .replaceAllMapped(
          RegExp(r'(?<=[\d\s\-])[Oo](?=\d)|(?<=\d)[Oo](?=\d|\s|$)'),
          (_) => '0',
        )
        .replaceAll(RegExp(r'[\s\-]'), '');
    final hasDigits = RegExp(r'\d{6,}|[*•]{3,}\d{3,}|\d{3,}[*•]{3,}').hasMatch(
      normalizedDigits,
    );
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
        final isProviderOnly = _transferProviders.any(
          (p) => p.toUpperCase() == cleaned.toUpperCase(),
        );
        if (isProviderOnly) {
          if (nameParts.isNotEmpty) break;
          continue;
        }
        final normalizedForNumCheck = cleaned.replaceAllMapped(
          RegExp(r'(?<=[\d\s\-])[Oo](?=\d)|(?<=\d)[Oo](?=\d|\s|$)'),
          (_) => '0',
        );
        if (_looksLikeNumberOnly(normalizedForNumCheck) ||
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
      r'^(?:kirim\s*ke|bayar\s*ke|transfer\s*ke|ditransfer\s*ke|payment\s*to|merchant\s*name|nama\s*penerima|penerima|nama\s*pelanggan|nama\s*lengkap|pelanggan|kepada|nama\s*tujuan|ke\s*rekening|ke|nama|name)\s*[:\-]?\s*(.*)$',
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
        RegExp(r'(?<=[\d\s\-])[Oo](?=\d)|(?<=\d)[Oo](?=\d|\s|$)'),
        (_) => '0',
      );
      final match = RegExp(r'([\d*•][\d\s\-*•]{5,26}[\d*])').firstMatch(normalized);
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
      r'(?:ke\s*nom[oe]r\s*rekening|no\.?\s*rekening(?:\s*tujuan)?|rekening\s*tujuan|tujuan\s*rekening|rek\.?\s*tujuan|ke\s*rekening|bank\s*account|dana\s*account|nomor\s*hp\s*/\s*tujuan|no\.?\s*tujuan|nomor\s*tujuan|nomor\s*telepon|no\.?\s*telepon|tujuan|id\s*pel(?:anggan)?|no\.?\s*meter|nomor\s*meter|idpel|no\.?\s*tagihan|nomor\s*va(?:\s*kk)?|no\.?\s*(?:[a-z]{2,10}\s+)?virtual\s*account|virtual\s*account)\s*[:\-]?\s*(?:[A-Za-z]+\s*)?([\d•*\s\-]{4,28})',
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

  String _extractIdpel(List<String> lines) {
    final regex = RegExp(
      r'(?:id\s*pel(?:anggan)?|idpel)\s*[:\-]?\s*(\d{8,16})',
      caseSensitive: false,
    );
    for (int i = 0; i < lines.length; i++) {
      final m = regex.firstMatch(lines[i]);
      if (m != null) return m.group(1)!.trim();
      if (RegExp(r'^(?:id\s*pel(?:anggan)?|idpel)\s*[:\-]?$', caseSensitive: false)
              .hasMatch(lines[i].trim()) &&
          i + 1 < lines.length) {
        final next = lines[i + 1].replaceAll(RegExp(r'[^0-9]'), '');
        if (next.length >= 8 && next.length <= 16) return next;
      }
    }
    return '';
  }

  String _extractMeterOrAccountNumber(
    List<String> lines,
    List<String> destLines,
    ReceiptType type,
  ) {
    final meterRegex = RegExp(
      r'(?:no\.?\s*meter|nomor\s*meter)\s*[:\-]?\s*(\d{8,16})',
      caseSensitive: false,
    );
    for (int i = 0; i < lines.length; i++) {
      final m = meterRegex.firstMatch(lines[i]);
      if (m != null) return m.group(1)!.trim();
      if (RegExp(r'^(?:no\.?\s*meter|nomor\s*meter)\s*[:\-]?$', caseSensitive: false)
              .hasMatch(lines[i].trim()) &&
          i + 1 < lines.length) {
        final next = lines[i + 1].replaceAll(RegExp(r'[^0-9]'), '');
        if (next.length >= 8 && next.length <= 16) return next;
      }
    }
    return _extractAccountNumber(lines, destLines, type);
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
      ?kwhText,
    ];
    return parts.join(' • ');
  }

  String _extractBillPeriod(String rawText) {
    // 1. Compact BL/TH style (e.g. "BL/TH DES26", "Bulan/Tahun JAN 2026").
    final blth = RegExp(
      r'(?:bl\s*/\s*th|bulan\s*/\s*tahun)\s*[:\-]?\s*([A-Z]{3}\s*\d{2,4})',
      caseSensitive: false,
    ).firstMatch(rawText);
    if (blth != null) {
      return blth.group(1)!.replaceAll(RegExp(r'\s+'), '').toUpperCase();
    }

    // 2. General Periode label (BPJS, PDAM, internet, etc.):
    //    - "Periode: 1 Bulan" / "Periode 2 Bln"
    //    - "Periode: Desember 2026" / "Periode Okt 2026"
    //    - "Periode: 12/2026" / "Periode 2026-12"
    final periode = RegExp(
      r'(?:periode(?:\s*(?:tagihan|pembayaran|bayar))?|bayar\s*sampai)\s*[:\-]?\s*(\d{1,2}\s*(?:bulan|bln)\b|\d{1,2}\s+(?:jan|feb|mar|apr|mei|may|jun|jul|agu|agt|aug|sep|okt|oct|nov|des|dec)[a-z]*\s*\d{2,4}|(?:jan|feb|mar|apr|mei|may|jun|jul|agu|agt|aug|sep|okt|oct|nov|des|dec)[a-z]*\s*\d{2,4}|\d{1,2}\s*[\/\-]\s*\d{2,4}|\d{4}\s*[\/\-]\s*\d{1,2})',
      caseSensitive: false,
    ).firstMatch(rawText);
    if (periode != null) {
      return periode.group(1)!.replaceAll(RegExp(r'\s+'), ' ').trim().toUpperCase();
    }

    return '';
  }

  bool _looksLikeNumberOnly(String s) {
    final stripped = s.replaceAll(RegExp(r'[\d\s\-.,/*:]'), '');
    return stripped.isEmpty;
  }
}
