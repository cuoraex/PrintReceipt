import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/receipt_record.dart';

/// 100% offline local storage powered by SQLite (printreceipt.db).
class LocalStorageService {
  static const _dbName = 'printreceipt.db';
  static const _dbVersion = 3;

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
            token_code TEXT NOT NULL DEFAULT '',
            kwh_info TEXT NOT NULL DEFAULT '',
            notes TEXT NOT NULL DEFAULT '',
            items_json TEXT NOT NULL DEFAULT '[]'
          )
        ''');

        await db.execute(
          'CREATE INDEX idx_receipts_created_at ON $_tableReceipts(created_at DESC)',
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
    'token_code': record.tokenCode,
    'kwh_info': record.kwhInfo,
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
      tokenCode: row['token_code'] as String? ?? '',
      kwhInfo: row['kwh_info'] as String? ?? '',
      notes: row['notes'] as String? ?? '',
      items: decodedItems
          .whereType<Map<String, dynamic>>()
          .map(BillItem.fromJson)
          .toList(),
    );
  }
}
