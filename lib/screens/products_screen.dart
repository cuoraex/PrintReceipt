import 'package:material_ui/material_ui.dart';

import '../controllers/app_controller.dart';
import '../models/receipt_record.dart';
import '../services/receipt_formatter.dart';
import '../theme/material3_theme.dart';
import '../widgets/m3_components.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  final _searchCtrl = TextEditingController();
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

  void _toggleSelectAll(List<ProductItem> filtered) {
    final filteredIds = filtered.map((p) => p.id).toSet();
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
          'Hapus $count Produk?',
          style: TextStyle(color: AppColors.ink),
        ),
        content: Text(
          '$count produk terpilih akan dihapus permanen dari daftar.',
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
    if (ok != true || !mounted) return;
    final idsToDelete = _selectedIds.toList();
    setState(() {
      _selectedIds.clear();
      _openSwipeId = null;
    });
    for (final id in idsToDelete) {
      await widget.controller.deleteProduct(id);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$count produk dihapus.')),
    );
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openProductSheet({ProductItem? existing}) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _ProductFormSheet(
        controller: widget.controller,
        existing: existing,
      ),
    );
  }

  Future<void> _confirmDelete(ProductItem product) async {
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
          'Produk "${product.name}" akan dihapus dari daftar.',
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
    if (ok == true) {
      await widget.controller.deleteProduct(product.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Produk "${product.name}" dihapus.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final query = _searchCtrl.text.trim().toLowerCase();
        final all = widget.controller.products;
        final filtered = query.isEmpty
            ? all
            : all
                .where((p) => p.name.toLowerCase().contains(query))
                .toList();

        return PopScope(
          canPop: !_isSelecting,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _isSelecting) {
              _exitSelection();
            }
          },
          child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 114),
          children: [
            if (_isSelecting)
              Row(
                children: [
                  M3Card(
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
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${_selectedIds.length} Dipilih',
                      style: TextStyle(
                        fontSize: 23.4,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  Builder(
                    builder: (_) {
                      final filteredIds = filtered.map((p) => p.id).toSet();
                      final allSelected = filteredIds.isNotEmpty &&
                          filteredIds.every(_selectedIds.contains);
                      return M3Card(
                        borderRadius: 999,
                        padding: EdgeInsets.zero,
                        color: allSelected
                            ? AppColors.limeContainer
                            : AppColors.surfaceContainerLow,
                        borderColor:
                            allSelected ? AppColors.lime : AppColors.outline,
                        onTap: () => _toggleSelectAll(filtered),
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
                      );
                    },
                  ),
                  const SizedBox(width: 8),
                  M3Card(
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
                ],
              )
            else ...[
              Text(
                'Produk',
                style: TextStyle(
                  fontSize: 42,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                  letterSpacing: -0.9,
                  height: 1.05,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Kelola daftar produk & harga.',
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.inkSubtle,
                ),
              ),
            ],
            const SizedBox(height: 24),

            M3FilledButton(
              label: 'Tambah Produk',
              icon: Icons.add_rounded,
              color: AppColors.isDark ? AppColors.lime : AppColors.darkCard,
              foregroundColor:
                  AppColors.isDark ? AppColors.onLime : Colors.white,
              borderColor: AppColors.isDark ? AppColors.outline : null,
              onPressed: () => _openProductSheet(),
            ),
            const SizedBox(height: 16),

            if (all.isNotEmpty) ...[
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
              const SizedBox(height: 14),
            ],

            if (filtered.isEmpty)
              M3Card(
                borderRadius: 24,
                padding: const EdgeInsets.symmetric(
                  vertical: 34,
                  horizontal: 18,
                ),
                color: AppColors.surfaceContainerLow,
                borderColor: AppColors.outlineVariant,
                child: Column(
                  children: [
                    Icon(
                      Icons.inventory_2_outlined,
                      size: 40,
                      color: AppColors.inkSubtle,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      all.isEmpty
                          ? 'Belum ada produk tersimpan'
                          : 'Produk tidak ditemukan',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      all.isEmpty
                          ? 'Tekan tombol Tambah di kanan atas untuk mulai.'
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
              Column(
                children: List.generate(filtered.length, (i) {
                  final product = filtered[i];
                  final radius = m3GroupBorderRadius(i, filtered.length);
                  final isOpen = !_isSelecting && _openSwipeId == product.id;
                  final isSelected = _selectedIds.contains(product.id);
                  return Padding(
                    padding: EdgeInsets.only(
                      bottom: i == filtered.length - 1 ? 0 : 4,
                    ),
                    child: M3SwipeToRevealDelete(
                      key: ValueKey(product.id),
                      borderRadius: radius,
                      isOpen: isOpen,
                      enabled: !_isSelecting,
                      onOpenChanged: (open) {
                        setState(() {
                          if (open) {
                            _openSwipeId = product.id;
                          } else if (_openSwipeId == product.id) {
                            _openSwipeId = null;
                          }
                        });
                      },
                      onDelete: () {
                        setState(() => _openSwipeId = null);
                        _confirmDelete(product);
                      },
                      child: GestureDetector(
                        onLongPress: () => _toggleSelection(product.id),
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
                              : (AppColors.isDark
                                  ? AppColors.outlineVariant
                                  : null),
                          onTap: () {
                            if (_isSelecting) {
                              _toggleSelection(product.id);
                              return;
                            }
                            if (isOpen) {
                              setState(() => _openSwipeId = null);
                              return;
                            }
                            _openProductSheet(existing: product);
                          },
                          child: Row(
                            children: [
                              if (_isSelecting) ...[
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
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
                                borderRadius: BorderRadius.circular(13),
                                color: AppColors.limeContainer,
                              ),
                              child: Icon(
                                Icons.inventory_2_outlined,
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
                                    product.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14.2,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    ReceiptFormatter.rupiah(product.price),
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
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                color: product.qty > 0
                                    ? AppColors.limeContainer
                                    : AppColors.surfaceContainer,
                              ),
                              child: Text(
                                'Stok ${ReceiptFormatter.formatDigits(product.qty)}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: product.qty > 0
                                      ? AppColors.secondary
                                      : AppColors.inkMuted,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ProductFormSheet extends StatefulWidget {
  const _ProductFormSheet({
    required this.controller,
    this.existing,
  });

  final AppController controller;
  final ProductItem? existing;

  @override
  State<_ProductFormSheet> createState() => _ProductFormSheetState();
}

class _ProductFormSheetState extends State<_ProductFormSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _qtyCtrl;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _priceCtrl = TextEditingController(
      text: e != null && e.price > 0
          ? ReceiptFormatter.formatDigits(e.price)
          : '',
    );
    _qtyCtrl = TextEditingController(
      text: e != null && e.qty > 0 ? ReceiptFormatter.formatDigits(e.qty) : '',
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _qtyCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nama produk wajib diisi.')),
      );
      return;
    }

    final price = ReceiptFormatter.parseDigits(_priceCtrl.text);
    final qty = ReceiptFormatter.parseDigits(_qtyCtrl.text);

    FocusManager.instance.primaryFocus?.unfocus();
    final product = ProductItem(
      id: widget.existing?.id ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      name: name,
      price: price,
      qty: qty,
    );
    Navigator.of(context).pop();
    await widget.controller.saveProduct(product);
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
              isEdit ? 'Edit Produk' : 'Tambah Produk',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 14),
            M3TextField(
              controller: _nameCtrl,
              label: 'Nama Produk',
              hint: 'Contoh: Pulsa Telkomsel 10k',
              prefixIcon: Icons.inventory_2_outlined,
            ),
            const SizedBox(height: 12),
            M3TextField(
              controller: _priceCtrl,
              label: 'Harga (Rp.)',
              hint: '0',
              prefixIcon: Icons.payments_outlined,
              keyboardType: TextInputType.number,
              inputFormatters: const [ThousandsDotInputFormatter()],
            ),
            const SizedBox(height: 12),
            M3TextField(
              controller: _qtyCtrl,
              label: 'Stok (Opsional)',
              hint: '0',
              prefixIcon: Icons.layers_outlined,
              keyboardType: TextInputType.number,
              inputFormatters: const [ThousandsDotInputFormatter()],
            ),
            const SizedBox(height: 16),
            M3FilledButton(
              label: isEdit ? 'Simpan Perubahan' : 'Simpan Produk',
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
