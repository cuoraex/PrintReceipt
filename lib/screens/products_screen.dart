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

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 114),
          children: [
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
            const SizedBox(height: 24),

            M3FilledButton(
              label: 'Tambah Produk',
              icon: Icons.add_rounded,
              color: AppColors.lime,
              foregroundColor: AppColors.onLime,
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
                  return Padding(
                    padding: EdgeInsets.only(
                      bottom: i == filtered.length - 1 ? 0 : 4,
                    ),
                    child: M3Card(
                      customBorderRadius:
                          m3GroupBorderRadius(i, filtered.length),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      color: AppColors.surfaceContainerLow,
                      borderColor:
                          AppColors.isDark ? AppColors.outlineVariant : null,
                      onTap: () => _openProductSheet(existing: product),
                      child: Row(
                        children: [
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
                          M3Card(
                            borderRadius: 999,
                            padding: EdgeInsets.zero,
                            color: AppColors.isDark
                                ? AppColors.errorContainer
                                : const Color(0xFFFBD5D5),
                            onTap: () => _confirmDelete(product),
                            child: SizedBox(
                              width: 36,
                              height: 36,
                              child: Icon(
                                Icons.delete_outline_rounded,
                                size: 19,
                                color: AppColors.isDark
                                    ? AppColors.error
                                    : const Color(0xFFA61414),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
          ],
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
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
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

    FocusManager.instance.primaryFocus?.unfocus();
    final product = ProductItem(
      id: widget.existing?.id ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      name: name,
      price: price,
      qty: 0,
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
