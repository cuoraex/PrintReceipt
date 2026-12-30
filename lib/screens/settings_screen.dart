import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../controllers/app_controller.dart';
import '../models/receipt_record.dart';
import '../services/receipt_formatter.dart';
import '../services/receipt_ocr_service.dart';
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
  Timer? _autoSaveDebounce;
  bool _isSyncingFromBackup = false;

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

    for (final ctrl in [
      _nameCtrl,
      _addressCtrl,
      _phoneCtrl,
      _footerCtrl,
      _feeTransferCtrl,
      _feeTokenCtrl,
      _feeBillCtrl,
    ]) {
      ctrl.addListener(_scheduleAutoSave);
    }
  }

  @override
  void dispose() {
    final hadPending = _autoSaveDebounce?.isActive ?? false;
    _autoSaveDebounce?.cancel();
    if (hadPending) {
      unawaited(_persistTextSettings());
    }
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    _footerCtrl.dispose();
    _feeTransferCtrl.dispose();
    _feeTokenCtrl.dispose();
    _feeBillCtrl.dispose();
    super.dispose();
  }

  void _scheduleAutoSave() {
    if (_isSyncingFromBackup) return;
    _autoSaveDebounce?.cancel();
    _autoSaveDebounce = Timer(const Duration(milliseconds: 500), () {
      unawaited(_persistTextSettings());
    });
  }

  Future<void> _persistTextSettings() async {
    final s = widget.controller.settings;
    final nextName = _nameCtrl.text.trim();
    final nextAddress = _addressCtrl.text.trim();
    final nextPhone = _phoneCtrl.text.trim();
    final nextTransferFee = ReceiptFormatter.parseDigits(_feeTransferCtrl.text);
    final nextTokenFee = ReceiptFormatter.parseDigits(_feeTokenCtrl.text);
    final nextBillFee = ReceiptFormatter.parseDigits(_feeBillCtrl.text);

    if (nextName == s.storeName &&
        nextAddress == s.storeAddress &&
        nextPhone == s.storePhone &&
        nextTransferFee == s.defaultTransferFee &&
        nextTokenFee == s.defaultTokenFee &&
        nextBillFee == s.defaultBillFee) {
      return;
    }

    await widget.controller.updateSettings(
      s.copyWith(
        storeName: nextName,
        storeAddress: nextAddress,
        storePhone: nextPhone,
        footerNote: '',
        defaultTransferFee: nextTransferFee,
        defaultTokenFee: nextTokenFee,
        defaultBillFee: nextBillFee,
      ),
    );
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

  static const _filesChannel = MethodChannel('com.printreceipt/files');

  Future<void> _saveOcrLog() async {
    widget.controller.setSuppressResumeReconnect(true);
    try {
      final logText = ReceiptOcrService.exportScanLogsText();
      final now = DateTime.now();
      final stamp =
          '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
      final saved = await _filesChannel.invokeMethod<bool>(
        'saveJsonFile',
        {
          'fileName': 'PrintReceipt_OCR_Log_$stamp.txt',
          'content': logText,
          'mimeType': 'text/plain',
        },
      );
      if (!mounted) return;
      if (saved == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Log OCR berhasil disimpan ke file .txt.'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan log OCR: $e')),
      );
    } finally {
      Future<void>.delayed(const Duration(milliseconds: 800), () {
        widget.controller.setSuppressResumeReconnect(false);
      });
    }
  }

  Future<void> _exportBackup() async {
    widget.controller.setSuppressResumeReconnect(true);
    try {
      final jsonStr = await widget.controller.exportBackupJson();
      final now = DateTime.now();
      final stamp =
          '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
      final saved = await _filesChannel.invokeMethod<bool>(
        'saveJsonFile',
        {
          'fileName': 'PrintReceipt_Backup_$stamp.json',
          'content': jsonStr,
        },
      );
      if (!mounted) return;
      if (saved == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cadangan data berhasil disimpan (offline).'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mencadangkan data: $e')),
      );
    } finally {
      Future<void>.delayed(const Duration(milliseconds: 800), () {
        widget.controller.setSuppressResumeReconnect(false);
      });
    }
  }

  Future<void> _importBackup() async {
    widget.controller.setSuppressResumeReconnect(true);
    try {
      final rawJson = await _filesChannel.invokeMethod<String>('pickJsonFile');
      if (rawJson == null || !mounted) return;
      final cleaned = rawJson.replaceFirst('\uFEFF', '').trim();
      if (cleaned.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('File cadangan kosong atau tidak dapat dibaca.'),
          ),
        );
        return;
      }

      // Show a preview count of what's inside the backup before confirming.
      String previewText =
          'Data struk, daftar produk, dan setelan dari file cadangan akan digabungkan/diperbarui ke HP ini.';
      try {
        final decoded = await widget.controller.previewBackupCounts(cleaned);
        previewText =
            'Ditemukan ${decoded.$1} struk dan ${decoded.$2} produk di file cadangan.\n\nData akan digabungkan/diperbarui ke HP ini.';
      } catch (_) {}

      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Pulihkan Cadangan?'),
          content: Text(previewText),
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
                      backgroundColor: AppColors.lime,
                      foregroundColor: AppColors.onLime,
                      elevation: 0,
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    onPressed: () => Navigator.of(ctx).pop(true),
                    child: const Text('Pulihkan'),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;

      final res = await widget.controller.importBackupJson(cleaned);
      final s = widget.controller.settings;
      _isSyncingFromBackup = true;
      _nameCtrl.text = s.storeName;
      _addressCtrl.text = s.storeAddress;
      _phoneCtrl.text = s.storePhone;
      _footerCtrl.text = s.footerNote;
      _feeTransferCtrl.text = s.defaultTransferFee.toString();
      _feeTokenCtrl.text = s.defaultTokenFee.toString();
      _feeBillCtrl.text = s.defaultBillFee.toString();
      _isSyncingFromBackup = false;

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Berhasil dipulihkan: ${res.receiptsCount} struk & ${res.productsCount} produk.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memulihkan cadangan: $e')),
      );
    } finally {
      Future<void>.delayed(const Duration(milliseconds: 800), () {
        widget.controller.setSuppressResumeReconnect(false);
      });
    }
  }

  Future<void> _toggleAutoBackup(bool enabled) async {
    final s = widget.controller.settings;
    if (!enabled) {
      await widget.controller.updateSettings(
        s.copyWith(autoBackupEnabled: false),
        triggerAutoBackup: false,
      );
      return;
    }
    if (s.autoBackupTreeUri.isEmpty) {
      await _pickAutoBackupFolder();
      return;
    }
    await widget.controller.updateSettings(
      s.copyWith(autoBackupEnabled: true, lastAutoBackupError: ''),
      triggerAutoBackup: false,
    );
    await widget.controller.runAutoBackupNow();
  }

  Future<void> _pickAutoBackupFolder() async {
    try {
      final ok = await widget.controller.pickAutoBackupFolder();
      if (!mounted) return;
      if (ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Auto Backup aktif di ${widget.controller.settings.autoBackupFolderLabel}',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memilih folder cadangan: $e')),
      );
    }
  }

  Future<void> _runAutoBackupNow() async {
    final ok = await widget.controller.runAutoBackupNow();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Cadangan otomatis berhasil diperbarui.'
              : (widget.controller.settings.lastAutoBackupError.isNotEmpty
                  ? widget.controller.settings.lastAutoBackupError
                  : 'Gagal memperbarui cadangan otomatis.'),
        ),
      ),
    );
  }

  String _formatLastBackup(String iso) {
    final dt = DateTime.tryParse(iso);
    if (dt == null) return 'Belum pernah';
    final now = DateTime.now();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    final isToday =
        dt.year == now.year && dt.month == now.month && dt.day == now.day;
    if (isToday) return 'Hari ini, $hh:$mm';
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} $hh:$mm';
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
          'Hapus Seluruh Data?',
          style: TextStyle(color: AppColors.ink),
        ),
        content: Text(
          'Semua riwayat struk, daftar produk, dan setelan toko di HP ini akan dihapus permanen (file cadangan tidak ikut terhapus).',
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
      await widget.controller.clearAllData();
      _isSyncingFromBackup = true;
      _nameCtrl.text = '';
      _addressCtrl.text = '';
      _phoneCtrl.text = '';
      _footerCtrl.text = '';
      _feeTransferCtrl.text = '0';
      _feeTokenCtrl.text = '0';
      _feeBillCtrl.text = '0';
      _isSyncingFromBackup = false;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Seluruh data berhasil dihapus.')),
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
          'Atur identitas toko & biaya admin default.',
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
                    'Profil Toko (Header Struk)',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Centered Logo Struk at the top of Profil Toko with size slider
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
                              borderColor: AppColors.outlineVariant,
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
                                borderColor: (AppColors.isDark
                                        ? AppColors.error
                                        : const Color(0xFFA61414))
                                    .withValues(alpha: 0.35),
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
                                  : AppColors.outline,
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
                              value: logoSize.clamp(0.5, 1.5),
                              min: 0.5,
                              max: 1.5,
                              divisions: 10,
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
                label: 'Nama Toko',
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

        // Dedicated Ubah Biaya Admin menu card with inline toggle
        ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final s = widget.controller.settings;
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
                    child: Text(
                      'Ubah Biaya Admin',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  Switch(
                    value: s.showAdmin,
                    onChanged: (v) async {
                      await widget.controller.updateSettings(
                        s.copyWith(showAdmin: v),
                      );
                    },
                  ),
                  const SizedBox(width: 2),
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

        // Offline Backup & Restore + Auto Backup card
        ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final s = widget.controller.settings;
            final isRunning = widget.controller.isRunningAutoBackup;

            return M3Card(
              borderRadius: 22,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.limeContainer,
                        ),
                        child: Icon(
                          Icons.backup_rounded,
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
                              'Cadangkan & Pulihkan Data',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.ink,
                              ),
                            ),
                            Text(
                              'Simpan atau pindahkan riwayat, produk & setelan (offline)',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: M3FilledButton(
                          label: 'Cadangkan',
                          icon: Icons.file_download_outlined,
                          color: AppColors.lime,
                          foregroundColor: AppColors.onLime,
                          borderColor: AppColors.outline,
                          onPressed: _exportBackup,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: M3FilledButton(
                          label: 'Pulihkan',
                          icon: Icons.file_upload_outlined,
                          color: AppColors.limeContainer,
                          foregroundColor: AppColors.onSecondaryContainer,
                          borderColor: AppColors.outline,
                          onPressed: _importBackup,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Divider(
                    height: 1,
                    color: AppColors.outlineVariant,
                  ),
                  const SizedBox(height: 12),

                  // Auto Backup toggle row
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Auto Backup Otomatis',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.ink,
                              ),
                            ),
                            Text(
                              'Cadangkan otomatis ke folder pilihan di HP / SD Card',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: s.autoBackupEnabled,
                        onChanged: _toggleAutoBackup,
                      ),
                    ],
                  ),

                  if (s.autoBackupEnabled) ...[
                    const SizedBox(height: 10),

                    // Folder target box
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: AppColors.surfaceContainerLow,
                        border: Border.all(color: AppColors.outlineVariant),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.folder_outlined,
                            size: 18,
                            color: AppColors.secondary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Folder Tujuan',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.inkSubtle,
                                  ),
                                ),
                                Text(
                                  s.autoBackupFolderLabel.isNotEmpty
                                      ? s.autoBackupFolderLabel
                                      : 'Belum dipilih',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: _pickAutoBackupFolder,
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              'Ubah',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.secondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Frequency selector
                    Text(
                      'Jadwal Auto Backup',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: AutoBackupFrequency.values.map((freq) {
                        final selected = s.autoBackupFrequency == freq;
                        return Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              right: freq == AutoBackupFrequency.onChange
                                  ? 8
                                  : 0,
                            ),
                            child: GestureDetector(
                              onTap: () => widget.controller.updateSettings(
                                s.copyWith(autoBackupFrequency: freq),
                                triggerAutoBackup: false,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  color: selected
                                      ? AppColors.limeContainer
                                      : AppColors.surfaceContainerLow,
                                  border: Border.all(
                                    color: selected
                                        ? AppColors.secondary
                                        : AppColors.outlineVariant,
                                  ),
                                ),
                                child: Text(
                                  freq.label,
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: selected
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                    color: selected
                                        ? AppColors.onSecondaryContainer
                                        : AppColors.inkMuted,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),

                    // Error banner if folder was deleted / unmounted
                    if (s.lastAutoBackupError.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: AppColors.isDark
                              ? AppColors.errorContainer
                              : const Color(0xFFFDECEC),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              size: 18,
                              color: AppColors.isDark
                                  ? AppColors.error
                                  : const Color(0xFFC62828),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                s.lastAutoBackupError,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.isDark
                                      ? AppColors.error
                                      : const Color(0xFFB71C1C),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],

                    // Last backup status + Run Now button
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Terakhir: ${_formatLastBackup(s.lastAutoBackupAt)}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.inkSubtle,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: isRunning ? null : _runAutoBackupNow,
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: isRunning
                              ? SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.secondary,
                                  ),
                                )
                              : Icon(
                                  Icons.sync_rounded,
                                  size: 16,
                                  color: AppColors.secondary,
                                ),
                          label: Text(
                            isRunning ? 'Menyimpan...' : 'Cadangkan Sekarang',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.secondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 12),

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
                      'Hapus Seluruh Data',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.isDark
                            ? AppColors.error
                            : const Color(0xFFB71C1C),
                      ),
                    ),
                    Text(
                      'Hapus riwayat, produk, dan reset setelan di perangkat',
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

        // Simpan Log OCR (.txt) card for easy bug reporting
        M3Card(
          borderRadius: 22,
          onTap: _saveOcrLog,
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
                  Icons.description_outlined,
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
                      'Simpan Log OCR (.txt)',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    Text(
                      ReceiptOcrService.scanLogCount > 0
                          ? '${ReceiptOcrService.scanLogCount} hasil scan tersimpan untuk laporan bug'
                          : 'Kirim log saat ada transaksi yang salah terbaca',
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
            'PrintReceipt v1.1',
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
