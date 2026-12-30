import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../controllers/app_controller.dart';
import '../models/receipt_record.dart';
import '../services/bluetooth_printer_service.dart';
import '../services/receipt_formatter.dart';
import '../theme/material3_theme.dart';
import '../widgets/m3_components.dart';
import 'admin_fee_settings_screen.dart';

class ReceiptPreviewScreen extends StatefulWidget {
  const ReceiptPreviewScreen({
    super.key,
    required this.controller,
    required this.record,
    this.isNew = false,
  });

  final AppController controller;
  final ReceiptRecord record;
  final bool isNew;

  @override
  State<ReceiptPreviewScreen> createState() => _ReceiptPreviewScreenState();
}

class _ReceiptPreviewScreenState extends State<ReceiptPreviewScreen> {
  static const _filesChannel = MethodChannel('com.printreceipt/files');

  final GlobalKey _receiptBoundaryKey = GlobalKey();
  late ReceiptRecord _record;
  late bool _saved;
  bool _isExportingImage = false;
  bool _awaitingShareSave = false;

  int get _paperWidthMm => widget.controller.settings.paperWidthMm;

  @override
  void initState() {
    super.initState();
    _record = widget.record;
    _saved = !widget.isNew;
    _filesChannel.setMethodCallHandler((call) async {
      if (call.method == 'onShareTargetChosen' && _awaitingShareSave) {
        _awaitingShareSave = false;
        await _saveOrUpdate();
      }
    });
  }

  @override
  void dispose() {
    _awaitingShareSave = false;
    _filesChannel.setMethodCallHandler(null);
    super.dispose();
  }

