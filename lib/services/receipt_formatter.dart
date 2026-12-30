import 'dart:math';

import 'package:flutter/services.dart';

import '../models/receipt_record.dart';

/// Pure Dart offline formatting helpers (Rupiah, Indonesian dates,
/// 20-digit PLN token grouping, and exact 58mm/80mm ESC/POS layout).
class ReceiptFormatter {
  static const int cols58mm = 32;
  static const int cols80mm = 48;

  static int columnsForPaper(int paperWidthMm) =>
      paperWidthMm >= 80 ? cols80mm : cols58mm;

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  static String formatDigits(int value) {
    final isNegative = value < 0;
    final digits = value.abs().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      final posFromEnd = digits.length - i;
      buffer.write(digits[i]);
      if (posFromEnd > 1 && posFromEnd % 3 == 1) {
        buffer.write('.');
      }
    }
    return '${isNegative ? '-' : ''}$buffer';
  }

  static String rupiah(int value, {bool withSpace = true}) {
    final prefix = withSpace ? 'Rp. ' : 'Rp.';
    return '$prefix${formatDigits(value)}';
  }

  static int parseDigits(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleaned.isEmpty) return 0;
    return int.tryParse(cleaned) ?? 0;
  }

  static final Random _rng = Random.secure();
  static const _idAlphabet = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';

  /// Generates a short, readable, cryptographically random transaction ID
  /// (e.g. `TRF-7K4M9P`) using unambiguous characters (no 0/O or 1/I) and
  /// guarantees it does not collide with any ID in [existingIds].
  static String generateReceiptId(
    ReceiptType type, {
    Iterable<String> existingIds = const [],
  }) {
    final prefix = switch (type) {
      ReceiptType.transfer => 'TRF',
      ReceiptType.penjualan => 'PJ',
      ReceiptType.tokenListrik => 'PLN',
      ReceiptType.tagihan => 'TAG',
    };
    final used = existingIds.map((e) => e.toUpperCase()).toSet();
    for (int attempt = 0; attempt < 100; attempt++) {
      final code = List.generate(
        6,
        (_) => _idAlphabet[_rng.nextInt(_idAlphabet.length)],
      ).join();
      final candidate = '$prefix-$code';
      if (!used.contains(candidate.toUpperCase())) return candidate;
    }
    // Ultra-rare fallback: extend length to 8 chars for extra entropy.
    final code = List.generate(
      8,
      (_) => _idAlphabet[_rng.nextInt(_idAlphabet.length)],
    ).join();
    return '$prefix-$code';
  }

  static String formatTokenCode(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    final buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && i % 4 == 0) buffer.write(' ');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  static String dateShort(DateTime dt) {
    final day = dt.day.toString().padLeft(2, '0');
    final month = _months[dt.month - 1];
    return '$day $month ${dt.year}';
  }

  static String dateTimeShort(DateTime dt) {
    final day = dt.day.toString().padLeft(2, '0');
    final month = _months[dt.month - 1];
    final hour = dt.hour.toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$day $month • $hour:$minute';
  }

  static String dateTimeFull(DateTime dt) {
    final day = dt.day.toString().padLeft(2, '0');
    final month = dt.month.toString().padLeft(2, '0');
    final year = dt.year;
    final hour = dt.hour.toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$day/$month/$year $hour:$minute';
  }

  /// Word-wraps long text strictly within [width] columns so 58mm & 80mm
  /// receipts never clip or spill onto unintended lines.
  static List<String> _wrapText(String text, int width) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return const [];

    final lines = <String>[];
    for (final paragraph in trimmed.split('\n')) {
      final words = paragraph.trim().split(RegExp(r'\s+'));
      if (words.isEmpty || (words.length == 1 && words.first.isEmpty)) {
        continue;
      }

      var current = '';
      for (final word in words) {
        if (word.length > width) {
          if (current.isNotEmpty) {
            lines.add(current);
            current = '';
          }
          for (int i = 0; i < word.length; i += width) {
            final end = (i + width > word.length) ? word.length : i + width;
            lines.add(word.substring(i, end));
          }
        } else if (current.isEmpty) {
          current = word;
        } else if (current.length + 1 + word.length <= width) {
          current = '$current $word';
        } else {
          lines.add(current);
          current = word;
        }
      }
      if (current.isNotEmpty) lines.add(current);
    }
    return lines;
  }

  static String _centerLine(String text, int width) {
    if (text.length >= width) return text;
    final pad = (width - text.length) ~/ 2;
    return '${' ' * pad}$text';
  }

  static String _pairLine(String left, String right, int width) {
    final maxLeft = (width - right.length - 1).clamp(1, width);
    final safeLeft = left.length > maxLeft ? left.substring(0, maxLeft) : left;
    final space = (width - safeLeft.length - right.length).clamp(1, width);
    return '$safeLeft${' ' * space}$right';
  }

  /// Generates exact monospace thermal receipt text matching ReceiptPreviewScreen
  /// 1-to-1 for both 58mm (32 cols) and 80mm (48 cols) ESC/POS Font A printers.
  static String buildThermalText(ReceiptRecord record, CounterSettings settings) {
    final width = columnsForPaper(settings.paperWidthMm);
    final line = '-' * width;
    final out = StringBuffer();

    void writeCenteredWrapped(String text) {
      for (final wrapped in _wrapText(text, width)) {
        out.writeln(_centerLine(wrapped, width));
      }
    }

    void writeLeftWrapped(String text) {
      for (final wrapped in _wrapText(text, width)) {
        out.writeln(wrapped);
      }
    }

    void writeColonRow(String label, String value) {
      const labelWidth = 8;
      final prefix = '${label.padRight(labelWidth)}: ';
      final available = (width - prefix.length).clamp(8, width);
      final wrapped = _wrapText(value, available);
      if (wrapped.isEmpty) return;
      out.writeln('$prefix${wrapped.first}');
      final indent = ' ' * prefix.length;
      for (int i = 1; i < wrapped.length; i++) {
        out.writeln('$indent${wrapped[i]}');
      }
    }

    // Store header (centered, matching preview)
    if (settings.storeName.trim().isNotEmpty) {
      writeCenteredWrapped(settings.storeName.toUpperCase());
    }
    if (settings.storeAddress.trim().isNotEmpty) {
      writeCenteredWrapped(settings.storeAddress);
    }
    if (settings.storePhone.trim().isNotEmpty) {
      writeCenteredWrapped('WA ${settings.storePhone.trim()}');
    }
    if (settings.storeName.trim().isNotEmpty ||
        settings.storeAddress.trim().isNotEmpty ||
        settings.storePhone.trim().isNotEmpty) {
      out.writeln();
    }

    out.writeln(_centerLine(dateTimeFull(record.createdAt), width));
    out.writeln(line);

    if (record.type == ReceiptType.transfer) {
      if (record.provider.isNotEmpty) {
        writeColonRow('BANK', record.provider);
      }
      if (record.customerName.isNotEmpty) {
        writeColonRow('NAMA', record.customerName);
      }
      if (record.accountNumber.isNotEmpty) {
        writeColonRow('TUJUAN', record.accountNumber);
      }
      if (record.externalRef.isNotEmpty) {
        writeColonRow(record.externalRefLabel, record.externalRef);
      }
    } else if (record.type == ReceiptType.tokenListrik) {
      if (record.accountNumber.isNotEmpty) {
        writeColonRow('METER', record.accountNumber);
      }
      if (record.idpel.isNotEmpty) {
        writeColonRow('IDPEL', record.idpel);
      }
      if (record.customerName.isNotEmpty) {
        writeColonRow('NAMA', record.customerName);
      }
      if (record.kwhInfo.isNotEmpty) {
        writeColonRow('TRF/DAYA', record.kwhInfo);
      }
      if (record.tokenCode.isNotEmpty) {
        out.writeln(line);
        final groups = formatTokenCode(record.tokenCode).split(' ');
        if (groups.length > 3) {
          out.writeln(_centerLine(groups.take(3).join(' '), width));
          out.writeln(_centerLine(groups.skip(3).join(' '), width));
        } else {
          out.writeln(_centerLine(groups.join(' '), width));
        }
      }
    } else if (record.type == ReceiptType.penjualan) {
      if (record.customerName.isNotEmpty) {
        writeColonRow('PEMBELI', record.customerName);
      }
      if (record.accountNumber.isNotEmpty) {
        writeColonRow('NO. HP', record.accountNumber);
      }
      if (record.kwhInfo.isNotEmpty) {
        writeColonRow('MEJA', record.kwhInfo);
      }
      if (record.items.isNotEmpty) {
        out.writeln(line);
        for (final item in record.items) {
          out.writeln(item.name);
          out.writeln(
            _pairLine(
              '${item.qty} x ${rupiah(item.price)}',
              rupiah(item.subtotal),
              width,
            ),
          );
        }
      }
    } else if (record.type == ReceiptType.tagihan) {
      if (record.provider.isNotEmpty) {
        writeColonRow('LAYANAN', record.provider);
      }
      if (record.customerName.isNotEmpty) {
        writeColonRow('NAMA', record.customerName);
      }
      if (record.accountNumber.isNotEmpty) {
        writeColonRow('IDPEL', record.accountNumber);
      }
      if (record.kwhInfo.isNotEmpty) {
        writeColonRow('BL/TH', record.kwhInfo);
      }
      if (record.externalRef.isNotEmpty) {
        writeColonRow(record.externalRefLabel, record.externalRef);
      }
      if (record.items.isNotEmpty) {
        out.writeln(line);
        for (final item in record.items) {
          writeLeftWrapped(item.name);
          out.writeln(
            _pairLine(
              '  ${item.qty} x ${rupiah(item.price)}',
              rupiah(item.subtotal),
              width,
            ),
          );
        }
      }
    }

    out.writeln(line);
    out.writeln(
      _pairLine(
        record.type == ReceiptType.tokenListrik ? 'NOMINAL TOKEN' : 'NOMINAL',
        rupiah(record.amount),
        width,
      ),
    );
    if (settings.showAdmin) {
      out.writeln(_pairLine('ADMIN', rupiah(record.adminFee), width));
    }
    out.writeln(line);
    out.writeln(_pairLine('TOTAL', rupiah(record.total), width));

    if (record.notes.trim().isNotEmpty) {
      out.writeln();
      writeCenteredWrapped('Catatan: ${record.notes.trim()}');
    }

    out.writeln();
    out.writeln(_centerLine('** TRANSAKSI BERHASIL **', width));
    if (record.referenceNumber.isNotEmpty) {
      out.writeln(_centerLine('ID: ${record.referenceNumber}', width));
    }
    return out.toString().trimRight();
  }

  /// Generates a properly aligned 58mm/80mm test print receipt.
  static String buildTestPrintText({
    required String printerName,
    required int paperWidthMm,
  }) {
    final width = columnsForPaper(paperWidthMm);
    final line = '=' * width;
    final thin = '-' * width;
    final out = StringBuffer()
      ..writeln(_centerLine('PRINTRECEIPT', width))
      ..writeln(_centerLine('TEST PRINT BERHASIL', width))
      ..writeln(line)
      ..writeln(_pairLine('Printer', printerName, width))
      ..writeln(_pairLine('Kertas', '${paperWidthMm}mm', width))
      ..writeln(_pairLine('Lebar Baris', '$width kolom', width))
      ..writeln(thin)
      ..writeln(_centerLine('1234567890' * (width ~/ 10) + '1234567890'.substring(0, width % 10), width))
      ..writeln(line);
    return out.toString().trimRight();
  }
}

/// Formats numeric text live with dot thousand separators (e.g. `100.000`).
class ThousandsDotInputFormatter extends TextInputFormatter {
  const ThousandsDotInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }
    final value = int.tryParse(digits) ?? 0;
    final formatted = ReceiptFormatter.formatDigits(value);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
