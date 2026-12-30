import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../controllers/app_controller.dart';
import '../models/receipt_record.dart';
import '../services/receipt_formatter.dart';
import '../theme/material3_theme.dart';
import '../widgets/m3_components.dart';
import 'receipt_preview_screen.dart';

class SalesReceiptScreen extends StatefulWidget {
  const SalesReceiptScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<SalesReceiptScreen> createState() => _SalesReceiptScreenState();
}

class _HoldRepeatButton extends StatefulWidget {
  const _HoldRepeatButton({
    required this.icon,
    required this.enabled,
    required this.onStep,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onStep;

  @override
  State<_HoldRepeatButton> createState() => _HoldRepeatButtonState();
}

class _HoldRepeatButtonState extends State<_HoldRepeatButton> {
  Timer? _initialDelay;
  Timer? _repeatTimer;
  int _ticks = 0;

  void _stop() {
    _initialDelay?.cancel();
    _initialDelay = null;
    _repeatTimer?.cancel();
    _repeatTimer = null;
    _ticks = 0;
  }

  void _startHold() {
    if (!widget.enabled) return;
    _stop();
    widget.onStep();
    HapticFeedback.selectionClick();
    _initialDelay = Timer(const Duration(milliseconds: 300), () {
      _scheduleNextTick();
    });
  }

  void _scheduleNextTick() {
    if (!mounted || !widget.enabled) {
      _stop();
      return;
    }
    _ticks++;
    final intervalMs = _ticks > 20 ? 35 : (_ticks > 8 ? 65 : 105);
    _repeatTimer = Timer(Duration(milliseconds: intervalMs), () {
      if (!mounted || !widget.enabled) {
        _stop();
        return;
      }
      widget.onStep();
      _scheduleNextTick();
    });
  }

  @override
  void didUpdateWidget(covariant _HoldRepeatButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) _stop();
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.enabled ? (_) => _startHold() : null,
      onTapUp: (_) => _stop(),
      onTapCancel: _stop,
      child: Opacity(
        opacity: widget.enabled ? 1.0 : 0.4,
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.surfaceContainer,
            border: Border.all(color: AppColors.outlineVariant),
          ),
          child: Icon(
            widget.icon,
            size: 16,
            color: AppColors.ink,
          ),
        ),
      ),
    );
  }
}

class _SaleLine {
  _SaleLine({
    this.productId,
    required this.name,
    required this.price,
    this.qty = 1,
  });

  final String? productId;
  final String name;
  final int price;
  int qty;

  int get subtotal => price * qty;
}

class _SalesReceiptScreenState extends State<SalesReceiptScreen> {
  final List<_SaleLine> _lines = [];
  int? _openSwipeIndex;
  final _customerCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _tableCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  @override
  void dispose() {
    _customerCtrl.dispose();
    _phoneCtrl.dispose();
    _tableCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  int get _totalAmount => _lines.fold(0, (sum, l) => sum + l.subtotal);
  int get _totalQty => _lines.fold(0, (sum, l) => sum + l.qty);

  Future<void> _openAddProductSheet() async {
    final added = await showModalBottomSheet<_SaleLine>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddProductSheet(products: widget.controller.products),
    );
    if (added == null || !mounted) return;
    setState(() {
      if (added.productId != null) {
        final idx = _lines.indexWhere((l) => l.productId == added.productId);
        if (idx >= 0) {
          _lines[idx].qty += added.qty;
          return;
        }
      }
      _lines.add(added);
    });
  }

  Future<void> _confirmRemoveLine(int index) async {
    final line = _lines[index];
    final ok = await showDialog<bool>(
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
          'Hapus Produk?',
          style: TextStyle(color: AppColors.ink),
        ),
        content: Text(
          'Hapus "${line.name}" dari struk penjualan ini?',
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
    if (ok == true && mounted) {
      setState(() {
        _openSwipeIndex = null;
        _lines.removeAt(index);
      });
    }
  }

  void _openPreview() {
    if (_lines.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tambahkan minimal 1 produk terlebih dahulu.'),
        ),
      );
      return;
    }

    final now = DateTime.now();
    final ref = ReceiptFormatter.generateReceiptId(
      ReceiptType.penjualan,
      existingIds: widget.controller.receipts.map((r) => r.referenceNumber),
    );
    final customer = _customerCtrl.text.trim();
    final items = _lines
        .map(
          (l) => BillItem(
            name: l.name,
            qty: l.qty,
            price: l.price,
          ),
        )
        .toList();

    final title = customer.isNotEmpty
        ? 'Penjualan • $customer'
        : 'Penjualan • $_totalQty item';

