import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/receipt_record.dart';
import '../services/bluetooth_printer_service.dart';
import '../services/local_storage_service.dart';

/// Central offline state controller for PrintReceipt.
class AppController extends ChangeNotifier {
  AppController({
    LocalStorageService? storage,
    BluetoothPrinterService? bluetooth,
  })  : _storage = storage ?? LocalStorageService(),
        _bluetooth = bluetooth ?? const BluetoothPrinterService();

  final LocalStorageService _storage;
  final BluetoothPrinterService _bluetooth;

  bool _isLoaded = false;
  bool get isLoaded => _isLoaded;

  List<ReceiptRecord> _receipts = [];
  List<ReceiptRecord> get receipts => List.unmodifiable(_receipts);

  List<ProductItem> _products = [];
  List<ProductItem> get products => List.unmodifiable(_products);

  CounterSettings _settings = const CounterSettings();
  CounterSettings get settings => _settings;

  PrinterDevice? _connectedPrinter;
  PrinterDevice? get connectedPrinter => _connectedPrinter;

  bool _isPrinterConnected = false;
  bool get isPrinterConnected => _isPrinterConnected && _connectedPrinter != null;

  bool _isReconnecting = false;
  bool _autoReconnectEnabled = true;
  bool _suppressResumeReconnect = false;

  /// Temporarily disables auto-reconnect on app resume (e.g. while opening
  /// the native Photo Picker so returning from it doesn't probe/nudge the
  /// thermal printer).
  void setSuppressResumeReconnect(bool value) {
    _suppressResumeReconnect = value;
  }

  int get todayReceiptCount {
    final now = DateTime.now();
    return _receipts
        .where(
          (r) =>
              r.createdAt.year == now.year &&
              r.createdAt.month == now.month &&
              r.createdAt.day == now.day,
        )
        .length;
  }

  int get todayTotalIncome {
    final now = DateTime.now();
    return _receipts
        .where(
          (r) =>
              r.createdAt.year == now.year &&
              r.createdAt.month == now.month &&
              r.createdAt.day == now.day,
        )
        .fold(0, (sum, r) => sum + r.total);
  }

  int get todayAdminIncome {
    final now = DateTime.now();
    return _receipts
        .where(
          (r) =>
              r.createdAt.year == now.year &&
              r.createdAt.month == now.month &&
              r.createdAt.day == now.day,
        )
        .fold(0, (sum, r) => sum + r.adminFee);
  }

  int get totalAdminIncome =>
      _receipts.fold(0, (sum, r) => sum + r.adminFee);

  Future<void> init() async {
    _receipts = await _storage.loadReceipts();
    _products = await _storage.loadProducts();
    _settings = await _storage.loadSettings();
    _connectedPrinter = await _storage.loadSavedPrinter();
    _isPrinterConnected = false;
    _isLoaded = true;
    notifyListeners();

    // Auto-reconnect once on app startup (no aggressive periodic polling,
    // which causes some thermal printers to nudge/feed a few mm on reconnect).
    if (_connectedPrinter != null) {
      unawaited(reconnectSavedPrinter());
    }
  }

  /// Called when app returns to foreground (e.g. after turning Bluetooth back on).
  Future<void> onAppResumed() async {
    if (_suppressResumeReconnect) return;
    if (!_autoReconnectEnabled || _isReconnecting) return;
    if (_connectedPrinter == null) return;
    if (_isPrinterConnected) return;
    await reconnectSavedPrinter();
  }

  Future<bool> reconnectSavedPrinter() async {
    if (_isReconnecting) return false;
    final saved = _connectedPrinter;
    if (saved == null || saved.address.isEmpty) return false;

    _isReconnecting = true;
    try {
      final alreadyConnected = await _bluetooth.isConnected();
      if (alreadyConnected) {
        _isPrinterConnected = true;
        notifyListeners();
        return true;
      }

      final ok = await _bluetooth.connect(saved.address);
      _isPrinterConnected = ok;
      notifyListeners();
      return ok;
    } finally {
      _isReconnecting = false;
    }
  }

  Future<void> addReceipt(ReceiptRecord record) async {
    _receipts.insert(0, record);
    notifyListeners();
    await _storage.insertReceipt(record);
  }

  Future<void> deleteReceipt(String id) async {
    _receipts.removeWhere((r) => r.id == id);
    notifyListeners();
    await _storage.deleteReceipt(id);
  }

  Future<void> clearAllReceipts() async {
    _receipts.clear();
    notifyListeners();
    await _storage.clearReceipts();
  }

  Future<void> saveProduct(ProductItem product) async {
    final idx = _products.indexWhere((p) => p.id == product.id);
    if (idx >= 0) {
      _products[idx] = product;
    } else {
      _products.add(product);
    }
    _products.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    notifyListeners();
    await _storage.upsertProduct(product);
  }

  Future<void> deleteProduct(String id) async {
    _products.removeWhere((p) => p.id == id);
    notifyListeners();
    await _storage.deleteProduct(id);
  }

  Future<void> updateSettings(CounterSettings next) async {
    _settings = next;
    notifyListeners();
    await _storage.saveSettings(next);
  }

  Future<void> connectPrinter(PrinterDevice device) async {
    _connectedPrinter = device;
    _isPrinterConnected = true;
    _autoReconnectEnabled = true;
    if (_settings.paperWidthMm != device.paperWidthMm) {
      _settings = _settings.copyWith(paperWidthMm: device.paperWidthMm);
      await _storage.saveSettings(_settings);
    }
    notifyListeners();
    await _storage.savePrinter(device);
  }

  Future<void> disconnectPrinter() async {
    _autoReconnectEnabled = false;
    _isPrinterConnected = false;
    notifyListeners();
  }

  Future<void> forgetPrinter() async {
    _autoReconnectEnabled = false;
    _connectedPrinter = null;
    _isPrinterConnected = false;
    notifyListeners();
    await _storage.savePrinter(null);
  }
}
