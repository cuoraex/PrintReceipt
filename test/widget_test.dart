import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:print_receipt/controllers/app_controller.dart';
import 'package:print_receipt/main.dart';
import 'package:print_receipt/models/receipt_record.dart';
import 'package:print_receipt/services/local_storage_service.dart';

class _InMemoryStorage extends LocalStorageService {
  final List<ReceiptRecord> _items = [];
  CounterSettings _settings = const CounterSettings();
  PrinterDevice? _printer;

  @override
  Future<List<ReceiptRecord>> loadReceipts() async => List.of(_items);

  @override
  Future<void> insertReceipt(ReceiptRecord record) async => _items.insert(0, record);

  @override
  Future<void> deleteReceipt(String id) async => _items.removeWhere((r) => r.id == id);

  @override
  Future<void> clearReceipts() async => _items.clear();

  @override
  Future<CounterSettings> loadSettings() async => _settings;

  @override
  Future<void> saveSettings(CounterSettings settings) async => _settings = settings;

  @override
  Future<PrinterDevice?> loadSavedPrinter() async => _printer;

  @override
  Future<void> savePrinter(PrinterDevice? printer) async => _printer = printer;
}

void main() {
  testWidgets('PrintReceipt home screen renders core actions and nav bar', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    final controller = AppController(storage: _InMemoryStorage());
    await controller.init();

    await tester.pumpWidget(PrintReceiptApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('PrintReceipt'), findsOneWidget);
    expect(find.text('Cetak Bukti Transfer'), findsOneWidget);
    expect(find.text('Token Listrik'), findsOneWidget);
    expect(find.text('Cetak Tagihan'), findsOneWidget);
    expect(find.text('Lihat Semua'), findsOneWidget);
    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text('Printer'), findsOneWidget);
    expect(find.text('Setelan'), findsOneWidget);
  });
}