  Future<void> _shareAsImage() async {
    if (_isExportingImage) return;
    FocusScope.of(context).unfocus();
    widget.controller.setSuppressResumeReconnect(true);
    setState(() => _isExportingImage = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary = _receiptBoundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return;

      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (byteData == null) return;

      final safeId = _record.referenceNumber.isNotEmpty
          ? _record.referenceNumber.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '')
          : _record.id;
      final file = File(
        '${Directory.systemTemp.path}${Platform.pathSeparator}struk_$safeId.png',
      );
      await file.writeAsBytes(byteData.buffer.asUint8List(), flush: true);

      _awaitingShareSave = true;
      await _filesChannel.invokeMethod<bool>(
        'shareImageFile',
        {
          'filePath': file.path,
          'title': 'Bagikan Struk',
        },
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membagikan gambar struk: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isExportingImage = false);
      }
      Future<void>.delayed(const Duration(milliseconds: 800), () {
        widget.controller.setSuppressResumeReconnect(false);
      });
    }
  }

  Future<void> _saveOrUpdate() async {
    if (!_saved) {
      await widget.controller.addReceipt(_record);
      await widget.controller.deductStockForReceipt(_record);
      if (mounted) {
        setState(() => _saved = true);
      }
      return;
    }
    // Replace existing record cleanly in controller/SQLite
    await widget.controller.deleteReceipt(_record.id);
    await widget.controller.addReceipt(_record);
  }

  void _updateRecord({
    String? provider,
    String? customerName,
    String? accountNumber,
    String? referenceNumber,
    String? externalRef,
    int? amount,
    int? adminFee,
    String? tokenCode,
    String? kwhInfo,
    String? idpel,
    String? notes,
  }) {
    final nextProvider = provider ?? _record.provider;
    final nextCustomer = customerName ?? _record.customerName;
    final nextAccount = accountNumber ?? _record.accountNumber;
    final nextRef = referenceNumber ?? _record.referenceNumber;
    final nextExternalRef = externalRef ?? _record.externalRef;
    final nextAmount = amount ?? _record.amount;
    final nextAdmin = adminFee ??
        (amount != null
            ? widget.controller.settings
                .resolveAdminFee(_record.type, nextAmount)
            : _record.adminFee);
    final nextToken = tokenCode ?? _record.tokenCode;
    final nextKwh = kwhInfo ?? _record.kwhInfo;
    final nextIdpel = idpel ?? _record.idpel;
    final nextNotes = notes ?? _record.notes;

    final labelProvider = nextProvider.isNotEmpty
        ? nextProvider
        : (_record.type == ReceiptType.tokenListrik ? 'PLN' : _record.type.shortLabel);
    final nextTitle = nextCustomer.isNotEmpty
        ? '$labelProvider • $nextCustomer'
        : '$labelProvider • ${ReceiptFormatter.rupiah(nextAmount)}';

    setState(() {
      _record = ReceiptRecord(
        id: _record.id,
        type: _record.type,
        createdAt: _record.createdAt,
        title: nextTitle,
        subtitle: nextAccount.isNotEmpty ? nextAccount : nextRef,
        amount: nextAmount,
        adminFee: nextAdmin,
        provider: nextProvider,
        accountNumber: nextAccount,
        customerName: nextCustomer,
        referenceNumber: nextRef,
        externalRef: nextExternalRef,
        externalRefLabel: _record.externalRefLabel,
        tokenCode: nextToken,
        kwhInfo: nextKwh,
        idpel: nextIdpel,
        notes: nextNotes,
        items: _record.items,
      );
    });
  }

  Future<void> _handlePrint() async {
    await _saveOrUpdate();
    if (!mounted) return;

    final printer = widget.controller.connectedPrinter;
    final isConnected = widget.controller.isPrinterConnected;
    if (!isConnected || printer == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Struk disimpan ke Riwayat. Hubungkan printer di tab Printer untuk mencetak.',
          ),
        ),
      );
      return;
    }

    final effectiveSettings = widget.controller.settings.copyWith(
      paperWidthMm: _paperWidthMm,
    );
    final ok = await const BluetoothPrinterService().printReceipt(
      _record,
      effectiveSettings,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Struk berhasil dikirim ke ${printer.name}.'
              : 'Gagal mencetak ke ${printer.name}. Periksa koneksi Bluetooth.',
        ),
      ),
    );
  }

  Future<void> _openHeaderSettingsSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _HeaderSettingsSheet(controller: widget.controller),
    );
    if (!mounted) return;
    final resolvedAdmin = widget.controller.settings
        .resolveAdminFee(_record.type, _record.amount);
    if (_record.adminFee != resolvedAdmin &&
        _record.type != ReceiptType.penjualan) {
      _updateRecord(adminFee: resolvedAdmin);
    }
  }

  Future<void> _handleDelete() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: AppColors.outlineVariant),
        ),
        icon: const Icon(
          Icons.warning_amber_rounded,
          color: Color(0xFFC62828),
          size: 32,
        ),
        title: Text(
          'Hapus Struk Ini?',
          style: TextStyle(color: AppColors.ink),
        ),
        content: Text(
          'Struk yang sudah dihapus tidak dapat dikembalikan.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.inkMuted),
        ),
        actions: [
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.surfaceContainer,
                    foregroundColor: AppColors.ink,
                    elevation: 0,
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Batal'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFC62828),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('Hapus'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    if (confirm != true) return;

    await widget.controller.deleteReceipt(_record.id);
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Struk dihapus dari riwayat.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final record = _record;
    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    final isKeyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Material3Background(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          automaticallyImplyLeading: false,
          leadingWidth: 56,
          leading: const M3BackButton(),
          title: const Text('Preview Struk'),
          centerTitle: true,
        ),
        body: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final settings = widget.controller.settings;
            final paperMm = _paperWidthMm;
            final cols = ReceiptFormatter.columnsForPaper(paperMm);
            final is80 = paperMm >= 80;
            final monoStyle = TextStyle(
              fontFamily: 'Google Sans Code',
              fontSize: is80 ? 12.8 : 13.6,
              height: 1.45,
              color: const Color(0xFF1E1B18),
              fontWeight: FontWeight.w400,
            );

            Widget buildPaper(bool exportMode) => _ExportModeScope(
                  isExporting: exportMode,
                  child: ClipPath(
                    clipper: const _ReceiptTearClipper(),
                    child: Container(
                      color: Colors.white,
                      padding: const EdgeInsets.fromLTRB(18, 30, 18, 32),
                      child: Column(
                        children: [
                                  // Optional receipt logo (grayscale thermal look)
                                  if (settings.showLogo &&
                                      settings.logoPath.isNotEmpty &&
                                      File(settings.logoPath).existsSync()) ...[
                                    ColorFiltered(
                                      colorFilter: const ColorFilter.matrix(
                                        <double>[
                                          0.2126, 0.7152, 0.0722, 0, 0,
                                          0.2126, 0.7152, 0.0722, 0, 0,
                                          0.2126, 0.7152, 0.0722, 0, 0,
                                          0,      0,      0,      1, 0,
                                        ],
                                      ),
                                      child: ConstrainedBox(
                                        constraints: BoxConstraints(
                                          maxWidth: (is80 ? 150 : 120) *
                                              settings.logoSize,
                                          maxHeight: 68 * settings.logoSize,
                                        ),
                                        child: Image.file(
                                          File(settings.logoPath),
                                          fit: BoxFit.contain,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                  ],

                                  // Bold store header (Sedang / Besar from Settings)
                                  if (settings.storeName.trim().isNotEmpty)
                                    Text(
                                      settings.storeName.toUpperCase(),
                                      textAlign: TextAlign.center,
                                      style: monoStyle.copyWith(
                                        fontSize: settings.storeNameSize ==
                                                StoreNameSize.large
                                            ? (is80 ? 22 : 21)
                                            : (is80 ? 16 : 15.5),
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.3,
                                      ),
                                    ),
                                  if (settings.storeAddress.trim().isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      settings.storeAddress,
                                      textAlign: TextAlign.center,
                                      style: monoStyle.copyWith(
                                        fontSize: is80 ? 11.5 : 12,
                                      ),
                                    ),
                                  ],
                                  if (settings.storePhone.trim().isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      'WA ${settings.storePhone}',
                                      textAlign: TextAlign.center,
                                      style: monoStyle.copyWith(
                                        fontSize: is80 ? 11.8 : 12.2,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 12),

                                  Text(
                                    ReceiptFormatter.dateTimeFull(
                                      record.createdAt,
                                    ),
                                    textAlign: TextAlign.center,
                                    style: monoStyle.copyWith(
                                      color: const Color(0xFF33302E),
                                    ),
                                  ),
                                  _DividerLine(style: monoStyle),

                                  if (record.type == ReceiptType.transfer) ...[
                                    if (record.provider.trim().isNotEmpty)
                                      _ReceiptRow(
                                        label: 'BANK',
                                        value: record.provider,
                                        rawValue: record.provider,
                                        style: monoStyle,
                                        onSave: (v) =>
                                            _updateRecord(provider: v),
                                      ),
                                    if (record.customerName.trim().isNotEmpty)
                                      _ReceiptRow(
                                        label: 'NAMA',
                                        value: record.customerName,
                                        rawValue: record.customerName,
                                        style: monoStyle,
                                        onSave: (v) =>
                                            _updateRecord(customerName: v),
                                      ),
                                    if (record.accountNumber.trim().isNotEmpty)
                                      _ReceiptRow(
                                        label: 'TUJUAN',
                                        value: record.accountNumber,
                                        rawValue: record.accountNumber,
                                        style: monoStyle,
                                        onSave: (v) =>
                                            _updateRecord(accountNumber: v),
                                      ),
                                    if (record.externalRef.trim().isNotEmpty)
                                      _ReceiptRow(
                                        label: record.externalRefLabel,
                                        value: record.externalRef,
                                        rawValue: record.externalRef,
                                        style: monoStyle,
                                        onSave: (v) =>
                                            _updateRecord(externalRef: v),
                                      ),
                                  ] else if (record.type ==
                                      ReceiptType.tokenListrik) ...[
                                    if (record.accountNumber.trim().isNotEmpty)
                                      _ReceiptRow(
                                        label: 'METER',
                                        value: record.accountNumber,
                                        rawValue: record.accountNumber,
                                        numericOnly: true,
                                        style: monoStyle,
                                        onSave: (v) =>
                                            _updateRecord(accountNumber: v),
                                      ),
                                    if (record.idpel.trim().isNotEmpty)
                                      _ReceiptRow(
                                        label: 'IDPEL',
                                        value: record.idpel,
                                        rawValue: record.idpel,
                                        style: monoStyle,
                                        onSave: (v) =>
                                            _updateRecord(idpel: v),
                                      ),
                                    if (record.customerName.trim().isNotEmpty)
                                      _ReceiptRow(
                                        label: 'NAMA',
                                        value: record.customerName,
                                        rawValue: record.customerName,
                                        style: monoStyle,
                                        onSave: (v) =>
                                            _updateRecord(customerName: v),
                                      ),
                                    if (record.kwhInfo.trim().isNotEmpty)
                                      _ReceiptRow(
                                        label: 'TRF/DAYA',
                                        value: record.kwhInfo,
                                        rawValue: record.kwhInfo,
                                        style: monoStyle,
                                        onSave: (v) =>
                                            _updateRecord(kwhInfo: v),
                                      ),
                                    if (record.tokenCode.trim().isNotEmpty) ...[
                                      _DividerLine(style: monoStyle),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 4,
                                        ),
                                        child: _InlineBoxEditor(
                                          displayText: _formatTokenTwoLines(
                                            record.tokenCode,
                                          ),
                                          rawValue: record.tokenCode,
                                          numericOnly: true,
                                          textAlign: TextAlign.center,
                                          style: monoStyle.copyWith(
                                            fontSize: is80 ? 28 : 29,
                                            fontWeight: FontWeight.w700,
                                            height: 1.35,
                                            letterSpacing: 0.6,
                                          ),
                                          onSave: (v) =>
                                              _updateRecord(tokenCode: v),
                                        ),
                                      ),
                                    ],
                                  ] else if (record.type ==
                                      ReceiptType.penjualan) ...[
                                    if (record.customerName.trim().isNotEmpty)
                                      _ReceiptRow(
                                        label: 'PEMBELI',
                                        value: record.customerName,
                                        rawValue: record.customerName,
                                        style: monoStyle,
                                        onSave: (v) =>
                                            _updateRecord(customerName: v),
                                      ),
                                    if (record.accountNumber.trim().isNotEmpty)
                                      _ReceiptRow(
                                        label: 'NO. HP',
                                        value: record.accountNumber,
                                        rawValue: record.accountNumber,
                                        style: monoStyle,
                                        onSave: (v) =>
                                            _updateRecord(accountNumber: v),
                                      ),
                                    if (record.kwhInfo.trim().isNotEmpty)
                                      _ReceiptRow(
                                        label: 'MEJA',
                                        value: record.kwhInfo,
                                        rawValue: record.kwhInfo,
                                        style: monoStyle,
                                        onSave: (v) =>
                                            _updateRecord(kwhInfo: v),
                                      ),
                                    if (record.items.isNotEmpty) ...[
                                      _DividerLine(style: monoStyle),
                                      for (final item in record.items)
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 2.5,
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                item.name,
                                                style: monoStyle.copyWith(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  Text(
                                                    '${item.qty} x ${ReceiptFormatter.rupiah(item.price)}',
                                                    style: monoStyle.copyWith(
                                                      color: const Color(
                                                        0xFF474340,
                                                      ),
                                                    ),
                                                  ),
                                                  Text(
                                                    ReceiptFormatter.rupiah(
                                                      item.subtotal,
                                                    ),
                                                    style: monoStyle,
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ] else ...[
                                    if (record.provider.trim().isNotEmpty)
                                      _ReceiptRow(
                                        label: 'LAYANAN',
                                        value: record.provider,
                                        rawValue: record.provider,
                                        style: monoStyle,
                                        onSave: (v) =>
                                            _updateRecord(provider: v),
                                      ),
                                    if (record.customerName.trim().isNotEmpty)
                                      _ReceiptRow(
                                        label: 'NAMA',
                                        value: record.customerName,
                                        rawValue: record.customerName,
                                        style: monoStyle,
                                        onSave: (v) =>
                                            _updateRecord(customerName: v),
                                      ),
                                    if (record.accountNumber.trim().isNotEmpty)
                                      _ReceiptRow(
                                        label: 'IDPEL',
                                        value: record.accountNumber,
                                        rawValue: record.accountNumber,
                                        style: monoStyle,
                                        onSave: (v) =>
                                            _updateRecord(accountNumber: v),
                                      ),
                                    if (record.kwhInfo.trim().isNotEmpty)
                                      _ReceiptRow(
                                        label: 'BL/TH',
                                        value: record.kwhInfo,
                                        rawValue: record.kwhInfo,
                                        style: monoStyle,
                                        onSave: (v) =>
                                            _updateRecord(kwhInfo: v),
                                      ),
                                    if (record.externalRef.trim().isNotEmpty)
                                      _ReceiptRow(
                                        label: record.externalRefLabel,
                                        value: record.externalRef,
                                        rawValue: record.externalRef,
                                        style: monoStyle,
                                        onSave: (v) =>
                                            _updateRecord(externalRef: v),
                                      ),
                                  ],

                                  _DividerLine(style: monoStyle),
                                  _ReceiptRow(
                                    label: record.type ==
                                            ReceiptType.tokenListrik
                                        ? 'NOM. TOKEN'
                                        : 'NOMINAL',
                                    value: ReceiptFormatter.rupiah(
                                      record.amount,
                                    ),
                                    rawValue: record.amount > 0
                                        ? ReceiptFormatter.formatDigits(
                                            record.amount,
                                          )
                                        : '',
                                    numericOnly: true,
                                    alignRight: true,
                                    style: monoStyle,
                                    onSave: (v) => _updateRecord(
                                      amount: ReceiptFormatter.parseDigits(v),
                                    ),
                                  ),
                                  if (settings.showAdmin)
                                    _ReceiptRow(
                                      label: 'ADMIN',
                                      value: ReceiptFormatter.rupiah(
                                        record.adminFee,
                                      ),
                                      rawValue: record.adminFee > 0
                                          ? ReceiptFormatter.formatDigits(
                                              record.adminFee,
                                            )
                                          : '',
                                      numericOnly: true,
                                      alignRight: true,
                                      style: monoStyle,
                                      onSave: (v) => _updateRecord(
                                        adminFee:
                                            ReceiptFormatter.parseDigits(v),
                                      ),
                                    ),
                                  _DividerLine(style: monoStyle),
                                  _ReceiptRow(
                                    label: 'TOTAL',
                                    value:
                                        ReceiptFormatter.rupiah(record.total),
                                    alignRight: true,
                                    style: monoStyle.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 6),

                                  // Notes (highlighted inline editor; hidden if empty when exporting PNG)
                                  if (!exportMode ||
                                      record.notes.trim().isNotEmpty)
                                    _InlineBoxEditor(
                                      displayText: record.notes.trim().isEmpty
                                          ? '+ Tambah catatan'
                                          : 'Catatan: ${record.notes.trim()}',
                                      rawValue: record.notes,
                                      isPlaceholder: record.notes.trim().isEmpty,
                                      textAlign: TextAlign.center,
                                      style: monoStyle.copyWith(
                                        fontSize: is80 ? 11.8 : 12.2,
                                      ),
                                      onSave: (v) => _updateRecord(notes: v),
                                    ),
                                  const SizedBox(height: 14),
                                  Text(
                                    '** TRANSAKSI BERHASIL **',
                                    textAlign: TextAlign.center,
                                    style: monoStyle.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (record.referenceNumber.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      'ID: ${record.referenceNumber}',
                                      textAlign: TextAlign.center,
                                      style: monoStyle.copyWith(
                                        fontSize: is80 ? 11.4 : 11.8,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );

            final exportWidth = is80 ? 360.0 : 316.0;

            return Stack(
              clipBehavior: Clip.none,
              children: [
                // Off-screen clean plain-text copy used only during PNG capture
                // so the visible preview NEVER flickers or jumps.
                if (_isExportingImage)
                  Positioned(
                    left: -2000,
                    top: 0,
                    child: SizedBox(
                      width: exportWidth,
                      child: RepaintBoundary(
                        key: _receiptBoundaryKey,
                        child: buildPaper(true),
                      ),
                    ),
                  ),
                ListView(
                  padding: EdgeInsets.fromLTRB(
                    18,
                    6,
                    18,
                    (bottomSafe > 0 ? bottomSafe + 10 : 16) + 84,
                  ),
                  children: [
                    // Read-only badge reflecting active paper width from Settings/Printer
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          color: AppColors.surfaceContainer,
                        ),
                        child: Text(
                          'Kertas ${paperMm}mm • $cols kolom',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.inkMuted,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Interactive tappable thermal receipt preview (always editable, never flickers)
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final targetWidth = is80
                            ? constraints.maxWidth
                            : (constraints.maxWidth * 0.86).clamp(260.0, 326.0);
                        return Center(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOutCubic,
                            width: targetWidth,
                            decoration: BoxDecoration(
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.08),
                                  blurRadius: 18,
                                  offset: const Offset(0, 8),
                                  spreadRadius: -6,
                                ),
                              ],
                            ),
                            child: buildPaper(false),
                          ),
                        );
                      },
                    ),
                  ],
                ),

              // Floating bottom action buttons — smoothly slide away while
              // keyboard is open and slide back up when dismissed.
              Positioned(
                left: 18,
                right: 18,
                bottom: bottomSafe > 0 ? bottomSafe + 10 : 16,
                child: IgnorePointer(
                  ignoring: isKeyboardOpen,
                  child: AnimatedSlide(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    offset: isKeyboardOpen
                        ? const Offset(0, 1.4)
                        : Offset.zero,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                      opacity: isKeyboardOpen ? 0.0 : 1.0,
                      child: Row(
                  children: [
                    if (_saved && !widget.isNew) ...[
                      M3Card(
                        borderRadius: 999,
                        padding: EdgeInsets.zero,
                        color: AppColors.isDark
                            ? AppColors.errorContainer
                            : const Color(0xFFFDECEC),
                        borderColor: (AppColors.isDark
                                ? AppColors.error
                                : const Color(0xFFC62828))
                            .withValues(alpha: 0.30),
                        elevation: 2,
                        onTap: _handleDelete,
                        child: SizedBox(
                          width: 52,
                          height: 52,
                          child: Icon(
                            Icons.delete_outline_rounded,
                            size: 22,
                            color: AppColors.isDark
                                ? AppColors.error
                                : const Color(0xFFB71C1C),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: M3FilledButton(
                        label: widget.controller.isPrinterConnected
                            ? 'Cetak Struk'
                            : 'Simpan & Cetak',
                        icon: Icons.print_rounded,
                        color: AppColors.lime,
                        foregroundColor: AppColors.onLime,
                        borderColor: AppColors.outline,
                        onPressed: _handlePrint,
                      ),
                    ),
                    const SizedBox(width: 10),
                    M3Card(
                      borderRadius: 999,
                      padding: EdgeInsets.zero,
                      color: AppColors.limeContainer,
                      borderColor: AppColors.outline,
                      elevation: 2,
                      onTap: _shareAsImage,
                      child: SizedBox(
                        width: 52,
                        height: 52,
                        child: _isExportingImage
                            ? Center(
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: AppColors.secondary,
                                  ),
                                ),
                              )
                            : Icon(
                                Icons.share_rounded,
                                size: 21,
                                color: AppColors.secondary,
                              ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    M3Card(
                      borderRadius: 999,
                      padding: EdgeInsets.zero,
                      color: AppColors.limeContainer,
                      borderColor: AppColors.outline,
                      elevation: 2,
                      onTap: _openHeaderSettingsSheet,
                      child: SizedBox(
                        width: 52,
                        height: 52,
                        child: Icon(
                          Icons.edit_outlined,
                          size: 21,
                          color: AppColors.secondary,
                        ),
                      ),
                    ),
                      ],
                    ),
                  ),
                ),
                ),
              ),
            ],
          );
          },
        ),
      ),
    );
  }
}

String _formatTokenTwoLines(String raw) {
  final formatted = ReceiptFormatter.formatTokenCode(raw);
  final groups = formatted.split(' ');
  if (groups.length <= 3) return formatted;
  return '${groups.take(3).join(' ')}\n${groups.skip(3).join(' ')}';
}

/// Cuts both top and bottom edges of the white paper into a realistic
/// zigzag thermal receipt tear.
class _ReceiptTearClipper extends CustomClipper<Path> {
  const _ReceiptTearClipper();

  @override
  Path getClip(Size size) {
    const toothHeight = 8.0;
    const toothWidth = 14.0;
    final teethCount = (size.width / toothWidth).ceil();
    final actualWidth = size.width / teethCount;

    final path = Path()..moveTo(0, toothHeight);

    // Top zigzag edge (left -> right)
    for (int i = 0; i < teethCount; i++) {
      final midX = (i + 0.5) * actualWidth;
      final endX = (i + 1) * actualWidth;
      path
        ..lineTo(midX, 0)
        ..lineTo(endX, toothHeight);
    }

    // Right edge down to bottom teeth
    path.lineTo(size.width, size.height - toothHeight);

    // Bottom zigzag edge (right -> left)
    for (int i = teethCount; i > 0; i--) {
      final midX = (i - 0.5) * actualWidth;
      final endX = (i - 1) * actualWidth;
      path
        ..lineTo(midX, size.height)
        ..lineTo(endX, size.height - toothHeight);
    }

    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant _ReceiptTearClipper oldClipper) => false;
}

class _ReceiptRow extends StatelessWidget {
  const _ReceiptRow({
    required this.label,
    required this.value,
    required this.style,
    this.rawValue,
    this.numericOnly = false,
    this.alignRight = false,
    this.onSave,
  });

  final String label;
  final String value;
  final String? rawValue;
  final TextStyle style;
  final bool numericOnly;
  final bool alignRight;
  final ValueChanged<String>? onSave;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (!alignRight) ...[
            SizedBox(
              width: 76,
              child: Text(label, style: style),
            ),
            Text(': ', style: style),
          ] else ...[
            SizedBox(
              width: 96,
              child: Text(label, style: style),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: onSave == null
                ? Text(
                    value,
                    textAlign: alignRight ? TextAlign.right : TextAlign.left,
                    style: style,
                  )
                : _InlineBoxEditor(
                    displayText: value,
                    rawValue: rawValue ?? value,
                    isPlaceholder: false,
                    numericOnly: numericOnly,
                    textAlign: alignRight ? TextAlign.right : TextAlign.left,
                    style: style,
                    onSave: onSave!,
                  ),
          ),
        ],
      ),
    );
  }
}

