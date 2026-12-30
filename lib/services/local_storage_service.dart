import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/receipt_record.dart';

/// Top-level isolate helper that resizes a store logo (max 384px wide) and
/// encodes it as a compact PNG Base64 string for offline backup files.
String? _compressLogoToBase64(String logoPath) {
  try {
    final trimmed = logoPath.trim();
    if (trimmed.isEmpty) return null;
    final file = File(trimmed);
    if (!file.existsSync()) return null;

    final rawBytes = file.readAsBytesSync();
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) return null;

    final resized = decoded.width > 384
        ? img.copyResize(
            decoded,
            width: 384,
            interpolation: img.Interpolation.average,
          )
        : decoded;
    final pngBytes = img.encodePng(resized, level: 6);
    return base64Encode(pngBytes);
  } catch (_) {
    return null;
  }
}

/// Summary returned after restoring an offline JSON backup.
class BackupImportResult {
  const BackupImportResult({
    required this.receiptsCount,
    required this.productsCount,
    required this.settingsRestored,
  });

  final int receiptsCount;
  final int productsCount;
  final bool settingsRestored;
}

/// 100% offline local storage powered by SQLite (printreceipt.db).
class LocalStorageService {
  static const _dbName = 'printreceipt.db';
  static const _dbVersion = 6;

  static const _tableReceipts = 'receipts';
  static const _tableSettings = 'settings';
  static const _tablePrinters = 'printers';
  static const _tableProducts = 'products';

  Database? _db;

