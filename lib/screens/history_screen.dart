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
  String? _openSwipeId;
  final Set<String> _selectedIds = {};

  bool get _isSelecting => _selectedIds.isNotEmpty;

  void _toggleSelection(String id) {
    setState(() {
      _openSwipeId = null;
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _exitSelection() {
    setState(() => _selectedIds.clear());
  }

  List<ReceiptRecord> _filteredReceipts() {
    final query = _searchCtrl.text.trim().toLowerCase();
    return widget.controller.receipts.where((r) {
      if (_filterType != null && r.type != _filterType) return false;
      if (query.isEmpty) return true;
      return r.title.toLowerCase().contains(query) ||
          r.subtitle.toLowerCase().contains(query) ||
          r.referenceNumber.toLowerCase().contains(query) ||
          r.externalRef.toLowerCase().contains(query) ||
          r.provider.toLowerCase().contains(query);
    }).toList();
  }

  void _toggleSelectAll() {
    final filteredIds = _filteredReceipts().map((r) => r.id).toSet();
    final allSelected =
        filteredIds.isNotEmpty && filteredIds.every(_selectedIds.contains);
    setState(() {
      _openSwipeId = null;
      if (allSelected) {
        _selectedIds.removeAll(filteredIds);
      } else {
        _selectedIds.addAll(filteredIds);
      }
    });
  }

  Future<void> _confirmDeleteSelected() async {
    if (_selectedIds.isEmpty) return;
    final count = _selectedIds.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Hapus $count Transaksi?'),
        content: Text(
          '$count transaksi terpilih akan dihapus permanen dari riwayat.',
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
                    backgroundColor: AppColors.isDark
                        ? AppColors.errorContainer
                        : const Color(0xFFC62828),
                    foregroundColor: AppColors.isDark
                        ? AppColors.error
                        : Colors.white,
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
    if (confirmed != true || !mounted) return;
    final idsToDelete = _selectedIds.toList();
    setState(() {
      _selectedIds.clear();
      _openSwipeId = null;
    });
    for (final id in idsToDelete) {
      await widget.controller.deleteReceipt(id);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$count transaksi dihapus.')),
    );
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmDelete(ReceiptRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Hapus Transaksi?'),
        content: Text(
          'Hapus "${record.title}" (${ReceiptFormatter.rupiah(record.total)}) dari riwayat?',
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
                    backgroundColor: AppColors.isDark
                        ? AppColors.errorContainer
                        : const Color(0xFFC62828),
                    foregroundColor: AppColors.isDark
                        ? AppColors.error
                        : Colors.white,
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
    if (confirmed != true || !mounted) return;
    setState(() => _openSwipeId = null);
    await widget.controller.deleteReceipt(record.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Transaksi dihapus.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isSelecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isSelecting) {
          _exitSelection();
        }
      },
      child: Material3Background(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          automaticallyImplyLeading: false,
          leadingWidth: 56,
          leading: _isSelecting
              ? Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Center(
                    child: M3Card(
                      borderRadius: 999,
                      padding: EdgeInsets.zero,
                      color: AppColors.surfaceContainerLow,
                      borderColor: AppColors.outline,
                      onTap: _exitSelection,
                      child: SizedBox(
                        width: 40,
                        height: 40,
                        child: Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ),
                )
              : const M3BackButton(),
          title: Text(
            _isSelecting ? '${_selectedIds.length} Dipilih' : 'Semua Riwayat',
          ),
          centerTitle: true,
          actions: [
            if (_isSelecting) ...[
              Builder(
                builder: (_) {
                  final filteredIds =
                      _filteredReceipts().map((r) => r.id).toSet();
                  final allSelected = filteredIds.isNotEmpty &&
                      filteredIds.every(_selectedIds.contains);
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Center(
                      child: M3Card(
                        borderRadius: 999,
                        padding: EdgeInsets.zero,
                        color: allSelected
                            ? AppColors.limeContainer
                            : AppColors.surfaceContainerLow,
                        borderColor:
                            allSelected ? AppColors.lime : AppColors.outline,
                        onTap: _toggleSelectAll,
                        child: SizedBox(
                          width: 40,
                          height: 40,
                          child: Icon(
                            allSelected
                                ? Icons.deselect_rounded
                                : Icons.select_all_rounded,
                            size: 20,
                            color: allSelected
                                ? AppColors.secondary
                                : AppColors.ink,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(
                  child: M3Card(
                    borderRadius: 999,
                    padding: EdgeInsets.zero,
                    color: AppColors.isDark
                        ? AppColors.errorContainer
                        : const Color(0xFFB71C1C),
                    borderColor: Colors.transparent,
                    onTap: _confirmDeleteSelected,
                    child: SizedBox(
                      width: 40,
                      height: 40,
                      child: Icon(
                        Icons.delete_outline_rounded,
                        size: 20,
                        color: AppColors.isDark
                            ? AppColors.error
                            : Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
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
                            final radius =
                                m3GroupBorderRadius(index, filtered.length);
                            final isOpen = !_isSelecting && _openSwipeId == record.id;
                            final isSelected = _selectedIds.contains(record.id);
                            return M3SwipeToRevealDelete(
                              key: ValueKey(record.id),
                              borderRadius: radius,
                              isOpen: isOpen,
                              enabled: !_isSelecting,
                              onOpenChanged: (open) {
                                setState(() {
                                  if (open) {
                                    _openSwipeId = record.id;
                                  } else if (_openSwipeId == record.id) {
                                    _openSwipeId = null;
                                  }
                                });
                              },
                              onDelete: () => _confirmDelete(record),
                              child: GestureDetector(
                                onLongPress: () => _toggleSelection(record.id),
                                child: M3Card(
                                  customBorderRadius: radius,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  color: isSelected
                                      ? AppColors.limeContainer
                                      : AppColors.surfaceContainerLow,
                                  borderColor: isSelected
                                      ? AppColors.lime
                                      : null,
                                  onTap: () {
                                    if (_isSelecting) {
                                      _toggleSelection(record.id);
                                      return;
                                    }
                                    if (isOpen) {
                                      setState(() => _openSwipeId = null);
                                      return;
                                    }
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
                                      if (_isSelecting) ...[
                                        AnimatedContainer(
                                          duration:
                                              const Duration(milliseconds: 160),
                                          width: 24,
                                          height: 24,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: isSelected
                                                ? AppColors.lime
                                                : Colors.transparent,
                                            border: Border.all(
                                              color: isSelected
                                                  ? AppColors.lime
                                                  : AppColors.outline,
                                              width: 1.8,
                                            ),
                                          ),
                                          child: isSelected
                                              ? Icon(
                                                  Icons.check_rounded,
                                                  size: 15,
                                                  color: AppColors.onLime,
                                                )
                                              : null,
                                        ),
                                        const SizedBox(width: 10),
                                      ],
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
                                ),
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
      ),
    );
  }
}
