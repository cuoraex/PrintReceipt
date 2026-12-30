import 'package:material_ui/material_ui.dart';

import '../controllers/app_controller.dart';
import '../models/receipt_record.dart';
import '../services/receipt_formatter.dart';
import '../services/receipt_ocr_service.dart';
import '../theme/material3_theme.dart';
import '../widgets/m3_components.dart';
import 'history_screen.dart';
import 'receipt_preview_screen.dart';
import 'report_screen.dart';
import 'sales_receipt_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.controller,
  });

  final AppController controller;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _ocrService = const ReceiptOcrService();
  bool _isScanning = false;

  AppController get controller => widget.controller;

  Future<void> _openForm(BuildContext context, ReceiptType type) async {
    if (_isScanning) return;

    try {
      // Suppress Bluetooth probe/reconnect when returning from the Photo Picker.
      controller.setSuppressResumeReconnect(true);
      // Open gallery immediately with NO loading overlay.
      final imagePath = await _ocrService.pickImageFromGallery();
      if (!mounted || imagePath == null) return;

      // Show OCR loading indicator only after an image is chosen.
      setState(() => _isScanning = true);
      final parsed = await _ocrService.parseImageFile(imagePath, type);
      if (!mounted) return;

      final duplicate =
          controller.findDuplicateByExternalRef(parsed.referenceNumber);
      if (duplicate != null) {
        setState(() => _isScanning = false);
        final proceed = await showDuplicateReceiptDialog(
          this.context,
          existingDate: ReceiptFormatter.dateTimeFull(duplicate.createdAt),
          existingTitle: duplicate.title,
          existingAmount: ReceiptFormatter.rupiah(duplicate.total),
          externalRef: parsed.referenceNumber,
        );
        if (!proceed || !mounted) return;
      }

      final record = _buildRecordFromParsed(parsed, type);

      Navigator.of(this.context).push(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 420),
          reverseTransitionDuration: const Duration(milliseconds: 300),
          pageBuilder: (_, _, _) => ReceiptPreviewScreen(
            controller: controller,
            record: record,
            isNew: true,
          ),
          transitionsBuilder: (_, animation, _, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutQuart,
              reverseCurve: Curves.easeInCubic,
            );
            return SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 1.0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            );
          },
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(this.context).showSnackBar(
        SnackBar(content: Text('Gagal membaca screenshot: $e')),
      );
    } finally {
      Future<void>.delayed(const Duration(milliseconds: 800), () {
        controller.setSuppressResumeReconnect(false);
      });
      if (mounted) {
        setState(() => _isScanning = false);
      }
    }
  }

  ReceiptRecord _buildRecordFromParsed(
    ParsedReceiptData parsed,
    ReceiptType type,
  ) {
    final settings = controller.settings;
    final defaultAdmin = settings.resolveAdminFee(type, parsed.amount);

    final now = DateTime.now();
    final ref = ReceiptFormatter.generateReceiptId(
      type,
      existingIds: controller.receipts.map((r) => r.referenceNumber),
    );

    final provider = parsed.provider.isNotEmpty
        ? parsed.provider
        : (type == ReceiptType.tokenListrik ? 'PLN' : type.shortLabel);
    final title = parsed.customerName.isNotEmpty
        ? '$provider • ${parsed.customerName}'
        : '$provider • ${ReceiptFormatter.rupiah(parsed.amount)}';

    return ReceiptRecord(
      id: now.microsecondsSinceEpoch.toString(),
      type: type,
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
  }

  void _openAllHistory(BuildContext context) {
    Navigator.of(context).push(
      m3SlideRoute(HistoryScreen(controller: controller)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final recentFive = controller.receipts.take(5).toList();

        return Stack(
          children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 114),
              children: [
            // Clean minimal header (no copycat avatar circle)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PrintReceipt',
                  style: TextStyle(
                    fontSize: 42,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                    letterSpacing: -0.9,
                    height: 1.05,
                  ),
                ),
                if (controller.settings.storeName.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    controller.settings.storeName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      color: AppColors.inkSubtle,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 24),

            // Grouped Hero Card: Admin hari ini + Cetak Bukti Transfer (like Riwayat)
            M3Card(
              customBorderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
                bottom: Radius.circular(6),
              ),
              padding: const EdgeInsets.all(20),
              color: AppColors.darkCard,
              borderColor: AppColors.isDark ? AppColors.outlineVariant : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'Struk hari ini',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFFB5BECC),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          color: AppColors.darkCardSurface,
                        ),
                        child: Text(
                          ReceiptFormatter.dateShort(DateTime.now()),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFFE1E6EE),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(
                          '${controller.todayReceiptCount} struk',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w700,
                            color: AppColors.lime,
                            letterSpacing: -1.0,
                            height: 1.05,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        ReceiptFormatter.rupiah(controller.todayTotalIncome),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFE1E6EE),
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 3),

            // Joined split action row: Cetak Bukti Transfer + Cetak Struk Terjual
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: M3Card(
                      customBorderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(6),
                        topRight: Radius.circular(6),
                        bottomLeft: Radius.circular(28),
                        bottomRight: Radius.circular(6),
                      ),
                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                        horizontal: 10,
                      ),
                      color: AppColors.lime,
                      borderColor: AppColors.outline,
                      onTap: () => _openForm(context, ReceiptType.transfer),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.swap_horiz_rounded,
                            size: 19,
                            color: AppColors.onLime,
                          ),
                          SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Cetak Bukti\nTransfer',
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.2,
                                fontWeight: FontWeight.w600,
                                color: AppColors.onLime,
                                height: 1.15,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 3),
                  Expanded(
                    child: M3Card(
                      customBorderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(6),
                        topRight: Radius.circular(6),
                        bottomLeft: Radius.circular(6),
                        bottomRight: Radius.circular(28),
                      ),
                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                        horizontal: 10,
                      ),
                      color: AppColors.lime,
                      borderColor: AppColors.outline,
                      onTap: () {
                        Navigator.of(context).push(
                          m3SlideRoute(
                            SalesReceiptScreen(controller: controller),
                          ),
                        );
                      },
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.receipt_outlined,
                            size: 19,
                            color: AppColors.onLime,
                          ),
                          SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Cetak Struk\nPenjualan',
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.2,
                                fontWeight: FontWeight.w600,
                                color: AppColors.onLime,
                                height: 1.15,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Balanced 2-column white action cards (Token Listrik & Cetak Tagihan)
            Row(
              children: [
                Expanded(
                  child: _ActionTileCard(
                    title: 'Token Listrik',
                    subtitle: 'PLN 20 digit',
                    icon: Icons.bolt_rounded,
                    iconColor: AppColors.tertiary,
                    iconBg: AppColors.tertiaryContainer,
                    onTap: () => _openForm(context, ReceiptType.tokenListrik),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ActionTileCard(
                    title: 'Cetak Tagihan',
                    subtitle: 'PDAM, BPJS, dll',
                    icon: Icons.receipt_long_rounded,
                    iconColor: AppColors.secondary,
                    iconBg: AppColors.secondaryContainer,
                    onTap: () => _openForm(context, ReceiptType.tagihan),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Single unified stat bar with harmonious colored numbers
            M3Card(
              borderRadius: 20,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
              color: AppColors.surfaceContainerLow,
              borderColor: AppColors.outlineVariant,
              child: Row(
                children: [
                  Expanded(
                    child: _InlineMetric(
                      label: 'Transfer',
                      value:
                          '${controller.receipts.where((r) => r.type == ReceiptType.transfer).length}',
                      accentColor: AppColors.ink,
                    ),
                  ),
                  _VerticalSep(),
                  Expanded(
                    child: _InlineMetric(
                      label: 'Penjualan',
                      value:
                          '${controller.receipts.where((r) => r.type == ReceiptType.penjualan).length}',
                      accentColor: AppColors.isDark
                          ? AppColors.lime
                          : AppColors.secondary,
                    ),
                  ),
                  _VerticalSep(),
                  Expanded(
                    child: _InlineMetric(
                      label: 'Token PLN',
                      value:
                          '${controller.receipts.where((r) => r.type == ReceiptType.tokenListrik).length}',
                      accentColor: AppColors.tertiary,
                    ),
                  ),
                  _VerticalSep(),
                  Expanded(
                    child: _InlineMetric(
                      label: 'Tagihan',
                      value:
                          '${controller.receipts.where((r) => r.type == ReceiptType.tagihan).length}',
                      accentColor: AppColors.isDark
                          ? AppColors.lime
                          : AppColors.secondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Laporan Struk button (Harian / Mingguan / Bulanan)
            M3Card(
              borderRadius: 18,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              color: AppColors.surfaceContainerLow,
              borderColor: AppColors.outlineVariant,
              onTap: () {
                Navigator.of(context).push(
                  m3SlideRoute(ReportScreen(controller: controller)),
                );
              },
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(11),
                      color: AppColors.limeContainer,
                    ),
                    child: Icon(
                      Icons.bar_chart_rounded,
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
                          'Laporan Struk',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          'Harian • Mingguan • Bulanan',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.inkSubtle,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: AppColors.inkSubtle,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Riwayat Header + Lihat Semua button
            Row(
              children: [
                Text(
                  'Riwayat Terbaru',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: AppColors.ink,
                    letterSpacing: -0.2,
                  ),
                ),
                const Spacer(),
                M3Card(
                  borderRadius: 999,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  color: AppColors.limeContainer,
                  onTap: () => _openAllHistory(context),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Lihat Semua',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.onSecondaryContainer,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(Icons.chevron_right_rounded,
                          size: 15, color: AppColors.onSecondaryContainer),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Riwayat list (max 5 rows) — Android 16 grouped stack geometry
            if (recentFive.isEmpty)
              M3Card(
                borderRadius: 24,
                padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 18),
                color: AppColors.surfaceContainerLow,
                child: Column(
                  children: [
                    Icon(Icons.receipt_long_outlined, size: 38, color: AppColors.inkSubtle),
                    const SizedBox(height: 8),
                    Text(
                      'Belum ada riwayat cetak',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: AppColors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Mulai buat struk dari tombol di atas.',
                      style: TextStyle(fontSize: 12, color: AppColors.inkSubtle),
                    ),
                  ],
                ),
              )
            else
              Column(
                children: List.generate(recentFive.length, (i) {
                  final record = recentFive[i];
                  return Padding(
                    padding: EdgeInsets.only(bottom: i == recentFive.length - 1 ? 0 : 3),
                    child: M3Card(
                      customBorderRadius: m3GroupBorderRadius(i, recentFive.length),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      color: AppColors.surfaceContainerLow,
                      onTap: () {
                        Navigator.of(context).push(
                          m3SlideRoute(
                            ReceiptPreviewScreen(
                              controller: controller,
                              record: record,
                            ),
                          ),
                        );
                      },
                      child: _RecentRowContent(record: record),
                    ),
                  );
                }),
              ),
          ],
        ),
            if (_isScanning)
              Positioned.fill(
                child: ColoredBox(
                  color: Colors.black
                      .withValues(alpha: AppColors.isDark ? 0.55 : 0.32),
                  child: Center(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 40),
                      padding: const EdgeInsets.fromLTRB(28, 24, 28, 22),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: AppColors.outlineVariant),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.16),
                            blurRadius: 28,
                            offset: const Offset(0, 10),
                            spreadRadius: -8,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 36,
                            height: 36,
                            child: CircularProgressIndicator(
                              strokeWidth: 3,
                              color: AppColors.secondary,
                              backgroundColor: AppColors.limeContainer,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Membaca screenshot...',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Mohon tunggu sebentar',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.inkMuted,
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
    );
  }
}

class _ActionTileCard extends StatelessWidget {
  const _ActionTileCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return M3Card(
      borderRadius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      color: AppColors.surfaceContainerLow,
      borderColor: AppColors.outlineVariant,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              color: iconBg,
            ),
            child: Icon(icon, color: iconColor, size: 19),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.2,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.inkSubtle,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineMetric extends StatelessWidget {
  const _InlineMetric({
    required this.label,
    required this.value,
    this.accentColor,
  });

  final String label;
  final String value;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: accentColor ?? AppColors.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11.2,
            color: AppColors.inkSubtle,
          ),
        ),
      ],
    );
  }
}

class _VerticalSep extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 28,
      color: AppColors.outlineVariant,
    );
  }
}

class _RecentRowContent extends StatelessWidget {
  const _RecentRowContent({required this.record});

  final ReceiptRecord record;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: record.type.containerColor,
          ),
          child: Icon(record.type.icon, color: record.type.color, size: 21),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                record.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.8,
                  fontWeight: FontWeight.w500,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${record.type.shortLabel} • ${ReceiptFormatter.dateTimeShort(record.createdAt)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w400,
                  color: AppColors.inkSubtle,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          ReceiptFormatter.rupiah(record.total),
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            color: AppColors.ink,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