    final record = ReceiptRecord(
      id: now.microsecondsSinceEpoch.toString(),
      type: ReceiptType.penjualan,
      createdAt: now,
      title: title,
      subtitle: '$_totalQty item terjual',
      amount: _totalAmount,
      adminFee: 0,
      provider: 'Penjualan',
      accountNumber: _phoneCtrl.text.trim(),
      customerName: customer,
      referenceNumber: ref,
      tokenCode: '',
      kwhInfo: _tableCtrl.text.trim(),
      notes: _notesCtrl.text.trim(),
      items: items,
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
  }

  @override
  Widget build(BuildContext context) {
    final bottomSafe = MediaQuery.paddingOf(context).bottom;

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
          title: const Text('Struk Penjualan'),
          centerTitle: true,
        ),
        body: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            return Stack(
              children: [
                ListView(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    6,
                    20,
                    (bottomSafe > 0 ? bottomSafe + 10 : 16) + 92,
                  ),
                  children: [
                    // Header + single Tambah Produk button
                    Row(
                      children: [
                        Text(
                          'Produk Terjual ($_totalQty)',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink,
                          ),
                        ),
                        const Spacer(),
                        M3Card(
                          borderRadius: 999,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          color: AppColors.isDark
                              ? AppColors.lime
                              : AppColors.darkCard,
                          borderColor:
                              AppColors.isDark ? AppColors.outline : null,
                          onTap: _openAddProductSheet,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.add_rounded,
                                size: 17,
                                color: AppColors.isDark
                                    ? AppColors.onLime
                                    : Colors.white,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Tambah Produk',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.isDark
                                      ? AppColors.onLime
                                      : Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    if (_lines.isEmpty)
                      M3Card(
                        borderRadius: 22,
                        padding: const EdgeInsets.symmetric(
                          vertical: 28,
                          horizontal: 18,
                        ),
                        color: AppColors.surfaceContainerLow,
                        borderColor: AppColors.outlineVariant,
                        child: Column(
                          children: [
                            Icon(
                              Icons.shopping_bag_outlined,
                              size: 38,
                              color: AppColors.inkSubtle,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Belum ada produk ditambahkan',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.inkMuted,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Tekan tombol "Tambah Produk" untuk mulai.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.inkSubtle,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Column(
                        children: List.generate(_lines.length, (i) {
                          final line = _lines[i];
                          final radius = m3GroupBorderRadius(i, _lines.length);
                          final isOpen = _openSwipeIndex == i;
                          return Padding(
                            padding: EdgeInsets.only(
                              bottom: i == _lines.length - 1 ? 0 : 4,
                            ),
                            child: M3SwipeToRevealDelete(
                              key: ValueKey('${line.name}_$i'),
                              borderRadius: radius,
                              isOpen: isOpen,
                              onOpenChanged: (open) {
                                setState(() {
                                  if (open) {
                                    _openSwipeIndex = i;
                                  } else if (_openSwipeIndex == i) {
                                    _openSwipeIndex = null;
                                  }
                                });
                              },
                              onDelete: () => _confirmRemoveLine(i),
                              child: M3Card(
                                customBorderRadius: radius,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 11,
                                ),
                                color: AppColors.surfaceContainerLow,
                                borderColor: AppColors.isDark
                                    ? AppColors.outlineVariant
                                    : null,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            line.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 13.8,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.ink,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${ReceiptFormatter.rupiah(line.price)} • Subtotal ${ReceiptFormatter.rupiah(line.subtotal)}',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: AppColors.inkSubtle,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    // Qty stepper (tap = ±1, press & hold = rapid repeat)
                                    _HoldRepeatButton(
                                      icon: Icons.remove_rounded,
                                      enabled: line.qty > 1,
                                      onStep: () {
                                        if (line.qty > 1) {
                                          setState(() => line.qty -= 1);
                                        }
                                      },
                                    ),
                                    SizedBox(
                                      width: 32,
                                      child: Text(
                                        '${line.qty}',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 13.2,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.ink,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                    _HoldRepeatButton(
                                      icon: Icons.add_rounded,
                                      enabled: true,
                                      onStep: () => setState(() => line.qty += 1),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    const SizedBox(height: 16),

                    M3Card(
                      borderRadius: 22,
                      color: AppColors.surfaceContainerLow,
                      borderColor: AppColors.outlineVariant,
                      child: Column(
                        children: [
                          M3TextField(
                            controller: _customerCtrl,
                            label: 'Nama Pembeli (Opsional)',
                            prefixIcon: Icons.person_outline_rounded,
                          ),
                          const SizedBox(height: 10),
                          M3TextField(
                            controller: _phoneCtrl,
                            label: 'No. HP (Opsional)',
                            prefixIcon: Icons.phone_outlined,
                            keyboardType: TextInputType.phone,
                          ),
                          const SizedBox(height: 10),
                          M3TextField(
                            controller: _tableCtrl,
                            label: 'No. Meja (Opsional)',
                            prefixIcon: Icons.table_restaurant_outlined,
                          ),
                          const SizedBox(height: 10),
                          M3TextField(
                            controller: _notesCtrl,
                            label: 'Catatan (Opsional)',
                            prefixIcon: Icons.notes_rounded,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // Floating bottom action bar (total + preview button)
                Positioned(
                  left: 18,
                  right: 18,
                  bottom: bottomSafe > 0 ? bottomSafe + 10 : 16,
                  child: Row(
                    children: [
                      M3Card(
                        borderRadius: 999,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        color: AppColors.darkCard,
                        borderColor: AppColors.isDark
                            ? AppColors.outlineVariant
                            : null,
                        elevation: 2,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Total',
                              style: TextStyle(
                                fontSize: 10,
                                color: Color(0xFFB5BECC),
                              ),
                            ),
                            Text(
                              ReceiptFormatter.rupiah(_totalAmount),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.lime,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: M3FilledButton(
                          label: 'Preview Struk',
                          icon: Icons.receipt_long_rounded,
                          color: AppColors.lime,
                          foregroundColor: AppColors.onLime,
                          borderColor: AppColors.outline,
                          onPressed: _openPreview,
                        ),
                      ),
                    ],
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

class _AddProductSheet extends StatefulWidget {
  const _AddProductSheet({required this.products});

  final List<ProductItem> products;

  @override
  State<_AddProductSheet> createState() => _AddProductSheetState();
}

class _AddProductSheetState extends State<_AddProductSheet> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _pickSaved(ProductItem p) {
    HapticFeedback.selectionClick();
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).pop(
      _SaleLine(
        productId: p.id,
        name: p.name,
        price: p.price,
        qty: 1,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final maxListHeight = MediaQuery.sizeOf(context).height * 0.55;
    final query = _searchCtrl.text.trim().toLowerCase();
    final filtered = query.isEmpty
        ? widget.products
        : widget.products
            .where((p) => p.name.toLowerCase().contains(query))
            .toList();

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
            'Pilih Produk',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 12),
          if (filtered.isEmpty)
            M3Card(
              borderRadius: 20,
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
              color: AppColors.surfaceContainerLow,
              borderColor: AppColors.outlineVariant,
              child: Column(
                children: [
                  Icon(
                    Icons.inventory_2_outlined,
                    size: 36,
                    color: AppColors.inkSubtle,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.products.isEmpty
                        ? 'Belum ada produk tersimpan'
                        : 'Produk tidak ditemukan',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    widget.products.isEmpty
                        ? 'Tambahkan produk terlebih dahulu di menu Produk.'
                        : 'Coba kata kunci pencarian lain.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.inkSubtle,
                    ),
                  ),
                ],
              ),
            )
          else
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxListHeight),
                child: ListView.separated(
                shrinkWrap: true,
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 4),
                itemBuilder: (context, i) {
                  final p = filtered[i];
                  return M3Card(
                    customBorderRadius: m3GroupBorderRadius(i, filtered.length),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    color: AppColors.surfaceContainerLow,
                    borderColor:
                        AppColors.isDark ? AppColors.outlineVariant : null,
                    onTap: () => _pickSaved(p),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(11),
                            color: AppColors.limeContainer,
                          ),
                          child: Icon(
                            Icons.inventory_2_outlined,
                            size: 19,
                            color: AppColors.secondary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${ReceiptFormatter.rupiah(p.price)} • Stok ${ReceiptFormatter.formatDigits(p.qty)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.inkSubtle,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.add_circle_rounded,
                          size: 22,
                          color: AppColors.isDark
                              ? AppColors.lime
                              : AppColors.secondary,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            ),
          if (widget.products.isNotEmpty) ...[
            const SizedBox(height: 12),
            M3TextField(
              controller: _searchCtrl,
              label: 'Cari produk',
              hint: 'Nama produk...',
              prefixIcon: Icons.search_rounded,
              onChanged: (_) => setState(() {}),
              suffix: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () => setState(() => _searchCtrl.clear()),
                    )
                  : null,
            ),
          ],
        ],
      ),
    );
  }
}
