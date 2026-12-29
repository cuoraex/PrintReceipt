import 'package:material_ui/material_ui.dart';

import '../controllers/app_controller.dart';
import '../models/receipt_record.dart';
import '../services/receipt_formatter.dart';
import '../theme/material3_theme.dart';
import '../widgets/m3_components.dart';
import 'receipt_preview_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _searchCtrl = TextEditingController();
  ReceiptType? _filterType;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material3Background(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          automaticallyImplyLeading: false,
          title: Text(
            'Semua Riwayat',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
              letterSpacing: -0.3,
            ),
          ),
          centerTitle: true,
        ),
        body: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final query = _searchCtrl.text.trim().toLowerCase();
            final filtered = widget.controller.receipts.where((r) {
              if (_filterType != null && r.type != _filterType) return false;
              if (query.isEmpty) return true;
              return r.title.toLowerCase().contains(query) ||
                  r.subtitle.toLowerCase().contains(query) ||
                  r.referenceNumber.toLowerCase().contains(query) ||
                  r.externalRef.toLowerCase().contains(query) ||
                  r.provider.toLowerCase().contains(query);
            }).toList();

            final totalAdmin = filtered.fold<int>(0, (sum, r) => sum + r.adminFee);

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
                  child: Column(
                    children: [
                      // Summary bar
                      M3Card(
                        borderRadius: 20,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Row(
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Total Transaksi',
                                  style: TextStyle(fontSize: 11.5, color: AppColors.inkSubtle),
                                ),
                                Text(
                                  '${filtered.length} Struk',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.ink,
                                  ),
                                ),
                              ],
                            ),
                            const Spacer(),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  'Total Biaya Admin',
                                  style: TextStyle(fontSize: 11.5, color: AppColors.inkSubtle),
                                ),
                                Text(
                                  ReceiptFormatter.rupiah(totalAdmin),
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.secondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      // Search box
                      M3TextField(
                        controller: _searchCtrl,
                        label: 'Cari transaksi',
                        hint: 'Nama, rekening, bank, atau no. ref...',
                        prefixIcon: Icons.search_rounded,
                        onChanged: (_) => setState(() {}),
                        suffix: _searchCtrl.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () => setState(() => _searchCtrl.clear()),
                              )
                            : null,
                      ),
                      const SizedBox(height: 10),
                      // Smooth sliding submenu filter switcher
                      M3SegmentedSwitch<ReceiptType?>(
                        values: const [
                          null,
                          ReceiptType.transfer,
                          ReceiptType.penjualan,
                          ReceiptType.tokenListrik,
                          ReceiptType.tagihan,
                        ],
                        selectedValue: _filterType,
                        labelBuilder: (type) => type?.shortLabel ?? 'Semua',
                        height: 40,
                        fontSize: 11.2,
                        horizontalPadding: 4,
                        onChanged: (type) => setState(() => _filterType = type),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: filtered.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.receipt_long_outlined, size: 46, color: AppColors.inkSubtle),
                              const SizedBox(height: 10),
                              Text(
                                'Belum ada riwayat yang cocok',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w400,
                                  color: AppColors.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 3),
                          itemBuilder: (context, index) {
                            final record = filtered[index];
                            return M3Card(
                              customBorderRadius:
                                  m3GroupBorderRadius(index, filtered.length),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              color: AppColors.surfaceContainerLow,
                              onTap: () {
                                Navigator.of(context).push(
                                  m3SlideRoute(
                                    ReceiptPreviewScreen(
                                      controller: widget.controller,
                                      record: record,
                                    ),
                                  ),
                                );
                              },
                              child: Row(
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
                                            fontSize: 14,
                                            fontWeight: FontWeight.w500,
                                            color: AppColors.ink,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          record.referenceNumber.isNotEmpty
                                              ? '${record.type.shortLabel} • ${record.referenceNumber} • ${ReceiptFormatter.dateTimeShort(record.createdAt)}'
                                              : '${record.type.shortLabel} • ${ReceiptFormatter.dateTimeShort(record.createdAt)}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: AppColors.inkSubtle,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        ReceiptFormatter.rupiah(record.total),
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w500,
                                          color: AppColors.ink,
                                        ),
                                      ),
                                      Text(
                                        '+${ReceiptFormatter.rupiah(record.adminFee, withSpace: false)}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w400,
                                          color: AppColors.emerald,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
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