/// Inherited flag telling inline receipt editors to render as pure plain
/// text (no highlight box or border) during PNG export.
class _ExportModeScope extends InheritedWidget {
  const _ExportModeScope({
    required this.isExporting,
    required super.child,
  });

  final bool isExporting;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ExportModeScope>()?.isExporting ??
      false;

  @override
  bool updateShouldNotify(covariant _ExportModeScope oldWidget) =>
      oldWidget.isExporting != isExporting;
}

/// Framed inline editor: looks like a neat bordered box around the text on the
/// receipt, and turns directly into an auto-focused TextField when tapped.
class _InlineBoxEditor extends StatefulWidget {
  const _InlineBoxEditor({
    required this.displayText,
    required this.rawValue,
    required this.style,
    required this.onSave,
    this.isPlaceholder = false,
    this.numericOnly = false,
    this.textAlign = TextAlign.right,
  });

  final String displayText;
  final String rawValue;
  final TextStyle style;
  final ValueChanged<String> onSave;
  final bool isPlaceholder;
  final bool numericOnly;
  final TextAlign textAlign;

  @override
  State<_InlineBoxEditor> createState() => _InlineBoxEditorState();
}

class _InlineBoxEditorState extends State<_InlineBoxEditor> {
  bool _editing = false;
  late final TextEditingController _ctrl;
  late final FocusNode _focus;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.rawValue);
    _focus = FocusNode()..addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(covariant _InlineBoxEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_editing && oldWidget.rawValue != widget.rawValue) {
      _ctrl.text = widget.rawValue;
    }
  }

  void _onFocusChange() {
    if (!_focus.hasFocus && _editing) {
      _commit();
    }
  }

  void _startEdit() {
    HapticFeedback.selectionClick();
    _ctrl.text = widget.rawValue;
    _ctrl.selection = TextSelection.collapsed(offset: _ctrl.text.length);
    setState(() => _editing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focus.requestFocus();
      // Scroll the receipt smoothly upward after keyboard inset animates in.
      Future<void>.delayed(const Duration(milliseconds: 220), () {
        if (!mounted || !_editing) return;
        Scrollable.ensureVisible(
          context,
          alignment: 0.35,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
        );
      });
    });
  }

  void _commit() {
    final next = _ctrl.text.trim();
    setState(() => _editing = false);
    if (next != widget.rawValue) {
      widget.onSave(next);
    }
  }

  @override
  void dispose() {
    _focus
      ..removeListener(_onFocusChange)
      ..dispose();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_editing) {
      return Container(
        decoration: BoxDecoration(
          color: AppColors.primaryContainer.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.primary, width: 1.4),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        child: TextField(
          controller: _ctrl,
          focusNode: _focus,
          scrollPadding: const EdgeInsets.only(bottom: 120),
          textAlign: widget.textAlign,
          keyboardType:
              widget.numericOnly ? TextInputType.number : TextInputType.text,
          inputFormatters: widget.numericOnly
              ? const [ThousandsDotInputFormatter()]
              : null,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _commit(),
          onTapOutside: (_) => _focus.unfocus(),
          style: widget.style.copyWith(color: const Color(0xFF1E1B18)),
          decoration: const InputDecoration(
            isDense: true,
            contentPadding: EdgeInsets.zero,
            border: InputBorder.none,
          ),
        ),
      );
    }

    if (_ExportModeScope.of(context)) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 1),
        child: Text(
          widget.isPlaceholder ? '' : widget.displayText,
          textAlign: widget.textAlign,
          style: widget.style.copyWith(
            color: const Color(0xFF1E1B18),
          ),
        ),
      );
    }

    return GestureDetector(
      onTap: _startEdit,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        decoration: BoxDecoration(
          // Soft subtle highlight (just like the reference screenshot — no box border)
          color: const Color(0xFFECEEF3),
          borderRadius: BorderRadius.circular(3),
          border: Border(
            bottom: BorderSide(
              color: const Color(0xFF94A3B8).withValues(alpha: 0.45),
              width: 1.0,
            ),
          ),
        ),
        child: Text(
          widget.displayText,
          textAlign: widget.textAlign,
          style: widget.style.copyWith(
            color: widget.isPlaceholder
                ? AppColors.inkSubtle
                : const Color(0xFF1E1B18),
          ),
        ),
      ),
    );
  }
}