  Future<Database> _getDatabase() async {
    final existing = _db;
    if (existing != null) return existing;

    final dbPath = p.join(await getDatabasesPath(), _dbName);
    final opened = await openDatabase(
      dbPath,
      version: _dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $_tableReceipts (
            id TEXT PRIMARY KEY,
            type TEXT NOT NULL,
            created_at TEXT NOT NULL,
            title TEXT NOT NULL,
            subtitle TEXT NOT NULL,
            amount INTEGER NOT NULL,
            admin_fee INTEGER NOT NULL,
            provider TEXT NOT NULL DEFAULT '',
            account_number TEXT NOT NULL DEFAULT '',
            customer_name TEXT NOT NULL DEFAULT '',
            reference_number TEXT NOT NULL DEFAULT '',
            external_ref TEXT NOT NULL DEFAULT '',
            external_ref_label TEXT NOT NULL DEFAULT 'SN',
            token_code TEXT NOT NULL DEFAULT '',
            kwh_info TEXT NOT NULL DEFAULT '',
            idpel TEXT NOT NULL DEFAULT '',
            notes TEXT NOT NULL DEFAULT '',
            items_json TEXT NOT NULL DEFAULT '[]'
          )
        ''');

        await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_receipts_created_at ON $_tableReceipts(created_at DESC)',
        );
        await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_receipts_external_ref ON $_tableReceipts(external_ref)',
        );
        await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_receipts_type ON $_tableReceipts(type)',
        );

        await db.execute('''
          CREATE TABLE $_tableSettings (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE $_tablePrinters (
            address TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            paper_width_mm INTEGER NOT NULL DEFAULT 58,
            is_default INTEGER NOT NULL DEFAULT 0
          )
        ''');

        await db.execute('''
          CREATE TABLE $_tableProducts (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            price INTEGER NOT NULL,
            qty INTEGER NOT NULL DEFAULT 0
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS $_tableProducts (
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              price INTEGER NOT NULL,
              qty INTEGER NOT NULL DEFAULT 0
            )
          ''');
        }
        if (oldVersion < 3) {
          final cols = await db.rawQuery('PRAGMA table_info($_tableReceipts)');
          final hasExternalRef =
              cols.any((c) => (c['name'] as String?) == 'external_ref');
          if (!hasExternalRef) {
            await db.execute(
              "ALTER TABLE $_tableReceipts ADD COLUMN external_ref TEXT NOT NULL DEFAULT ''",
            );
          }
        }
        if (oldVersion < 4) {
          await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_receipts_created_at ON $_tableReceipts(created_at DESC)',
          );
          await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_receipts_external_ref ON $_tableReceipts(external_ref)',
          );
          await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_receipts_type ON $_tableReceipts(type)',
          );
        }
        if (oldVersion < 5) {
          final cols = await db.rawQuery('PRAGMA table_info($_tableReceipts)');
          final hasLabel =
              cols.any((c) => (c['name'] as String?) == 'external_ref_label');
          if (!hasLabel) {
            await db.execute(
              "ALTER TABLE $_tableReceipts ADD COLUMN external_ref_label TEXT NOT NULL DEFAULT 'SN'",
            );
          }
        }
        if (oldVersion < 6) {
          final cols = await db.rawQuery('PRAGMA table_info($_tableReceipts)');
          final hasIdpel = cols.any((c) => (c['name'] as String?) == 'idpel');
          if (!hasIdpel) {
            await db.execute(
              "ALTER TABLE $_tableReceipts ADD COLUMN idpel TEXT NOT NULL DEFAULT ''",
            );
          }
        }
      },
    );

    _db = opened;
    return opened;
  }

  Future<List<ReceiptRecord>> loadReceipts() async {
    final db = await _getDatabase();
    final rows = await db.query(
      _tableReceipts,
      orderBy: 'created_at DESC',
    );
    return rows.map(_rowToReceipt).toList();
  }

  Future<void> insertReceipt(ReceiptRecord record) async {
    final db = await _getDatabase();
    await db.insert(
      _tableReceipts,
      _receiptToRow(record),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteReceipt(String id) async {
    final db = await _getDatabase();
    await db.delete(
      _tableReceipts,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> clearReceipts() async {
    final db = await _getDatabase();
    await db.delete(_tableReceipts);
  }

  /// Wipes all receipts, products, and saved settings from local SQLite.
  Future<void> clearAllData() async {
    final db = await _getDatabase();
    await db.transaction((txn) async {
      await txn.delete(_tableReceipts);
      await txn.delete(_tableProducts);
      await txn.delete(_tableSettings);
    });
  }

  Future<List<ProductItem>> loadProducts() async {
    final db = await _getDatabase();
    final rows = await db.query(
      _tableProducts,
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows
        .map(
          (row) => ProductItem(
            id: row['id'] as String? ?? '',
            name: row['name'] as String? ?? '',
            price: (row['price'] as num?)?.toInt() ?? 0,
            qty: (row['qty'] as num?)?.toInt() ?? 0,
          ),
        )
        .toList();
  }

  Future<void> upsertProduct(ProductItem product) async {
    final db = await _getDatabase();
    await db.insert(
      _tableProducts,
      {
        'id': product.id,
        'name': product.name,
        'price': product.price,
        'qty': product.qty,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteProduct(String id) async {
    final db = await _getDatabase();
    await db.delete(
      _tableProducts,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<CounterSettings> loadSettings() async {
    final db = await _getDatabase();
    final rows = await db.query(
      _tableSettings,
      where: 'key = ?',
      whereArgs: ['counter_settings'],
      limit: 1,
    );
    if (rows.isEmpty) return const CounterSettings();
    final raw = rows.first['value'] as String? ?? '';
    if (raw.isEmpty) return const CounterSettings();
    return CounterSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveSettings(CounterSettings settings) async {
    final db = await _getDatabase();
    await db.insert(
      _tableSettings,
      {
        'key': 'counter_settings',
        'value': jsonEncode(settings.toJson()),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<PrinterDevice?> loadSavedPrinter() async {
    final db = await _getDatabase();
    final rows = await db.query(
      _tablePrinters,
      where: 'is_default = ?',
      whereArgs: [1],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    return PrinterDevice(
      name: row['name'] as String? ?? 'Thermal Printer',
      address: row['address'] as String? ?? '',
      paperWidthMm: (row['paper_width_mm'] as num?)?.toInt() ?? 58,
    );
  }

  Future<void> savePrinter(PrinterDevice? printer) async {
    final db = await _getDatabase();
    await db.delete(_tablePrinters);
    if (printer != null) {
      await db.insert(
        _tablePrinters,
        {
          'address': printer.address,
          'name': printer.name,
          'paper_width_mm': printer.paperWidthMm,
          'is_default': 1,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  /// Exports all receipts, products, settings, and an optional compressed
  /// store logo into a single offline JSON string.
  Future<String> exportBackupJson() async {
    final receipts = await loadReceipts();
    final products = await loadProducts();
    final settings = await loadSettings();

    String? logoBase64;
    if (settings.logoPath.trim().isNotEmpty) {
      logoBase64 = await compute(_compressLogoToBase64, settings.logoPath);
    }

    final payload = <String, dynamic>{
      'app': 'PrintReceipt',
      'backupVersion': 2,
      'exportedAt': DateTime.now().toIso8601String(),
      'settings': settings.toJson(),
      if (logoBase64 != null && logoBase64.isNotEmpty) 'logoBase64': logoBase64,
      'products': products
          .map(
            (p) => {
              'id': p.id,
              'name': p.name,
              'price': p.price,
              'qty': p.qty,
            },
          )
          .toList(),
      'receipts': receipts.map(_receiptToRow).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Reads receipt and product counts from a backup JSON string for preview.
  Future<(int, int)> parseBackupCounts(String rawJson) async {
    final cleanedJson = rawJson.replaceFirst('\uFEFF', '').trim();
    final decoded = jsonDecode(cleanedJson);
    if (decoded is! Map<String, dynamic> ||
        decoded['app'] != 'PrintReceipt') {
      throw const FormatException('File bukan cadangan PrintReceipt yang valid.');
    }
    final receipts = decoded['receipts'];
    final products = decoded['products'];
    return (
      receipts is List ? receipts.length : 0,
      products is List ? products.length : 0,
    );
  }

  /// Imports receipts, products, and settings from an offline JSON backup file.
  Future<BackupImportResult> importBackupJson(String rawJson) async {
    final cleanedJson = rawJson.replaceFirst('\uFEFF', '').trim();
    final decoded = jsonDecode(cleanedJson);
    if (decoded is! Map<String, dynamic> ||
        decoded['app'] != 'PrintReceipt') {
      throw const FormatException('File bukan cadangan PrintReceipt yang valid.');
    }

    final db = await _getDatabase();
    int receiptsCount = 0;
    int productsCount = 0;
    bool settingsRestored = false;

    final currentSettings = await loadSettings();

    // Restore embedded compressed logo if present in the backup file.
    String? restoredLogoPath;
    final rawLogoBase64 = decoded['logoBase64'];
    if (rawLogoBase64 is String && rawLogoBase64.trim().isNotEmpty) {
      try {
        final logoBytes = base64Decode(rawLogoBase64.trim());
        final appDir = p.dirname(await getDatabasesPath());
        final targetPath = p.join(appDir, 'store_logo_restored.png');
        await File(targetPath).writeAsBytes(logoBytes, flush: true);
        restoredLogoPath = targetPath;
      } catch (_) {}
    }

    await db.transaction((txn) async {
      final rawSettings = decoded['settings'];
      if (rawSettings is Map<String, dynamic>) {
        // Preserve this device's local SAF folder URI when restoring a backup
        // (especially when migrating from another phone).
        final rawParsed = CounterSettings.fromJson(rawSettings);
        String effectiveLogoPath = restoredLogoPath ?? rawParsed.logoPath;
        if (restoredLogoPath == null &&
            effectiveLogoPath.isNotEmpty &&
            !File(effectiveLogoPath).existsSync() &&
            currentSettings.logoPath.isNotEmpty) {
          effectiveLogoPath = currentSettings.logoPath;
        }
        final parsed = rawParsed.copyWith(
          logoPath: effectiveLogoPath,
          autoBackupEnabled: currentSettings.autoBackupEnabled,
          autoBackupTreeUri: currentSettings.autoBackupTreeUri,
          autoBackupFolderLabel: currentSettings.autoBackupFolderLabel,
          lastAutoBackupAt: currentSettings.lastAutoBackupAt,
          lastAutoBackupError: currentSettings.lastAutoBackupError,
        );
        await txn.insert(
          _tableSettings,
          {
            'key': 'counter_settings',
            'value': jsonEncode(parsed.toJson()),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        settingsRestored = true;
      }

      final rawProducts = decoded['products'];
      if (rawProducts is List) {
        for (final item in rawProducts.whereType<Map<String, dynamic>>()) {
          final id = item['id'] as String? ?? '';
          final name = item['name'] as String? ?? '';
          if (id.isEmpty || name.isEmpty) continue;
          await txn.insert(
            _tableProducts,
            {
              'id': id,
              'name': name,
              'price': (item['price'] as num?)?.toInt() ?? 0,
              'qty': (item['qty'] as num?)?.toInt() ?? 0,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          productsCount++;
        }
      }

      final rawReceipts = decoded['receipts'];
      if (rawReceipts is List) {
        for (final item in rawReceipts.whereType<Map<String, dynamic>>()) {
          final id = item['id'] as String? ?? '';
          if (id.isEmpty) continue;
          final record = _rowToReceipt(item);
          await txn.insert(
            _tableReceipts,
            _receiptToRow(record),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          receiptsCount++;
        }
      }
    });

    return BackupImportResult(
      receiptsCount: receiptsCount,
      productsCount: productsCount,
      settingsRestored: settingsRestored,
    );
  }

  Map<String, Object?> _receiptToRow(ReceiptRecord record) => {
    'id': record.id,
    'type': record.type.name,
    'created_at': record.createdAt.toIso8601String(),
    'title': record.title,
    'subtitle': record.subtitle,
    'amount': record.amount,
    'admin_fee': record.adminFee,
    'provider': record.provider,
    'account_number': record.accountNumber,
    'customer_name': record.customerName,
    'reference_number': record.referenceNumber,
    'external_ref': record.externalRef,
    'external_ref_label': record.externalRefLabel,
    'token_code': record.tokenCode,
    'kwh_info': record.kwhInfo,
    'idpel': record.idpel,
    'notes': record.notes,
    'items_json': jsonEncode(record.items.map((e) => e.toJson()).toList()),
  };

  ReceiptRecord _rowToReceipt(Map<String, Object?> row) {
    final typeName = row['type'] as String? ?? 'transfer';
    final type = ReceiptType.values.firstWhere(
      (e) => e.name == typeName,
      orElse: () => ReceiptType.transfer,
    );
    final rawItems = row['items_json'] as String? ?? '[]';
    final decodedItems = jsonDecode(rawItems) as List<dynamic>;

    return ReceiptRecord(
      id: row['id'] as String,
      type: type,
      createdAt:
          DateTime.tryParse(row['created_at'] as String? ?? '') ?? DateTime.now(),
      title: row['title'] as String? ?? type.label,
      subtitle: row['subtitle'] as String? ?? '',
      amount: (row['amount'] as num?)?.toInt() ?? 0,
      adminFee: (row['admin_fee'] as num?)?.toInt() ?? 0,
      provider: row['provider'] as String? ?? '',
      accountNumber: row['account_number'] as String? ?? '',
      customerName: row['customer_name'] as String? ?? '',
      referenceNumber: row['reference_number'] as String? ?? '',
      externalRef: row['external_ref'] as String? ?? '',
      externalRefLabel: (row['external_ref_label'] as String?)?.isNotEmpty == true
          ? (row['external_ref_label'] as String)
          : 'SN',
      tokenCode: row['token_code'] as String? ?? '',
      kwhInfo: row['kwh_info'] as String? ?? '',
      idpel: row['idpel'] as String? ?? '',
      notes: row['notes'] as String? ?? '',
      items: decodedItems
          .whereType<Map<String, dynamic>>()
          .map(BillItem.fromJson)
          .toList(),
    );
  }
}
