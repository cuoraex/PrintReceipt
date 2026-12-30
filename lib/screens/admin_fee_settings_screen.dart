import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../controllers/app_controller.dart';
import '../models/receipt_record.dart';
import '../services/receipt_formatter.dart';
import '../theme/material3_theme.dart';
import '../widgets/m3_components.dart';

class AdminFeeSettingsScreen extends StatefulWidget {
  const AdminFeeSettingsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<AdminFeeSettingsScreen> createState() => _AdminFeeSettingsScreenState();
}

class _AdminFeeSettingsScreenState extends State<AdminFeeSettingsScreen> {
  late final TextEditingController _feeTokenCtrl;
  late final TextEditingController _feeBillCtrl;
  Timer? _autoSaveDebounce;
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

  void _toggleSelectAll() {
    final ids =
        widget.controller.settings.adminFeeTiers.map((t) => t.id).toSet();
    final allSelected = ids.isNotEmpty && ids.every(_selectedIds.contains);
    setState(() {
      _openSwipeId = null;
      if (allSelected) {
        _selectedIds.removeAll(ids);
      } else {
        _selectedIds.addAll(ids);
      }
    });
  }

  Future<void> _confirmDeleteTier(AdminFeeTier tier) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Hapus Rentang Admin?'),
        content: Text(
          'Hapus aturan ${ReceiptFormatter.rupiah(tier.minAmount)} – ${ReceiptFormatter.rupiah(tier.maxAmount)}?',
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
    if (ok != true || !mounted) return;
    setState(() => _openSwipeId = null);
    await _deleteTier(tier);
  }

  Future<void> _confirmDeleteSelected() async {
    if (_selectedIds.isEmpty) return;
    final count = _selectedIds.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Hapus $count Rentang Admin?'),
        content: Text(
          '$count aturan biaya admin terpilih akan dihapus.',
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
    if (ok != true || !mounted) return;
    final idsToDelete = Set<String>.from(_selectedIds);
    setState(() {
      _selectedIds.clear();
      _openSwipeId = null;
    });
    final current = widget.controller.settings.adminFeeTiers
        .where((t) => !idsToDelete.contains(t.id))
        .toList();
    await widget.controller.updateSettings(
      widget.controller.settings.copyWith(adminFeeTiers: current),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$count rentang biaya admin dihapus.')),
    );
  }

  @override
  void initState() {
    super.initState();
    final s = widget.controller.settings;
    _feeTokenCtrl = TextEditingController(
      text: s.defaultTokenFee > 0
          ? ReceiptFormatter.formatDigits(s.defaultTokenFee)
          : '',
    );
    _feeBillCtrl = TextEditingController(
      text: s.defaultBillFee > 0
          ? ReceiptFormatter.formatDigits(s.defaultBillFee)
          : '',
    );

    for (final ctrl in [_feeTokenCtrl, _feeBillCtrl]) {
      ctrl.addListener(_scheduleAutoSave);
    }
  }

  @override
  void dispose() {
    final hadPending = _autoSaveDebounce?.isActive ?? false;
    _autoSaveDebounce?.cancel();
    if (hadPending) {
      unawaited(_persistFixedFees());
    }
    _feeTokenCtrl.dispose();
    _feeBillCtrl.dispose();
    super.dispose();
  }

  void _scheduleAutoSave() {
    _autoSaveDebounce?.cancel();
    _autoSaveDebounce = Timer(const Duration(milliseconds: 500), () {
      unawaited(_persistFixedFees());
    });
  }

  Future<void> _persistFixedFees() async {
    final s = widget.controller.settings;
    final nextToken = ReceiptFormatter.parseDigits(_feeTokenCtrl.text);
    final nextBill = ReceiptFormatter.parseDigits(_feeBillCtrl.text);
    if (nextToken == s.defaultTokenFee && nextBill == s.defaultBillFee) {
      return;
    }
    await widget.controller.updateSettings(
      s.copyWith(
        defaultTokenFee: nextToken,
        defaultBillFee: nextBill,
      ),
    );
  }

  Future<void> _openTierSheet({AdminFeeTier? existing}) async {
    final result = await showModalBottomSheet<AdminFeeTier>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _AdminTierFormSheet(existing: existing),
    );
    if (result == null) return;

    final current = List<AdminFeeTier>.from(
      widget.controller.settings.adminFeeTiers,
    );
    final idx = current.indexWhere((t) => t.id == result.id);
    if (idx >= 0) {
      current[idx] = result;
    } else {
      current.add(result);
    }
    current.sort((a, b) => a.minAmount.compareTo(b.minAmount));

    await widget.controller.updateSettings(
      widget.controller.settings.copyWith(adminFeeTiers: current),
    );
  }