class _HeaderSettingsSheet extends StatefulWidget {
  const _HeaderSettingsSheet({required this.controller});

  final AppController controller;

  @override
  State<_HeaderSettingsSheet> createState() => _HeaderSettingsSheetState();
}

class _HeaderSettingsSheetState extends State<_HeaderSettingsSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _phoneCtrl;
  late double _logoSize;
  late bool _showLogo;
  late StoreNameSize _nameSize;

  @override
  void initState() {
    super.initState();
    final s = widget.controller.settings;
    _nameCtrl = TextEditingController(text: s.storeName);
    _addressCtrl = TextEditingController(text: s.storeAddress);
    _phoneCtrl = TextEditingController(text: s.storePhone);
    _logoSize = s.logoSize;
    _showLogo = s.showLogo;
    _nameSize = s.storeNameSize;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveAndClose() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final next = widget.controller.settings.copyWith(
      storeName: _nameCtrl.text.trim(),
      storeAddress: _addressCtrl.text.trim(),
      storePhone: _phoneCtrl.text.trim(),
      logoSize: _logoSize,
      showLogo: _showLogo,
      storeNameSize: _nameSize,
    );
    Navigator.of(context).pop();
    await widget.controller.updateSettings(next);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final percent = (_logoSize * 100).round();

    return Container(
      margin: EdgeInsets.fromLTRB(
        14,
        0,
        14,
        bottomInset + (safeBottom > 0 ? safeBottom + 10 : 14),
      ),
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 24,
            offset: const Offset(0, 8),
            spreadRadius: -6,
          ),
        ],
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.outlineVariant,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Edit Header Struk',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Text(
                  'Ukuran Logo di Struk',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.inkMuted,
                  ),
                ),
                const Spacer(),
                Text(
                  '$percent%',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.isDark
                        ? AppColors.lime
                        : AppColors.outline,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Text(
                  'Kecil',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.inkSubtle,
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: _logoSize.clamp(0.5, 1.5),
                    min: 0.5,
                    max: 1.5,
                    divisions: 10,
                    onChanged: (v) {
                      setState(() => _logoSize = v);
                      widget.controller.updateSettings(
                        widget.controller.settings.copyWith(logoSize: v),
                      );
                    },
                  ),
                ),
                Text(
                  'Besar',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.inkSubtle,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Tampilkan Logo di Struk',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.inkMuted,
                    ),
                  ),
                ),
                Switch(
                  value: _showLogo,
                  activeThumbColor: AppColors.onLime,
                  activeTrackColor: AppColors.lime,
                  onChanged: (v) {
                    setState(() => _showLogo = v);
                    widget.controller.updateSettings(
                      widget.controller.settings.copyWith(showLogo: v),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 10),
            M3TextField(
              controller: _nameCtrl,
              label: 'Nama Toko',
              prefixIcon: Icons.badge_outlined,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  'Ukuran Nama Toko',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.inkMuted,
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: 158,
                  child: M3SegmentedSwitch<StoreNameSize>(
                    values: StoreNameSize.values,
                    selectedValue: _nameSize,
                    labelBuilder: (s) => s.label,
                    height: 36,
                    onChanged: (s) {
                      setState(() => _nameSize = s);
                      widget.controller.updateSettings(
                        widget.controller.settings.copyWith(storeNameSize: s),
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            M3TextField(
              controller: _addressCtrl,
              label: 'Alamat',
              prefixIcon: Icons.location_on_outlined,
            ),
            const SizedBox(height: 10),
            M3TextField(
              controller: _phoneCtrl,
              label: 'No. HP / WhatsApp',
              prefixIcon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 12),
            ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) {
                final s = widget.controller.settings;
                return M3Card(
                  borderRadius: 18,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  color: AppColors.surfaceContainerLow,
                  onTap: () {
                    Navigator.of(context).push(
                      m3SlideRoute(
                        AdminFeeSettingsScreen(controller: widget.controller),
                      ),
                    );
                  },
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.limeContainer,
                        ),
                        child: Icon(
                          Icons.payments_outlined,
                          color: AppColors.secondary,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Ubah Biaya Admin',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      Switch(
                        value: s.showAdmin,
                        onChanged: (v) async {
                          await widget.controller.updateSettings(
                            s.copyWith(showAdmin: v),
                          );
                        },
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.inkSubtle,
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
            M3FilledButton(
              label: 'Simpan Perubahan',
              icon: Icons.check_rounded,
              color: AppColors.isDark ? AppColors.lime : AppColors.darkCard,
              foregroundColor:
                  AppColors.isDark ? AppColors.onLime : Colors.white,
              onPressed: _saveAndClose,
            ),
          ],
        ),
      ),
    );
  }
}

class _DividerLine extends StatelessWidget {
  const _DividerLine({
    required this.style,
  });

  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(
        '-' * 60,
        maxLines: 1,
        overflow: TextOverflow.clip,
        style: style.copyWith(color: AppColors.inkSubtle),
      ),
    );
  }
}
