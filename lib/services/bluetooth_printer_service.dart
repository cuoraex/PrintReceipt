import 'dart:convert';
import 'dart:io';

import 'package:image/image.dart' as img;
import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../models/receipt_record.dart';
import 'receipt_formatter.dart';

enum BluetoothScanStatus {
  ok,
  permissionDenied,
  bluetoothOff,
  unsupported,
  error,
}

class BluetoothScanResult {
  const BluetoothScanResult({
    required this.status,
    this.devices = const [],
    this.message,
  });

  final BluetoothScanStatus status;
  final List<PrinterDevice> devices;
  final String? message;
}

/// Real Bluetooth thermal printer service powered by print_bluetooth_thermal.
/// Builds raw ESC/POS bytes directly including raster logo bitmap (GS v 0).
class BluetoothPrinterService {
  const BluetoothPrinterService();

  bool get _isMobileSupported => Platform.isAndroid || Platform.isIOS;

  Future<bool> requestPermissions() async {
    if (!_isMobileSupported) return false;
    if (Platform.isAndroid) {
      final results = await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
      ].request();

      final scanGranted = results[Permission.bluetoothScan]?.isGranted ?? false;
      final connectGranted =
          results[Permission.bluetoothConnect]?.isGranted ?? false;

      if (scanGranted && connectGranted) return true;

      return PrintBluetoothThermal.isPermissionBluetoothGranted;
    }
    final status = await Permission.bluetooth.request();
    return status.isGranted ||
        await PrintBluetoothThermal.isPermissionBluetoothGranted;
  }

  Future<BluetoothScanResult> scanPairedDevices({
    int defaultPaperWidthMm = 58,
  }) async {
    if (!_isMobileSupported) {
      return const BluetoothScanResult(
        status: BluetoothScanStatus.unsupported,
        message: 'Pemindaian Bluetooth hanya tersedia di Android / iOS.',
      );
    }

    try {
      final granted = await requestPermissions();
      if (!granted) {
        return const BluetoothScanResult(
          status: BluetoothScanStatus.permissionDenied,
          message: 'Izin Bluetooth diperlukan untuk memindai printer.',
        );
      }

      final enabled = await PrintBluetoothThermal.bluetoothEnabled;
      if (!enabled) {
        return const BluetoothScanResult(
          status: BluetoothScanStatus.bluetoothOff,
          message: 'Nyalakan Bluetooth di HP terlebih dahulu.',
        );
      }

      final paired = await PrintBluetoothThermal.pairedBluetooths;
      final devices = paired
          .where((d) => d.macAdress.isNotEmpty)
          .map(
            (d) => PrinterDevice(
              name: d.name.isEmpty ? 'Printer Bluetooth' : d.name,
              address: d.macAdress,
              paperWidthMm: defaultPaperWidthMm,
            ),
          )
          .toList();

      return BluetoothScanResult(
        status: BluetoothScanStatus.ok,
        devices: devices,
      );
    } catch (e) {
      return BluetoothScanResult(
        status: BluetoothScanStatus.error,
        message: 'Gagal memindai Bluetooth: $e',
      );
    }
  }

  Future<bool> isBluetoothEnabled() async {
    if (!_isMobileSupported) return false;
    try {
      return await PrintBluetoothThermal.bluetoothEnabled;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isConnected() async {
    if (!_isMobileSupported) return false;
    try {
      final enabled = await PrintBluetoothThermal.bluetoothEnabled;
      if (!enabled) return false;
      return await PrintBluetoothThermal.connectionStatus;
    } catch (_) {
      return false;
    }
  }

  Future<bool> connect(String macAddress) async {
    if (!_isMobileSupported) return false;
    try {
      return await PrintBluetoothThermal.connect(
        macPrinterAddress: macAddress,
      );
    } catch (_) {
      return false;
    }
  }

  Future<bool> disconnect() async {
    if (!_isMobileSupported) return false;
    try {
      return await PrintBluetoothThermal.disconnect;
    } catch (_) {
      return false;
    }
  }

  /// Prints a [ReceiptRecord] with real ESC/POS styling (centered raster logo,
  /// bold large store name, razor-sharp aligned `:` rows, BIG bold 2-line PLN
  /// token code, bold TOTAL, and `** TRANSAKSI BERHASIL **`) matching
  /// ReceiptPreviewScreen 1-to-1 on both 58mm (32 cols) and 80mm (48 cols).
  Future<bool> printReceipt(
    ReceiptRecord record,
    CounterSettings settings,
  ) async {
    if (!_isMobileSupported) return false;
    try {
      final connected = await PrintBluetoothThermal.connectionStatus;
      if (!connected) return false;

      final width = ReceiptFormatter.columnsForPaper(settings.paperWidthMm);
      final line = '-' * width;
      final bytes = <int>[
        // ESC @ — Initialize printer
        0x1B, 0x40,
      ];

      void setAlign(int mode) => bytes.addAll([0x1B, 0x61, mode]); // 0=L,1=C,2=R
      void setBold(bool on) => bytes.addAll([0x1B, 0x45, on ? 1 : 0]);
      // Send BOTH ESC ! and GS ! so ALL thermal printers (RPP02N, EPPOS, VSC,
      // iWare, Panda, Epson, etc.) reliably enlarge bold headers & token numbers.
      void setBigText({required bool doubleWidth, required bool doubleHeight, required bool bold}) {
        final escVal = (bold ? 0x08 : 0x00) |
            (doubleHeight ? 0x10 : 0x00) |
            (doubleWidth ? 0x20 : 0x00);
        final gsVal = (doubleWidth ? 0x10 : 0x00) | (doubleHeight ? 0x01 : 0x00);
        bytes
          ..addAll([0x1B, 0x21, escVal])
          ..addAll([0x1D, 0x21, gsVal])
          ..addAll([0x1B, 0x45, bold ? 1 : 0]);
      }
      void resetText() => setBigText(doubleWidth: false, doubleHeight: false, bold: false);
      void writeLine(String s) {
        bytes
          ..addAll(latin1.encode(_sanitize(s)))
          ..add(0x0A);
      }

      String pair(String left, String right) {
        final maxLeft = (width - right.length - 1).clamp(1, width);
        final safeLeft =
            left.length > maxLeft ? left.substring(0, maxLeft) : left;
        final space = (width - safeLeft.length - right.length).clamp(1, width);
        return '$safeLeft${' ' * space}$right';
      }

      void writeColonRow(String label, String value) {
        const labelWidth = 8;
        final prefix = '${label.padRight(labelWidth)}: ';
        final maxVal = (width - prefix.length).clamp(6, width);
        if (value.length <= maxVal) {
          writeLine('$prefix$value');
          return;
        }
        final indent = ' ' * prefix.length;
        for (int i = 0; i < value.length; i += maxVal) {
          final end = (i + maxVal > value.length) ? value.length : i + maxVal;
          writeLine('${i == 0 ? prefix : indent}${value.substring(i, end)}');
        }
      }

      // 1. Optional centered logo bitmap (scaled by settings.logoSize)
      if (settings.showLogo && settings.logoPath.isNotEmpty) {
        final logoBytes = await _buildLogoRasterBytes(
          settings.logoPath,
          settings.paperWidthMm,
          logoSize: settings.logoSize,
        );
        if (logoBytes.isNotEmpty) {
          setAlign(1);
          bytes
            ..addAll(logoBytes)
            ..add(0x0A);
        }
      }

      // 2. Centered bold store header (Sedang / Besar from Settings)
      setAlign(1);
      if (settings.storeName.trim().isNotEmpty) {
        final isLarge = settings.storeNameSize == StoreNameSize.large;
        setBigText(
          doubleWidth: isLarge,
          doubleHeight: true,
          bold: true,
        );
        writeLine(settings.storeName.trim().toUpperCase());
        resetText();
      }
      if (settings.storeAddress.trim().isNotEmpty) {
        writeLine(settings.storeAddress.trim());
      }
      if (settings.storePhone.trim().isNotEmpty) {
        writeLine('WA ${settings.storePhone.trim()}');
      }
      if (settings.storeName.trim().isNotEmpty ||
          settings.storeAddress.trim().isNotEmpty ||
          settings.storePhone.trim().isNotEmpty) {
        bytes.add(0x0A);
      }

      // 3. Receipt date
      writeLine(ReceiptFormatter.dateTimeFull(record.createdAt));
      setAlign(0);
      writeLine(line);

      // 4. Aligned colon detail rows
      if (record.type == ReceiptType.transfer) {
        if (record.provider.isNotEmpty) writeColonRow('BANK', record.provider);
        if (record.customerName.isNotEmpty) {
          writeColonRow('NAMA', record.customerName);
        }
        if (record.accountNumber.isNotEmpty) {
          writeColonRow('TUJUAN', record.accountNumber);
        }
        if (record.externalRef.isNotEmpty) {
          writeColonRow('SN', record.externalRef);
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
        if (record.kwhInfo.isNotEmpty) writeColonRow('TRF/DAYA', record.kwhInfo);

        // 5. BIG BOLD 2-line 20-digit Token Listrik (matches 28/29px preview!)
        if (record.tokenCode.isNotEmpty) {
          writeLine(line);
          final groups =
              ReceiptFormatter.formatTokenCode(record.tokenCode).split(' ');
          setAlign(1);
          // 80mm easily fits double-width+height (24 chars wide);
          // 58mm uses double-height bold (32 chars) so 3 groups stay on 1 line!
          setBigText(
            doubleWidth: settings.paperWidthMm >= 80,
            doubleHeight: true,
            bold: true,
          );
          if (groups.length > 3) {
            writeLine(groups.take(3).join(' '));
            writeLine(groups.skip(3).join(' '));
          } else {
            writeLine(groups.join(' '));
          }
          resetText();
          setAlign(0);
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
          writeLine(line);
          for (final item in record.items) {
            setBold(true);
            writeLine(item.name);
            setBold(false);
            writeLine(
              pair(
                '${item.qty} x ${ReceiptFormatter.rupiah(item.price)}',
                ReceiptFormatter.rupiah(item.subtotal),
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
          writeColonRow('SN', record.externalRef);
        }
      }

      // 6. Totals block
      writeLine(line);
      writeLine(
        pair(
          record.type == ReceiptType.tokenListrik ? 'NOMINAL TOKEN' : 'NOMINAL',
          ReceiptFormatter.rupiah(record.amount),
        ),
      );
      if (settings.showAdmin) {
        writeLine(pair('ADMIN', ReceiptFormatter.rupiah(record.adminFee)));
      }
      writeLine(line);
      setBold(true);
      writeLine(pair('TOTAL', ReceiptFormatter.rupiah(record.total)));
      setBold(false);

      // 7. Optional notes & footer
      setAlign(1);
      if (record.notes.trim().isNotEmpty) {
        bytes.add(0x0A);
        writeLine('Catatan: ${record.notes.trim()}');
      }
      bytes.add(0x0A);
      setBold(true);
      writeLine('** TRANSAKSI BERHASIL **');
      setBold(false);
      if (record.referenceNumber.isNotEmpty) {
        writeLine('ID: ${record.referenceNumber}');
      }

      // Feed + partial cut
      bytes
        ..addAll([0x0A, 0x0A, 0x0A])
        ..addAll([0x1D, 0x56, 0x42, 0x00]);

      return await PrintBluetoothThermal.writeBytes(bytes);
    } catch (_) {
      return false;
    }
  }

  /// Sends optional raster logo + plain-text receipt as raw ESC/POS bytes.
  Future<bool> printText(
    String text, {
    String? logoPath,
    int paperWidthMm = 58,
  }) async {
    if (!_isMobileSupported) return false;
    try {
      final connected = await PrintBluetoothThermal.connectionStatus;
      if (!connected) return false;

      final bytes = <int>[
        // ESC @ — Initialize printer
        0x1B, 0x40,
      ];

      // Print logo image centered at the top if configured
      if (logoPath != null && logoPath.isNotEmpty) {
        final logoBytes = await _buildLogoRasterBytes(logoPath, paperWidthMm);
        if (logoBytes.isNotEmpty) {
          bytes
            ..addAll([0x1B, 0x61, 0x01]) // ESC a 1 — Center align
            ..addAll(logoBytes)
            ..add(0x0A); // spacing line below logo
        }
      }

      bytes
        // ESC a 0 — Left align (text lines are already aligned/centered)
        ..addAll([0x1B, 0x61, 0x00])
        // Receipt body (safe ASCII/Latin-1 bytes)
        ..addAll(latin1.encode(_sanitize(text)))
        // Newlines + feed 3 lines
        ..addAll([0x0A, 0x0A, 0x0A])
        // GS V 66 0 — Partial cut (safely ignored by tear-bar printers)
        ..addAll([0x1D, 0x56, 0x42, 0x00]);

      return await PrintBluetoothThermal.writeBytes(bytes);
    } catch (_) {
      return false;
    }
  }

  /// Converts a JPG/PNG/WEBP image into ESC/POS raster bit image (`GS v 0`).
  /// Transparent pixels are composited onto white so PNG logos print cleanly.
  Future<List<int>> _buildLogoRasterBytes(
    String path,
    int paperWidthMm, {
    double logoSize = 1.0,
  }) async {
    try {
      final file = File(path);
      if (!await file.exists()) return const [];

      final raw = await file.readAsBytes();
      final decoded = img.decodeImage(raw);
      if (decoded == null) return const [];

      final paperLimit = paperWidthMm >= 80 ? 384 : 280;
      final baseWidth = paperWidthMm >= 80 ? 260 : 185;
      final maxWidth =
          (baseWidth * logoSize).round().clamp(48, paperLimit);
      final maxHeight = (120 * logoSize).round().clamp(36, 220);

      var resized = decoded;
      if (resized.width > maxWidth || resized.height > maxHeight) {
        final scaleW = maxWidth / resized.width;
        final scaleH = maxHeight / resized.height;
        final scale = scaleW < scaleH ? scaleW : scaleH;
        resized = img.copyResize(
          resized,
          width: (resized.width * scale).round().clamp(8, maxWidth),
          height: (resized.height * scale).round().clamp(8, maxHeight),
        );
      }

      final width = resized.width;
      final height = resized.height;
      final bytesPerRow = (width + 7) ~/ 8;

      final rasterData = <int>[];
      for (int y = 0; y < height; y++) {
        for (int bx = 0; bx < bytesPerRow; bx++) {
          int byteVal = 0;
          for (int bit = 0; bit < 8; bit++) {
            final x = bx * 8 + bit;
            if (x < width) {
              final pixel = resized.getPixel(x, y);
              final alpha = pixel.a / 255.0;
              // Composite onto pure white background
              final r = (pixel.r * alpha + 255 * (1 - alpha)).round();
              final g = (pixel.g * alpha + 255 * (1 - alpha)).round();
              final b = (pixel.b * alpha + 255 * (1 - alpha)).round();
              final lum = (0.299 * r + 0.587 * g + 0.114 * b);
              if (lum < 165) {
                byteVal |= (1 << (7 - bit));
              }
            }
          }
          rasterData.add(byteVal);
        }
      }

      return <int>[
        // GS v 0 m xL xH yL yH d1...dk
        0x1D, 0x76, 0x30, 0x00,
        bytesPerRow & 0xFF,
        (bytesPerRow >> 8) & 0xFF,
        height & 0xFF,
        (height >> 8) & 0xFF,
        ...rasterData,
      ];
    } catch (_) {
      return const [];
    }
  }

  String _sanitize(String input) {
    return input
        .replaceAll('\r\n', '\n')
        .replaceAll('•', '-')
        .replaceAll('—', '-')
        .replaceAll('–', '-');
  }
}
