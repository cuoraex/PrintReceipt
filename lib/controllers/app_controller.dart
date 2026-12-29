import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/receipt_record.dart';
import '../services/bluetooth_printer_service.dart';
import '../services/local_storage_service.dart';

/// Central offline state controller for PrintReceipt.
class AppController extends ChangeNotifier {
  static const _bluetoothChannel = MethodChannel('com.printreceipt/bluetooth');
  static const _filesChannel = MethodChannel('com.printreceipt/files');

  AppController({
    LocalStorageService? storage,
    BluetoothPrinterService? bluetooth,
  })  : _storage = storage ?? LocalStorageService(),
        _bluetooth = bluetooth ?? const BluetoothPrinterService() {
    _bluetoothChannel.setMethodCallHandler((call) async {
      if (call.method == 'onBluetoothStateChanged') {
        final enabled = call.arguments == true;
        await _onBluetoothStateChanged(enabled);
      }
    });
  }

  Future<void> _onBluetoothStateChanged(bool enabled) async {
    if (!enabled) {
      // Immediately clear stale connected status and close dead socket.
      _isPrinterConnected = false;
      notifyListeners();
      unawaited(_bluetooth.disconnect());
      return;
    }

    // Bluetooth turned back ON — try up to 3 times to re-establish a fresh
    // socket with the saved printer as Android's BT stack finishes waking up.
    if (!_autoReconnectEnabled || _connectedPrinter == null || _isReconnecting) {
      return;
    }
    for (final delayMs in const [1200, 1800, 2500]) {
      await Future<void>.delayed(Duration(milliseconds: delayMs));
      if (!_autoReconnectEnabled || _connectedPrinter == null) return;
      if (_isPrinterConnected) return;
      final ok = await reconnectSavedPrinter(forceFreshConnect: true);
      if (ok) return;
      final stillOn = await _bluetooth.isBluetoothEnabled();
      if (!stillOn) return;
    }
  }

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
  Timer? _autoBackupDebounce;
  bool _isRunningAutoBackup = false;
  bool _hasPendingAutoBackup = false;
  bool get isRunningAutoBackup => _isRunningAutoBackup;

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