  Future<void> _deleteTier(AdminFeeTier tier) async {
    final current = widget.controller.settings.adminFeeTiers
        .where((t) => t.id != tier.id)
        .toList();
    await widget.controller.updateSettings(
      widget.controller.settings.copyWith(adminFeeTiers: current),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Rentang biaya admin dihapus.')),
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
              _isSelecting ? '${_selectedIds.length} Dipilih' : 'Biaya Admin',
            ),
            centerTitle: true,
            actions: [
              if (_isSelecting) ...[
                Builder(
                  builder: (_) {
                    final ids = widget.controller.settings.adminFeeTiers
                        .map((t) => t.id)
                        .toSet();
                    final allSelected =
                        ids.isNotEmpty && ids.every(_selectedIds.contains);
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
            final s = widget.controller.settings;
            final tiers = s.adminFeeTiers;

            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 32),
              children: [
                // 1. Admin Tetap (Token Listrik & Cetak Tagihan)
                            M3Card(
                              borderRadius: 24,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Admin Tetap — Token & Tagihan',
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Nominal flat, otomatis terisi untuk Token Listrik dan Cetak Tagihan.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.inkMuted,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  M3TextField(
                                    controller: _feeTokenCtrl,
                                    label: 'Admin Token Listrik',
                                    hint: '0',
                                    prefixIcon: Icons.bolt_rounded,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: const [
                                      ThousandsDotInputFormatter(),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  M3TextField(
                                    controller: _feeBillCtrl,
                                    label: 'Admin Tagihan',
                                    hint: '0',
                                    prefixIcon: Icons.receipt_long_rounded,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: const [
                                      ThousandsDotInputFormatter(),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),

                            // 2. Admin Dinamis (Khusus Bukti Transfer)
                            Padding(
                              padding: const EdgeInsets.only(left: 4, bottom: 8),
                              child: Text(
                                'Admin Dinamis — Bukti Transfer',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.ink,
                                ),
                              ),
                            ),
                            M3Card(
                              borderRadius: 22,
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(10),
                                      color: AppColors.limeContainer,
                                    ),
                                    child: Icon(
                                      Icons.auto_awesome_outlined,
                                      size: 18,
                                      color: AppColors.secondary,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Atur biaya admin transfer berdasarkan rentang nominal:',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w500,
                                            height: 1.35,
                                            color: AppColors.ink,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          '• Rp. 10.000 – Rp. 250.000  →  Rp. 5.000\n'
                                          '• Rp. 251.000 – Rp. 1.000.000  →  Rp. 10.000',
                                          style: TextStyle(
                                            fontSize: 11.8,
                                            height: 1.5,
                                              color: AppColors.inkMuted,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              if (tiers.isEmpty)
                                SizedBox(
                                  width: double.infinity,
                                  child: M3Card(
                                    borderRadius: 22,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                      vertical: 30,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        Container(
                                          width: 56,
                                          height: 56,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: AppColors.primaryContainer,
                                          ),
                                          child: Icon(
                                            Icons.layers_outlined,
                                            size: 28,
                                            color: AppColors.inkMuted,
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          'Belum ada rentang admin dinamis',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.ink,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Tekan tombol di bawah untuk menambah aturan.',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 12.2,
                                            color: AppColors.inkMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              else
                                for (int i = 0; i < tiers.length; i++) ...[
                                  if (i > 0) const SizedBox(height: 3),
                                  M3SwipeToRevealDelete(
                                    key: ValueKey(tiers[i].id),
                                    borderRadius: m3GroupBorderRadius(
                                      i,
                                      tiers.length,
                                    ),
                                    isOpen: !_isSelecting &&
                                        _openSwipeId == tiers[i].id,
                                    enabled: !_isSelecting,
                                    onOpenChanged: (open) {
                                      setState(() {
                                        if (open) {
                                          _openSwipeId = tiers[i].id;
                                        } else if (_openSwipeId ==
                                            tiers[i].id) {
                                          _openSwipeId = null;
                                        }
                                      });
                                    },
                                    onDelete: () =>
                                        _confirmDeleteTier(tiers[i]),
                                    child: GestureDetector(
                                      onLongPress: () =>
                                          _toggleSelection(tiers[i].id),
                                      child: M3Card(
                                        customBorderRadius: m3GroupBorderRadius(
                                          i,
                                          tiers.length,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 12,
                                        ),
                                        color: _selectedIds
                                                .contains(tiers[i].id)
                                            ? AppColors.limeContainer
                                            : AppColors.surfaceContainerLow,
                                        borderColor: _selectedIds
                                                .contains(tiers[i].id)
                                            ? AppColors.lime
                                            : null,
                                        onTap: () {
                                          if (_isSelecting) {
                                            _toggleSelection(tiers[i].id);
                                            return;
                                          }
                                          if (_openSwipeId == tiers[i].id) {
                                            setState(
                                              () => _openSwipeId = null,
                                            );
                                            return;
                                          }
                                          _openTierSheet(existing: tiers[i]);
                                        },
                                        child: Row(
                                          children: [
                                            if (_isSelecting) ...[
                                              AnimatedContainer(
                                                duration: const Duration(
                                                  milliseconds: 160,
                                                ),
                                                width: 24,
                                                height: 24,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: _selectedIds
                                                          .contains(tiers[i].id)
                                                      ? AppColors.lime
                                                      : Colors.transparent,
                                                  border: Border.all(
                                                    color: _selectedIds.contains(
                                                            tiers[i].id)
                                                        ? AppColors.lime
                                                        : AppColors.outline,
                                                    width: 1.8,
                                                  ),
                                                ),
                                                child: _selectedIds
                                                        .contains(tiers[i].id)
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
                                              width: 40,
                                              height: 40,
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                                color: AppColors.limeContainer,
                                              ),
                                              child: Icon(
                                                Icons.tune_rounded,
                                                color: AppColors.secondary,
                                                size: 20,
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    '${ReceiptFormatter.rupiah(tiers[i].minAmount)} – ${ReceiptFormatter.rupiah(tiers[i].maxAmount)}',
                                                    style: TextStyle(
                                                      fontSize: 13.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: AppColors.ink,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    'Admin: ${ReceiptFormatter.rupiah(tiers[i].fee)}',
                                                    style: TextStyle(
                                                      fontSize: 12.2,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      color:
                                                          AppColors.secondary,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              const SizedBox(height: 14),
                              M3FilledButton(
                                label: 'Tambah Rentang Admin',
                                icon: Icons.add_rounded,
                                color: AppColors.lime,
                                foregroundColor: AppColors.onLime,
                                onPressed: () => _openTierSheet(),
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

class _AdminTierFormSheet extends StatefulWidget {
  const _AdminTierFormSheet({this.existing});

  final AdminFeeTier? existing;

  @override
  State<_AdminTierFormSheet> createState() => _AdminTierFormSheetState();
}

class _AdminTierFormSheetState extends State<_AdminTierFormSheet> {
  late final TextEditingController _minCtrl;
  late final TextEditingController _maxCtrl;
  late final TextEditingController _feeCtrl;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _minCtrl = TextEditingController(
      text: e != null && e.minAmount > 0
          ? ReceiptFormatter.formatDigits(e.minAmount)
          : '',
    );
    _maxCtrl = TextEditingController(
      text: e != null && e.maxAmount > 0
          ? ReceiptFormatter.formatDigits(e.maxAmount)
          : '',
    );
    _feeCtrl = TextEditingController(
      text: e != null && e.fee > 0
          ? ReceiptFormatter.formatDigits(e.fee)
          : '',
    );
  }

  @override
  void dispose() {
    _minCtrl.dispose();
    _maxCtrl.dispose();
    _feeCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final minVal = ReceiptFormatter.parseDigits(_minCtrl.text);
    final maxVal = ReceiptFormatter.parseDigits(_maxCtrl.text);
    final feeVal = ReceiptFormatter.parseDigits(_feeCtrl.text);

    if (maxVal <= 0 || maxVal < minVal) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nominal maksimal harus lebih besar dari minimal.'),
        ),
      );
      return;
    }

    Navigator.of(context).pop(
      AdminFeeTier(
        id: widget.existing?.id ??
            DateTime.now().microsecondsSinceEpoch.toString(),
        minAmount: minVal,
        maxAmount: maxVal,
        fee: feeVal,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final isEdit = widget.existing != null;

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
              isEdit ? 'Edit Rentang Admin' : 'Tambah Rentang Admin',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 14),
            M3TextField(
              controller: _minCtrl,
              label: 'Nominal Transaksi Minimal (Rp)',
              hint: 'Contoh: 10.000',
              prefixIcon: Icons.arrow_downward_rounded,
              keyboardType: TextInputType.number,
              inputFormatters: const [ThousandsDotInputFormatter()],
            ),
            const SizedBox(height: 12),
            M3TextField(
              controller: _maxCtrl,
              label: 'Nominal Transaksi Maksimal (Rp)',
              hint: 'Contoh: 250.000',
              prefixIcon: Icons.arrow_upward_rounded,
              keyboardType: TextInputType.number,
              inputFormatters: const [ThousandsDotInputFormatter()],
            ),
            const SizedBox(height: 12),
            M3TextField(
              controller: _feeCtrl,
              label: 'Biaya Admin (Rp)',
              hint: 'Contoh: 5.000',
              prefixIcon: Icons.payments_outlined,
              keyboardType: TextInputType.number,
              inputFormatters: const [ThousandsDotInputFormatter()],
            ),
            const SizedBox(height: 16),
            M3FilledButton(
              label: isEdit ? 'Simpan Perubahan' : 'Tambahkan Aturan',
              icon: Icons.check_rounded,
              color: AppColors.lime,
              foregroundColor: AppColors.onLime,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
