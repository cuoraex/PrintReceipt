import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../controllers/app_controller.dart';
import '../models/receipt_record.dart';
import '../services/receipt_formatter.dart';
import '../services/receipt_ocr_service.dart';
import '../theme/material3_theme.dart';
import '../widgets/m3_components.dart';
import 'home_screen.dart';
import 'printer_screen.dart';
import 'products_screen.dart';
import 'receipt_preview_screen.dart';
import 'settings_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.controller});

  final AppController controller;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  static const _shareChannel = MethodChannel('com.printreceipt/share');
  final _ocrService = const ReceiptOcrService();

  final _productsKey = GlobalKey<ProductsScreenState>();
  int _tabIndex = 0;
  int _prevIndex = 0;
  bool _wasPaused = false;
  bool _isHandlingShare = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _shareChannel.setMethodCallHandler((call) async {
      if (call.method == 'onSharedImage') {
        final path = call.arguments as String?;
        if (path != null && path.isNotEmpty) {
          await _handleIncomingSharedImage(path);
        }
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkPendingSharedImage();
    });
  }

  Future<void> _checkPendingSharedImage() async {
    try {
      final path =
          await _shareChannel.invokeMethod<String>('getPendingSharedImage');
      if (path != null && path.isNotEmpty && mounted) {
        await _handleIncomingSharedImage(path);
      }
    } catch (_) {
      // Ignore on unsupported platforms / unit tests.
    }
  }

  Future<void> _handleIncomingSharedImage(String imagePath) async {
    if (_isHandlingShare || !mounted) return;
    _isHandlingShare = true;
    try {
      final selectedType = await showModalBottomSheet<ReceiptType>(
        context: context,
        backgroundColor: Colors.transparent,
        builder: (ctx) => Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.outlineVariant,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Pilih Jenis Transaksi',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Gambar dari Share akan dibaca otomatis secara offline.',
                style: TextStyle(fontSize: 12.5, color: AppColors.inkMuted),
              ),
              const SizedBox(height: 14),
              for (final item in const [
                (
                  type: ReceiptType.transfer,
                  title: 'Bukti Transfer',
                  subtitle: 'Bank, VA, QRIS & e-wallet',
                  icon: Icons.swap_horiz_rounded,
                ),
                (
                  type: ReceiptType.tokenListrik,
                  title: 'Token Listrik PLN',
                  subtitle: 'Token 20 digit & daya/kWh',
                  icon: Icons.bolt_rounded,
                ),
                (
                  type: ReceiptType.tagihan,
                  title: 'Cetak Tagihan',
                  subtitle: 'PLN, BPJS, Telkom, PDAM, dll',
                  icon: Icons.receipt_long_rounded,
                ),
              ]) ...[
                M3Card(
                  borderRadius: 18,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  onTap: () => Navigator.of(ctx).pop(item.type),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: AppColors.limeContainer,
                        ),
                        child: Icon(
                          item.icon,
                          color: AppColors.secondary,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.ink,
                              ),
                            ),
                            Text(
                              item.subtitle,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.inkSubtle,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      );

      if (selectedType == null || !mounted) return;

      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => PopScope(
          canPop: false,
          child: Center(
            child: M3Card(
              borderRadius: 22,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: AppColors.secondary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    'Membaca screenshot...',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      ParsedReceiptData? parsed;
      try {
        parsed = await _ocrService.parseImageFile(imagePath, selectedType);
      } finally {
        if (mounted) {
          Navigator.of(context, rootNavigator: true).pop();
        }
      }

      if (!mounted) return;
      final duplicate =
          widget.controller.findDuplicateByExternalRef(parsed.referenceNumber);
      if (duplicate != null) {
        final proceed = await showDuplicateReceiptDialog(
          context,
          existingDate: ReceiptFormatter.dateTimeFull(duplicate.createdAt),
          existingTitle: duplicate.title,
          existingAmount: ReceiptFormatter.rupiah(duplicate.total),
          externalRef: parsed.referenceNumber,
        );
        if (!proceed || !mounted) return;
      }

      final settings = widget.controller.settings;
      final defaultAdmin =
          settings.resolveAdminFee(selectedType, parsed.amount);
      final now = DateTime.now();
      final ref = ReceiptFormatter.generateReceiptId(
        selectedType,
        existingIds: widget.controller.receipts.map((r) => r.referenceNumber),
      );
      final provider = parsed.provider.isNotEmpty
          ? parsed.provider
          : (selectedType == ReceiptType.tokenListrik
              ? 'PLN'
              : selectedType.shortLabel);
      final title = parsed.customerName.isNotEmpty
          ? '$provider • ${parsed.customerName}'
          : '$provider • ${ReceiptFormatter.rupiah(parsed.amount)}';

      final record = ReceiptRecord(
        id: now.microsecondsSinceEpoch.toString(),
        type: selectedType,
        createdAt: parsed.transactionDate ?? now,
        title: title,
        subtitle: parsed.accountNumber.isNotEmpty ? parsed.accountNumber : ref,
        amount: parsed.amount,
        adminFee: defaultAdmin,
        provider: parsed.provider,
        accountNumber: parsed.accountNumber,
        customerName: parsed.customerName,
        referenceNumber: ref,
        externalRef: parsed.referenceNumber,
        externalRefLabel: parsed.referenceLabel,
        tokenCode: parsed.tokenCode,
        kwhInfo: parsed.kwhInfo,
        idpel: parsed.idpel,
        notes: parsed.notes,
      );

      Navigator.of(context).push(
        m3SlideRoute(
          ReceiptPreviewScreen(
            controller: widget.controller,
            record: record,
            isNew: true,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membaca gambar yang dibagikan: $e')),
        );
      }
    } finally {
      _isHandlingShare = false;
      try {
        final f = File(imagePath);
        if (f.existsSync()) await f.delete();
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _wasPaused = true;
      widget.controller.onAppPaused();
    } else if (state == AppLifecycleState.resumed && _wasPaused) {
      _wasPaused = false;
      widget.controller.onAppResumed();
    }
  }

  void _selectTab(int next) {
    if (next == _tabIndex) return;
    setState(() {
      _prevIndex = _tabIndex;
      _tabIndex = next;
    });
  }

  Future<void> _minimizeApp() async {
    try {
      await const MethodChannel('com.printreceipt/theme')
          .invokeMethod<bool>('minimizeApp');
    } catch (_) {
      await SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final movingForward = _tabIndex >= _prevIndex;
    final pages = [
      HomeScreen(key: const ValueKey(0), controller: widget.controller),
      ProductsScreen(key: _productsKey, controller: widget.controller),
      PrinterScreen(key: const ValueKey(2), controller: widget.controller),
      SettingsScreen(key: const ValueKey(3), controller: widget.controller),
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final focus = FocusManager.instance.primaryFocus;
        final isEditingText = focus != null &&
            focus != FocusManager.instance.rootScope &&
            (focus.context?.widget is EditableText ||
                focus.context?.findAncestorWidgetOfExactType<EditableText>() !=
                    null);
        if (isEditingText) {
          focus.unfocus();
          return;
        }
        if (_tabIndex == 1 &&
            (_productsKey.currentState?.isSelecting ?? false)) {
          _productsKey.currentState!.exitSelection();
          return;
        }
        if (_tabIndex != 0) {
          _selectTab(0);
          return;
        }
        _minimizeApp();
      },
      child: Material3Background(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          extendBody: true,
          body: SafeArea(
            bottom: false,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) {
                final isIncoming = child.key == ValueKey(_tabIndex);
                final dir = movingForward ? 1.0 : -1.0;
                final beginOffset = isIncoming
                    ? Offset(0.28 * dir, 0)
                    : Offset(-0.28 * dir, 0);

                return SlideTransition(
                  position: Tween<Offset>(
                    begin: beginOffset,
                    end: Offset.zero,
                  ).animate(animation),
                  child: FadeTransition(
                    opacity: animation,
                    child: child,
                  ),
                );
              },
              child: pages[_tabIndex],
            ),
          ),
          bottomNavigationBar: M3FloatingNavBar(
            currentIndex: _tabIndex,
            onTap: _selectTab,
          ),
        ),
      ),
    );
  }
}