    // Run daily auto backup if enabled and not yet backed up today.
    _maybeRunDailyAutoBackup();
  }

  /// Called when app moves to background/hidden: flush any pending auto backup.
  void onAppPaused() {
    if (!_settings.autoBackupEnabled || _settings.autoBackupTreeUri.isEmpty) {
      return;
    }
    if (_hasPendingAutoBackup) {
      _autoBackupDebounce?.cancel();
      _autoBackupDebounce = null;
      _hasPendingAutoBackup = false;
      unawaited(runAutoBackupNow());
    } else if (_settings.autoBackupFrequency == AutoBackupFrequency.daily) {
      _maybeRunDailyAutoBackup();
    }
  }

  /// Called when app returns from background (paused -> resumed).
  Future<void> onAppResumed() async {
    if (_suppressResumeReconnect) return;
    if (_isReconnecting || _connectedPrinter == null) return;

    final btEnabled = await _bluetooth.isBluetoothEnabled();
    if (!btEnabled) {
      if (_isPrinterConnected) {
        _isPrinterConnected = false;
        notifyListeners();
        unawaited(_bluetooth.disconnect());
      }
      return;
    }

    // If already connected and Bluetooth is still ON, do NOT probe the
    // RFCOMM socket or reconnect—some thermal printers nudge/feed paper
    // a few mm whenever the socket is probed or reconnected.
    if (_isPrinterConnected) return;

    if (_autoReconnectEnabled) {
      await reconnectSavedPrinter(forceFreshConnect: true);
    }
  }

  Future<bool> reconnectSavedPrinter({bool forceFreshConnect = false}) async {
    if (_isReconnecting) return false;
    final saved = _connectedPrinter;
    if (saved == null || saved.address.isEmpty) return false;

    _isReconnecting = true;
    try {
      final btEnabled = await _bluetooth.isBluetoothEnabled();
      if (!btEnabled) {
        _isPrinterConnected = false;
        notifyListeners();
        return false;
      }

      if (forceFreshConnect) {
        await _bluetooth.disconnect();
        await Future<void>.delayed(const Duration(milliseconds: 250));
      } else {
        final alreadyConnected = await _bluetooth.isConnected();
        if (alreadyConnected) {
          _isPrinterConnected = true;
          notifyListeners();
          return true;
        }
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
    _scheduleAutoBackup();
  }

  Future<void> deleteReceipt(String id) async {
    _receipts.removeWhere((r) => r.id == id);
    notifyListeners();
    await _storage.deleteReceipt(id);
    _scheduleAutoBackup();
  }

  Future<void> clearAllReceipts() async {
    _receipts.clear();
    notifyListeners();
    await _storage.clearReceipts();
    _scheduleAutoBackup();
  }

  /// Wipes all receipts, products, and resets settings to default WITHOUT
  /// overwriting the user's Auto Backup file with empty data.
  Future<void> clearAllData() async {
    _autoBackupDebounce?.cancel();
    _autoBackupDebounce = null;
    _hasPendingAutoBackup = false;
    _receipts.clear();
    _products.clear();
    _settings = const CounterSettings();
    notifyListeners();
    await _storage.clearAllData();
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
    _scheduleAutoBackup();
  }

  Future<void> deleteProduct(String id) async {
    _products.removeWhere((p) => p.id == id);
    notifyListeners();
    await _storage.deleteProduct(id);
    _scheduleAutoBackup();
  }

  Future<void> updateSettings(
    CounterSettings next, {
    bool triggerAutoBackup = true,
  }) async {
    _settings = next;
    notifyListeners();
    await _storage.saveSettings(next);
    if (triggerAutoBackup) {
      _scheduleAutoBackup();
    }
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

  Future<String> exportBackupJson() => _storage.exportBackupJson();

  Future<(int, int)> previewBackupCounts(String rawJson) async {
    final cleaned = rawJson.replaceFirst('\uFEFF', '').trim();
    final map = await _storage.parseBackupCounts(cleaned);
    return map;
  }

  Future<BackupImportResult> importBackupJson(String rawJson) async {
    final result = await _storage.importBackupJson(rawJson);
    _receipts = await _storage.loadReceipts();
    _products = await _storage.loadProducts();
    _settings = await _storage.loadSettings();
    notifyListeners();
    return result;
  }

  /// Opens Android's SAF folder picker, persists write permission, enables
  /// Auto Backup, and immediately runs an initial backup.
  Future<bool> pickAutoBackupFolder() async {
    setSuppressResumeReconnect(true);
    try {
      final raw = await _filesChannel
          .invokeMethod<Map<Object?, Object?>>('pickBackupFolder');
      if (raw == null) return false;
      final uri = raw['uri'] as String? ?? '';
      final label = raw['label'] as String? ?? 'Folder Pilihan';
      if (uri.isEmpty) return false;

      await updateSettings(
        _settings.copyWith(
          autoBackupEnabled: true,
          autoBackupTreeUri: uri,
          autoBackupFolderLabel: label,
          lastAutoBackupError: '',
        ),
        triggerAutoBackup: false,
      );
      await runAutoBackupNow();
      return true;
    } finally {
      Future<void>.delayed(const Duration(milliseconds: 800), () {
        setSuppressResumeReconnect(false);
      });
    }
  }

  void _scheduleAutoBackup() {
    if (!_settings.autoBackupEnabled || _settings.autoBackupTreeUri.isEmpty) {
      return;
    }
    if (_settings.autoBackupFrequency == AutoBackupFrequency.daily) {
      _maybeRunDailyAutoBackup();
      return;
    }
    // Debounce 6 seconds so rapid consecutive prints don't spam disk I/O.
    _hasPendingAutoBackup = true;
    _autoBackupDebounce?.cancel();
    _autoBackupDebounce = Timer(const Duration(seconds: 6), () {
      _hasPendingAutoBackup = false;
      unawaited(runAutoBackupNow());
    });
  }

  void _maybeRunDailyAutoBackup() {
    if (!_settings.autoBackupEnabled || _settings.autoBackupTreeUri.isEmpty) {
      return;
    }
    final last = DateTime.tryParse(_settings.lastAutoBackupAt);
    final now = DateTime.now();
    final alreadyToday = last != null &&
        last.year == now.year &&
        last.month == now.month &&
        last.day == now.day;
    if (!alreadyToday) {
      unawaited(runAutoBackupNow());
    }
  }

  Future<bool> runAutoBackupNow() async {
    if (_isRunningAutoBackup) return false;
    final treeUri = _settings.autoBackupTreeUri;
    if (!_settings.autoBackupEnabled || treeUri.isEmpty) return false;

    _isRunningAutoBackup = true;
    notifyListeners();
    try {
      final jsonStr = await _storage.exportBackupJson();
      final now = DateTime.now();

      await _filesChannel.invokeMethod<bool>(
        'writeAutoBackup',
        {
          'treeUri': treeUri,
          'content': jsonStr,
        },
      );

      await updateSettings(
        _settings.copyWith(
          lastAutoBackupAt: now.toIso8601String(),
          lastAutoBackupError: '',
        ),
        triggerAutoBackup: false,
      );
      return true;
    } on PlatformException catch (e) {
      await updateSettings(
        _settings.copyWith(
          lastAutoBackupError: e.message ??
              'Folder cadangan tidak dapat diakses. Pilih ulang folder.',
        ),
        triggerAutoBackup: false,
      );
      return false;
    } catch (e) {
      await updateSettings(
        _settings.copyWith(
          lastAutoBackupError: 'Gagal cadangkan otomatis: $e',
        ),
        triggerAutoBackup: false,
      );
      return false;
    } finally {
      _isRunningAutoBackup = false;
      notifyListeners();
    }
  }
}
