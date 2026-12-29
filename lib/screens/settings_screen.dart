import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../controllers/app_controller.dart';
import '../models/receipt_record.dart';
import '../services/receipt_formatter.dart';
import '../theme/material3_theme.dart';
import '../widgets/m3_components.dart';
import 'about_screen.dart';
import 'admin_fee_settings_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _footerCtrl;
  late final TextEditingController _feeTransferCtrl;
  late final TextEditingController _feeTokenCtrl;
  late final TextEditingController _feeBillCtrl;

  @override
  void initState() {
    super.initState();
    final s = widget.controller.settings;
    _nameCtrl = TextEditingController(text: s.storeName);
    _addressCtrl = TextEditingController(text: s.storeAddress);
    _phoneCtrl = TextEditingController(text: s.storePhone);
    _footerCtrl = TextEditingController(text: s.footerNote);
    _feeTransferCtrl = TextEditingController(text: s.defaultTransferFee.toString());
    _feeTokenCtrl = TextEditingController(text: s.defaultTokenFee.toString());
    _feeBillCtrl = TextEditingController(text: s.defaultBillFee.toString());
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    _footerCtrl.dispose();
    _feeTransferCtrl.dispose();
    _feeTokenCtrl.dispose();
    _feeBillCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickLogo() async {
    widget.controller.setSuppressResumeReconnect(true);
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery);
      if (picked == null) return;
      await widget.controller.updateSettings(
        widget.controller.settings.copyWith(logoPath: picked.path),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Logo struk berhasil diperbarui.')),
      );
    } finally {
      Future<void>.delayed(const Duration(milliseconds: 800), () {
        widget.controller.setSuppressResumeReconnect(false);
      });
    }
  }

  Future<void> _removeLogo() async {
    await widget.controller.updateSettings(
      widget.controller.settings.copyWith(logoPath: ''),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Logo struk dihapus.')),
    );
  }

  Future<void> _saveSettings() async {
    final next = widget.controller.settings.copyWith(
      storeName: _nameCtrl.text.trim(),
      storeAddress: _addressCtrl.text.trim(),
      storePhone: _phoneCtrl.text.trim(),
      footerNote: '',
      defaultTransferFee: ReceiptFormatter.parseDigits(_feeTransferCtrl.text),
      defaultTokenFee: ReceiptFormatter.parseDigits(_feeTokenCtrl.text),
      defaultBillFee: ReceiptFormatter.parseDigits(_feeBillCtrl.text),
    );
    await widget.controller.updateSettings(next);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Setelan berhasil disimpan.')),
    );
  }

  Future<void> _confirmClearHistory() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: AppColors.outlineVariant),
        ),
        title: Text(
          'Hapus Semua Riwayat?',
          style: TextStyle(color: AppColors.ink),
        ),
        content: Text(
          'Semua struk yang tersimpan secara lokal di HP ini akan dihapus permanen.',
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
                    backgroundColor: AppColors.rose,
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
      await widget.controller.clearAllReceipts();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Semua riwayat berhasil dihapus.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 132),
      children: [
        Text(
          'Setelan',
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
          'Atur identitas konter & biaya admin default.',
          style: TextStyle(fontSize: 13, color: AppColors.inkSubtle),
        ),
        const SizedBox(height: 24),

        // Store profile
        M3Card(
          borderRadius: 24,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.limeContainer,
                    ),
                    child: Icon(
                      Icons.storefront_rounded,
                      size: 18,
                      color: AppColors.secondary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Profil Toko / Konter (Header Struk)',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Centered Logo Struk at the top of Profil Konter with size slider
              ListenableBuilder(
                listenable: widget.controller,
                builder: (context, _) {
                  final logoPath = widget.controller.settings.logoPath;
                  final logoSize = widget.controller.settings.logoSize;
                  final hasLogo =
                      logoPath.isNotEmpty && File(logoPath).existsSync();
                  final percent = (logoSize * 100).round();

                  return Column(
                    children: [
                      Center(
                        child: Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: AppColors.outline),
                          ),
                          clipBehavior: Clip.antiAlias,
                          padding: const EdgeInsets.all(10),
                          child: hasLogo
                              ? Image.file(
                                  File(logoPath),
                                  fit: BoxFit.contain,
                                )
                              : Icon(
                                  Icons.image_outlined,
                                  color: AppColors.inkSubtle,
                                  size: 36,
                                ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      // Equal-width centered Ganti Logo & Hapus pills
                      Row(
                        children: [
                          Expanded(
                            child: M3Card(
                              borderRadius: 999,
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              color: AppColors.primaryContainer,
                              onTap: _pickLogo,
                              child: Center(
                                child: Text(
                                  hasLogo ? 'Ganti Logo' : 'Pilih Logo',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.ink,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (hasLogo) ...[
                            const SizedBox(width: 10),
                            Expanded(
                              child: M3Card(
                                borderRadius: 999,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 11),
                                color: AppColors.isDark
                                    ? AppColors.errorContainer
                                    : const Color(0xFFFBD5D5),
                                onTap: _removeLogo,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.delete_outline_rounded,
                                      color: AppColors.isDark
                                          ? AppColors.error
                                          : const Color(0xFFA61414),
                                      size: 17,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      'Hapus',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.isDark
                                            ? AppColors.error
                                            : const Color(0xFFA61414),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Text(
                            'Ukuran Logo di Struk',
                            style: TextStyle(
                              fontSize: 12.2,
                              fontWeight: FontWeight.w500,
                              color: AppColors.inkMuted,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '$percent%',
                            style: TextStyle(
                              fontSize: 12.2,
                              fontWeight: FontWeight.w600,
                              color: AppColors.isDark
                                  ? AppColors.lime
                                  : AppColors.secondary,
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
                              value: logoSize,
                              min: 0.5,
                              max: 1.6,
                              divisions: 11,
                              onChanged: (value) {
                                widget.controller.updateSettings(
                                  widget.controller.settings
                                      .copyWith(logoSize: value),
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
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: AppColors.inkMuted,
                              ),
                            ),
                          ),
                          Switch(
                            value: widget.controller.settings.showLogo,
                            activeThumbColor: AppColors.onLime,
                            activeTrackColor: AppColors.lime,
                            onChanged: (v) async {
                              await widget.controller.updateSettings(
                                widget.controller.settings
                                    .copyWith(showLogo: v),
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              M3TextField(
                controller: _nameCtrl,
                label: 'Nama Toko / Konter',
                prefixIcon: Icons.badge_outlined,
              ),
              const SizedBox(height: 12),
              // Store name size selector (Sedang / Besar)
              ListenableBuilder(
                listenable: widget.controller,
                builder: (context, _) {
                  final selected = widget.controller.settings.storeNameSize;
                  return Row(
                    children: [
                      Text(
                        'Ukuran Nama Toko',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: AppColors.inkMuted,
                        ),
                      ),
                      const Spacer(),
                      SizedBox(
                        width: 158,
                        child: M3SegmentedSwitch<StoreNameSize>(
                          values: StoreNameSize.values,
                          selectedValue: selected,
                          labelBuilder: (s) => s.label,
                          height: 36,
                          onChanged: (size) async {
                            await widget.controller.updateSettings(
                              widget.controller.settings
                                  .copyWith(storeNameSize: size),
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 14),
              M3TextField(
                controller: _addressCtrl,
                label: 'Alamat',
                prefixIcon: Icons.location_on_outlined,
              ),
              const SizedBox(height: 12),
              M3TextField(
                controller: _phoneCtrl,
                label: 'No. HP / WhatsApp',
                prefixIcon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Theme accent palette selector (6 palettes)
        ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final selected = widget.controller.settings.themePalette;
            return M3Card(
              borderRadius: 24,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.limeContainer,
                        ),
                        child: Icon(
                          Icons.palette_outlined,
                          size: 18,
                          color: AppColors.secondary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Tema Warna Aksen',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Compact live preview card matching the interactive preview
                  Builder(
                    builder: (context) {
                      final main = AppColors.swatchFor(selected);
                      final soft = AppColors.containerSwatchFor(selected);
                      final outline = AppColors.outlineSwatchFor(selected);
                      final dark = AppColors.darkSwatchFor(selected);

                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppColors.outlineVariant),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'PrintReceipt',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ink,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: soft,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    selected.label,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: dark,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                              decoration: const BoxDecoration(
                                color: AppColors.darkCard,
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(14),
                                  bottom: Radius.circular(5),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Admin hari ini',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: Color(0xFFB5BECC),
                                        ),
                                      ),
                                      Text(
                                        'Rp 125.000',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: main,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.darkCardSurface,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: const Text(
                                      '58mm • Siap',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        color: Color(0xFFE1E6EE),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 2.5),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 7),
                              decoration: BoxDecoration(
                                color: main,
                                border: Border.all(color: outline),
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(5),
                                  bottom: Radius.circular(14),
                                ),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.swap_horiz_rounded,
                                    size: 14,
                                    color: AppColors.onLime,
                                  ),
                                  SizedBox(width: 5),
                                  Text(
                                    'Cetak Bukti Transfer',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.onLime,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 9),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: soft,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(color: outline),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.edit_outlined,
                                        size: 11,
                                        color: dark,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Edit',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: dark,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceContainerLow
                                        .withValues(alpha: 0.95),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: AppColors.outlineVariant,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: main,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: const Text(
                                          'Beranda',
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.onLime,
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                        ),
                                        child: Text(
                                          'Printer',
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            color: AppColors.inkSubtle,
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(right: 6),
                                        child: Text(
                                          'Setelan',
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            color: AppColors.inkSubtle,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  // Clean 2-column palette grid (auto height, zero GridView padding)
                  for (int row = 0; row < AppThemePalette.values.length; row += 2) ...[
                    if (row > 0) const SizedBox(height: 10),
                    Row(
                      children: [
                        for (int col = 0; col < 2; col++) ...[
                          if (col > 0) const SizedBox(width: 10),
                          Expanded(
                            child: row + col < AppThemePalette.values.length
                                ? Builder(
                                    builder: (context) {
                                      final palette =
                                          AppThemePalette.values[row + col];
                                      final active = palette == selected;
                                      final main = AppColors.swatchFor(palette);
                                      final soft =
                                          AppColors.containerSwatchFor(palette);
                                      final outline =
                                          AppColors.outlineSwatchFor(palette);
                                      final dark =
                                          AppColors.darkSwatchFor(palette);

                                      return M3Card(
                                        borderRadius: 16,
                                        padding: const EdgeInsets.all(10),
                                        color:
                                            active ? soft : AppColors.surface,
                                        borderColor: active
                                            ? outline
                                            : AppColors.outlineVariant,
                                        onTap: () async {
                                          HapticFeedback.selectionClick();
                                          await widget.controller
                                              .updateSettings(
                                            widget.controller.settings
                                                .copyWith(
                                              themePalette: palette,
                                            ),
                                          );
                                        },
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Container(
                                              height: 20,
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                border: Border.all(
                                                  color: Colors.black
                                                      .withValues(alpha: 0.06),
                                                ),
                                              ),
                                              child: ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(7),
                                                child: Row(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.stretch,
                                                  children: [
                                                    Expanded(
                                                      child: Container(
                                                        color: main,
                                                      ),
                                                    ),
                                                    Expanded(
                                                      child: Container(
                                                        color: soft,
                                                      ),
                                                    ),
                                                    Expanded(
                                                      child: Container(
                                                        color: outline,
                                                      ),
                                                    ),
                                                    Expanded(
                                                      child: Container(
                                                        color: dark,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    palette.label,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 12.2,
                                                      fontWeight: active
                                                          ? FontWeight.w700
                                                          : FontWeight.w500,
                                                      color: active
                                                          ? dark
                                                          : AppColors.ink,
                                                    ),
                                                  ),
                                                ),
                                                if (active)
                                                  Icon(
                                                    Icons.check_circle_rounded,
                                                    size: 16,
                                                    color: dark,
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  // Light / Dark / Follow System selector
                  Text(
                    'Mode Tampilan',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  M3SegmentedSwitch<AppThemeMode>(
                    values: AppThemeMode.values,
                    selectedValue: widget.controller.settings.themeMode,
                    labelBuilder: (m) => m.label,
                    height: 40,
                    fontSize: 12.5,
                    onChanged: (mode) async {
                      await widget.controller.updateSettings(
                        widget.controller.settings.copyWith(themeMode: mode),
                      );
                    },
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 14),

        // Dedicated Biaya Admin menu card
        ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final s = widget.controller.settings;
            final subtitle = !s.showAdmin
                ? 'Disembunyikan di struk'
                : s.adminFeeMode == AdminFeeMode.dynamic
                    ? 'Admin Dinamis • ${s.adminFeeTiers.length} rentang'
                    : 'Admin Tetap';
            return M3Card(
              borderRadius: 22,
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
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.limeContainer,
                    ),
                    child: Icon(
                      Icons.payments_outlined,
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
                          'Biaya Admin',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          subtitle,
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
            );
          },
        ),
        const SizedBox(height: 14),

        M3FilledButton(
          label: 'Simpan Setelan',
          icon: Icons.check_rounded,
          color: AppColors.isDark ? AppColors.lime : null,
          foregroundColor: AppColors.isDark ? AppColors.onLime : null,
          onPressed: _saveSettings,
        ),
        const SizedBox(height: 14),

        // High-contrast red clear history action card
        M3Card(
          borderRadius: 22,
          color: AppColors.isDark
              ? AppColors.errorContainer
              : const Color(0xFFFDECEC),
          borderColor: (AppColors.isDark
                  ? AppColors.error
                  : const Color(0xFFC62828))
              .withValues(alpha: 0.35),
          onTap: _confirmClearHistory,
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.isDark
                      ? AppColors.error
                      : const Color(0xFFC62828),
                ),
                child: Icon(
                  Icons.delete_sweep_rounded,
                  color: AppColors.isDark ? AppColors.darkCard : Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hapus Semua Riwayat',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.isDark
                            ? AppColors.error
                            : const Color(0xFFB71C1C),
                      ),
                    ),
                    Text(
                      'Bersihkan data struk tersimpan di perangkat',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.isDark
                            ? AppColors.inkMuted
                            : const Color(0xFF8E3B3B),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: AppColors.isDark
                    ? AppColors.error
                    : const Color(0xFFB71C1C),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Tentang Aplikasi button
        M3Card(
          borderRadius: 22,
          onTap: () {
            Navigator.of(context).push(
              m3SlideRoute(const AboutScreen()),
            );
          },
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.limeContainer,
                ),
                child: Icon(
                  Icons.info_outline_rounded,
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
                      'Tentang',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    Text(
                      'Informasi aplikasi, pengembang & pembaruan',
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
        const SizedBox(height: 14),
        Center(
          child: Text(
            'PrintReceipt v1.0',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.inkSubtle,
            ),
          ),
        ),
      ],
    );
  }
}
