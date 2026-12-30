import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../controllers/app_controller.dart';
import '../models/receipt_record.dart';
import '../services/receipt_formatter.dart';
import '../services/receipt_ocr_service.dart';
import '../theme/material3_theme.dart';
import '../widgets/m3_components.dart';
import 'receipt_preview_screen.dart';

class ReceiptFormScreen extends StatefulWidget {
  const ReceiptFormScreen({
    super.key,
    required this.controller,
    required this.type,
    this.initialData,
  });

  final AppController controller;
  final ReceiptType type;
  final ParsedReceiptData? initialData;

  @override
  State<ReceiptFormScreen> createState() => _ReceiptFormScreenState();
}

class _ReceiptFormScreenState extends State<ReceiptFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _providerCtrl;
  late final TextEditingController _customerCtrl;
  late final TextEditingController _accountCtrl;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _adminCtrl;
  late final TextEditingController _refCtrl;
  late final TextEditingController _tokenCtrl;
  late final TextEditingController _kwhCtrl;
  late final TextEditingController _idpelCtrl;
  late final TextEditingController _notesCtrl;

  // Dynamic items for Tagihan
  final List<_EditableBillItem> _billItems = [];

  static const _banks = ['BCA', 'BRI', 'BNI', 'Mandiri', 'DANA', 'OVO', 'GoPay', 'ShopeePay'];
  static const _billProviders = ['PDAM', 'BPJS', 'IndiHome', 'Listrik Pascabayar', 'Multifinance', 'Belanja Konter'];
  static const _tokenNominals = [20000, 50000, 100000, 200000, 500000, 1000000];

  bool _adminManuallyEdited = false;

  void _syncAutoAdmin() {
    if (_adminManuallyEdited) return;
    final amount = ReceiptFormatter.parseDigits(_amountCtrl.text);
    final resolved =
        widget.controller.settings.resolveAdminFee(widget.type, amount);
    final nextText = resolved > 0 ? resolved.toString() : '0';
    if (_adminCtrl.text != nextText) {
      _adminCtrl.text = nextText;
    }
  }

  @override
  void initState() {
    super.initState();
    final settings = widget.controller.settings;
    final initialAmount = widget.initialData?.amount ?? 0;
    final defaultFee = settings.resolveAdminFee(widget.type, initialAmount);

    _providerCtrl = TextEditingController(
      text: widget.type == ReceiptType.tokenListrik ? 'PLN Prabayar' : '',
    );
    _customerCtrl = TextEditingController();
    _accountCtrl = TextEditingController();
    _amountCtrl = TextEditingController();
    _adminCtrl = TextEditingController(text: defaultFee.toString());
    _refCtrl = TextEditingController(text: _generateRef());
    _tokenCtrl = TextEditingController();
    _kwhCtrl = TextEditingController();
    _idpelCtrl = TextEditingController();
    _notesCtrl = TextEditingController();

    _amountCtrl.addListener(_syncAutoAdmin);
    _adminCtrl.addListener(() {
      if (_adminCtrl.selection.isValid && _adminCtrl.selection.baseOffset >= 0) {
        final expected = widget.controller.settings.resolveAdminFee(
          widget.type,
          ReceiptFormatter.parseDigits(_amountCtrl.text),
        );
        if (_adminCtrl.text != expected.toString()) {
          _adminManuallyEdited = true;
        }
      }
    });

    if (widget.type == ReceiptType.tagihan) {
      _billItems.add(_EditableBillItem());
    }

    if (widget.initialData != null) {
      _applyParsedData(widget.initialData!);
    }
  }

  void _applyParsedData(ParsedReceiptData data) {
    if (data.provider.isNotEmpty) {
      _providerCtrl.text = data.provider;
    }
    if (data.customerName.isNotEmpty) {
      _customerCtrl.text = data.customerName;
    }
    if (data.accountNumber.isNotEmpty) {
      _accountCtrl.text = data.accountNumber;
    }
    if (data.idpel.isNotEmpty) {
      _idpelCtrl.text = data.idpel;
    }
    if (data.amount > 0) {
      _amountCtrl.text = data.amount.toString();
      _syncAutoAdmin();
    }
    if (data.referenceNumber.isNotEmpty) {
      _refCtrl.text = data.referenceNumber;
    }
    if (data.tokenCode.isNotEmpty) {
      _tokenCtrl.text = ReceiptFormatter.formatTokenCode(data.tokenCode);
    }
    if (data.kwhInfo.isNotEmpty) {
      _kwhCtrl.text = data.kwhInfo;
    }
    if (data.notes.isNotEmpty) {
      _notesCtrl.text = data.notes;
    }
  }

  Future<void> _rescanFromGallery() async {
    widget.controller.setSuppressResumeReconnect(true);
    try {
      final parsed = await const ReceiptOcrService().pickAndParse(widget.type);
      if (!mounted || parsed == null) return;
      setState(() => _applyParsedData(parsed));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Data screenshot berhasil diperbarui.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membaca screenshot: $e')),
      );
    } finally {
      Future<void>.delayed(const Duration(milliseconds: 800), () {
        widget.controller.setSuppressResumeReconnect(false);
      });
    }
  }

  @override
  void dispose() {
    _providerCtrl.dispose();
    _customerCtrl.dispose();
    _accountCtrl.dispose();
    _amountCtrl.dispose();
    _adminCtrl.dispose();
    _refCtrl.dispose();
    _tokenCtrl.dispose();
    _kwhCtrl.dispose();
    _idpelCtrl.dispose();
    _notesCtrl.dispose();
    for (final item in _billItems) {
      item.dispose();
    }
    super.dispose();
  }

  String _generateRef() => ReceiptFormatter.generateReceiptId(
        widget.type,
        existingIds: widget.controller.receipts.map((r) => r.referenceNumber),
      );

  int get _computedAmount {
    if (widget.type == ReceiptType.tagihan) {
      final sumItems = _billItems.fold<int>(0, (sum, item) => sum + item.subtotal);
      if (sumItems > 0) return sumItems;
    }
    return ReceiptFormatter.parseDigits(_amountCtrl.text);
  }

  int get _computedAdmin => ReceiptFormatter.parseDigits(_adminCtrl.text);

  void _openPreview() {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final amount = _computedAmount;
    final admin = _computedAdmin;
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masukkan nominal / item tagihan terlebih dahulu.')),
      );
      return;
    }

    final items = widget.type == ReceiptType.tagihan
        ? _billItems
            .where((i) => i.nameCtrl.text.trim().isNotEmpty && i.price > 0)
            .map(
              (i) => BillItem(
                name: i.nameCtrl.text.trim(),
                qty: i.qty,
                price: i.price,
              ),
            )
            .toList()
        : const <BillItem>[];

    final customer = _customerCtrl.text.trim();
    final provider = _providerCtrl.text.trim();
    final account = _accountCtrl.text.trim();

    final title = switch (widget.type) {
      ReceiptType.transfer =>
        '${provider.isEmpty ? 'Transfer' : provider}${customer.isNotEmpty ? ' • $customer' : ''}',
      ReceiptType.penjualan =>
        'Penjualan${customer.isNotEmpty ? ' • $customer' : ' • ${ReceiptFormatter.rupiah(amount)}'}',
      ReceiptType.tokenListrik =>
        'PLN${customer.isNotEmpty ? ' • $customer' : ' • ${ReceiptFormatter.rupiah(amount)}'}',
      ReceiptType.tagihan =>
        '${provider.isEmpty ? 'Tagihan' : provider}${customer.isNotEmpty ? ' • $customer' : ''}',
    };

    final record = ReceiptRecord(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      type: widget.type,
      createdAt: DateTime.now(),
      title: title,
      subtitle: account.isNotEmpty ? account : _refCtrl.text.trim(),
      amount: amount,
      adminFee: admin,
      provider: provider,
      accountNumber: account,
      customerName: customer,
      referenceNumber: _refCtrl.text.trim(),
      tokenCode: _tokenCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
      kwhInfo: _kwhCtrl.text.trim(),
      idpel: _idpelCtrl.text.trim(),
      notes: _notesCtrl.text.trim(),
      items: items,
    );

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReceiptPreviewScreen(
          controller: widget.controller,
          record: record,
          isNew: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final type = widget.type;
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
          title: Text(type.label),
          centerTitle: true,
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: M3Card(
                borderRadius: 999,
                padding: const EdgeInsets.all(8),
                color: type.containerColor,
                onTap: _rescanFromGallery,
                child: Icon(
                  Icons.document_scanner_outlined,
                  size: 19,
                  color: type.color,
                ),
              ),
            ),
          ],
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 32),
            children: [
              // Accent banner
              M3Card(
                borderRadius: 22,
                padding: const EdgeInsets.all(14),
                color: type.color.withValues(alpha: 0.10),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: type.color,
                      ),
                      child: Icon(type.icon, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            type == ReceiptType.transfer
                                ? 'Scan & Cetak Bukti Transfer'
                                : type == ReceiptType.tokenListrik
                                    ? 'Cetak Token 20 Digit Jelas'
                                    : 'Rincian Tagihan & Belanja',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Data otomatis tersimpan ke riwayat lokal HP.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.inkSubtle,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Provider chips
              if (type == ReceiptType.transfer || type == ReceiptType.tagihan) ...[
                M3Card(
                  borderRadius: 24,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        type == ReceiptType.transfer
                            ? 'Pilih Bank / E-Wallet'
                            : 'Jenis Layanan / Tagihan',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: (type == ReceiptType.transfer ? _banks : _billProviders)
                            .map((name) {
                          final selected = _providerCtrl.text == name;
                          return ChoiceChip(
                            label: Text(name),
                            selected: selected,
                            onSelected: (_) {
                              HapticFeedback.selectionClick();
                              setState(() => _providerCtrl.text = name);
                            },
                            selectedColor: type.color.withValues(alpha: 0.18),
                            backgroundColor: Colors.white.withValues(alpha: 0.6),
                            side: BorderSide(
                              color: selected
                                  ? type.color.withValues(alpha: 0.6)
                                  : Colors.white.withValues(alpha: 0.85),
                            ),
                            labelStyle: TextStyle(
                              fontSize: 12.5,
                              fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                              color: selected ? type.color : AppColors.ink,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      M3TextField(
                        controller: _providerCtrl,
                        label: type == ReceiptType.transfer
                            ? 'Nama Bank / E-Wallet'
                            : 'Nama Layanan',
                        prefixIcon: Icons.account_balance_rounded,
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Main details card
              M3Card(
                borderRadius: 24,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    M3TextField(
                      controller: _accountCtrl,
                      label: switch (type) {
                        ReceiptType.transfer => 'Nomor Rekening / E-Wallet Tujuan',
                        ReceiptType.tokenListrik => 'Nomor Meter / ID Pelanggan PLN',
                        ReceiptType.tagihan => 'ID Pelanggan / Nomor Tagihan',
                        ReceiptType.penjualan => 'Nomor Referensi / Catatan',
                      },
                      hint: type == ReceiptType.tokenListrik
                          ? 'Contoh: 531209881234'
                          : 'Contoh: 5270198842',
                      prefixIcon: Icons.tag_rounded,
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 12),
                    M3TextField(
                      controller: _customerCtrl,
                      label: type == ReceiptType.transfer
                          ? 'Nama Penerima'
                          : 'Nama Pelanggan',
                      hint: 'Contoh: Budi Santoso',
                      prefixIcon: Icons.person_outline_rounded,
                    ),
                    if (type == ReceiptType.tokenListrik) ...[
                      const SizedBox(height: 12),
                      M3TextField(
                        controller: _idpelCtrl,
                        label: 'IDPEL (Opsional)',
                        hint: 'Contoh: 535312271708',
                        prefixIcon: Icons.badge_outlined,
                        keyboardType: TextInputType.number,
                      ),
                      const SizedBox(height: 12),
                      M3TextField(
                        controller: _tokenCtrl,
                        label: 'Kode Token (20 Digit)',
                        hint: '1234 5678 9012 3456 7890',
                        prefixIcon: Icons.bolt_rounded,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(20),
                          _TokenSpacingFormatter(),
                        ],
                        validator: (value) {
                          final digits = (value ?? '').replaceAll(RegExp(r'[^0-9]'), '');
                          if (digits.isEmpty) return 'Kode token wajib diisi';
                          if (digits.length < 16) return 'Periksa kembali digit token';
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      M3TextField(
                        controller: _kwhCtrl,
                        label: 'Daya / Jumlah kWh (Opsional)',
                        hint: 'Contoh: R1 / 900VA • 66.8 kWh',
                        prefixIcon: Icons.electric_meter_outlined,
                      ),
                    ],
                    const SizedBox(height: 12),
                    M3TextField(
                      controller: _refCtrl,
                      label: 'Nomor Referensi',
                      prefixIcon: Icons.confirmation_number_outlined,
                      suffix: IconButton(
                        tooltip: 'Acak ulang',
                        onPressed: () => setState(() => _refCtrl.text = _generateRef()),
                        icon: Icon(Icons.refresh_rounded, size: 19, color: AppColors.blue),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Itemized bill section for Tagihan
              if (type == ReceiptType.tagihan) ...[
                M3Card(
                  borderRadius: 24,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Rincian Item Tagihan (Opsional)',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: AppColors.ink,
                            ),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: () {
                              setState(() => _billItems.add(_EditableBillItem()));
                            },
                            icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                            label: const Text('Tambah'),
                          ),
                        ],
                      ),
                      for (int i = 0; i < _billItems.length; i++) ...[
                        if (i > 0) const SizedBox(height: 10),
                        _BillItemRow(
                          item: _billItems[i],
                          canDelete: _billItems.length > 1,
                          onChanged: () => setState(() {}),
                          onDelete: () {
                            setState(() {
                              final removed = _billItems.removeAt(i);
                              removed.dispose();
                            });
                          },
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Nominal & admin fee card
              M3Card(
                borderRadius: 24,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (type == ReceiptType.tokenListrik) ...[
                      Text(
                        'Nominal Token Cepat',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _tokenNominals.map((nom) {
                          final selected = ReceiptFormatter.parseDigits(_amountCtrl.text) == nom;
                          return ChoiceChip(
                            label: Text('${nom ~/ 1000}rb'),
                            selected: selected,
                            onSelected: (_) {
                              HapticFeedback.selectionClick();
                              setState(() => _amountCtrl.text =
                                  ReceiptFormatter.formatDigits(nom));
                            },
                            selectedColor: AppColors.orange.withValues(alpha: 0.18),
                            backgroundColor: Colors.white.withValues(alpha: 0.6),
                            side: BorderSide(
                              color: selected
                                  ? AppColors.orange.withValues(alpha: 0.6)
                                  : Colors.white.withValues(alpha: 0.85),
                            ),
                            labelStyle: TextStyle(
                              fontSize: 12.5,
                              fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                              color: selected ? AppColors.orange : AppColors.ink,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                    ],
                    M3TextField(
                      controller: _amountCtrl,
                      label: type == ReceiptType.tagihan
                          ? 'Total Tagihan Manual (jika tidak isi item)'
                          : 'Nominal Transaksi (Rp.)',
                      hint: 'Contoh: 150.000',
                      prefixIcon: Icons.payments_outlined,
                      keyboardType: TextInputType.number,
                      inputFormatters: const [ThousandsDotInputFormatter()],
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 12),
                    M3TextField(
                      controller: _adminCtrl,
                      label: 'Biaya Admin / Jasa Toko (Rp.)',
                      hint: 'Contoh: 3.000',
                      prefixIcon: Icons.add_card_rounded,
                      keyboardType: TextInputType.number,
                      inputFormatters: const [ThousandsDotInputFormatter()],
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 12),
                    M3TextField(
                      controller: _notesCtrl,
                      label: 'Catatan Tambahan (Opsional)',
                      hint: 'Contoh: Lunas / Bayar tunai',
                      prefixIcon: Icons.notes_rounded,
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        color: type.color.withValues(alpha: 0.08),
                        border: Border.all(
                          color: type.color.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Row(
                        children: [
                          Text(
                            'Total Bayar',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: AppColors.inkMuted,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            ReceiptFormatter.rupiah(_computedAmount + _computedAdmin),
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w500,
                              color: type.color,
                              letterSpacing: -0.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              M3FilledButton(
                label: 'Preview & Cetak Struk',
                icon: Icons.print_rounded,
                color: type.color,
                onPressed: _openPreview,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditableBillItem {
  final nameCtrl = TextEditingController();
  final qtyCtrl = TextEditingController(text: '1');
  final priceCtrl = TextEditingController();

  int get qty => ReceiptFormatter.parseDigits(qtyCtrl.text).clamp(1, 999);
  int get price => ReceiptFormatter.parseDigits(priceCtrl.text);
  int get subtotal => qty * price;

  void dispose() {
    nameCtrl.dispose();
    qtyCtrl.dispose();
    priceCtrl.dispose();
  }
}

class _BillItemRow extends StatelessWidget {
  const _BillItemRow({
    required this.item,
    required this.canDelete,
    required this.onChanged,
    required this.onDelete,
  });

  final _EditableBillItem item;
  final bool canDelete;
  final VoidCallback onChanged;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: Colors.white.withValues(alpha: 0.45),
        border: Border.all(color: Colors.white.withValues(alpha: 0.8)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: item.nameCtrl,
                  onChanged: (_) => onChanged(),
                  decoration: const InputDecoration(
                    hintText: 'Nama barang / tagihan',
                    isDense: true,
                    border: InputBorder.none,
                  ),
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
                ),
              ),
              if (canDelete)
                IconButton(
                  onPressed: onDelete,
                  icon: Icon(Icons.close_rounded, size: 18, color: AppColors.rose),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const Divider(height: 10),
          Row(
            children: [
              SizedBox(
                width: 68,
                child: TextField(
                  controller: item.qtyCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => onChanged(),
                  decoration: const InputDecoration(
                    labelText: 'Qty',
                    isDense: true,
                    border: InputBorder.none,
                  ),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: item.priceCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => onChanged(),
                  decoration: const InputDecoration(
                    labelText: 'Harga (Rp)',
                    isDense: true,
                    border: InputBorder.none,
                  ),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                ),
              ),
              Text(
                ReceiptFormatter.rupiah(item.subtotal),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.teal,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TokenSpacingFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final formatted = ReceiptFormatter.formatTokenCode(newValue.text);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
