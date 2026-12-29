import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/material3_theme.dart';
import '../widgets/m3_components.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const _browserChannel = MethodChannel('com.printreceipt/browser');
  static const _appVersion = 'v1.0';
  static const _creatorName = 'Cuoraex';
  static const _releasesUrl =
      'https://github.com/cuoraex/PrintReceipt/releases';

  static const _socials = [
    (
      name: 'GitHub',
      handle: '@cuoraex',
      url: 'https://github.com/cuoraex',
      icon: Icons.code_rounded,
    ),
    (
      name: 'Facebook',
      handle: 'Cuoraex',
      url: 'https://www.facebook.com/Cuoraex/',
      icon: Icons.public_rounded,
    ),
    (
      name: 'Instagram',
      handle: '@cuoraex',
      url: 'https://www.instagram.com/cuoraex/',
      icon: Icons.camera_alt_outlined,
    ),
    (
      name: 'Threads',
      handle: '@cuoraex',
      url: 'https://www.threads.com/@cuoraex',
      icon: Icons.alternate_email_rounded,
    ),
  ];

  Future<void> _showSocialSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        final safeBottom = MediaQuery.paddingOf(ctx).bottom;
        return Container(
          margin: EdgeInsets.fromLTRB(
            14,
            0,
            14,
            safeBottom > 0 ? safeBottom + 10 : 14,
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
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.outlineVariant,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  ClipOval(
                    child: Image.asset(
                      'assets/images/developer.jpg',
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                      alignment: const Alignment(0, -0.35),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _creatorName,
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          'Pengembang PrintReceipt',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: AppColors.inkSubtle),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              for (int i = 0; i < _socials.length; i++) ...[
                if (i > 0) const SizedBox(height: 3),
                M3Card(
                  customBorderRadius: m3GroupBorderRadius(i, _socials.length),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _openInBrowser(context, _socials[i].url);
                  },
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: AppColors.limeContainer,
                        ),
                        child: Icon(
                          _socials[i].icon,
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
                              _socials[i].name,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.ink,
                              ),
                            ),
                            Text(
                              _socials[i].handle,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.open_in_new_rounded,
                        size: 18,
                        color: AppColors.inkSubtle,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Future<void> _openInBrowser(BuildContext context, String url) async {
    try {
      final opened =
          await _browserChannel.invokeMethod<bool>('openUrl', {'url': url});
      if (opened == true) return;
    } catch (_) {
      // Fallback to clipboard below.
    }
    if (!context.mounted) return;
    await _copyText(
      context,
      url,
      'Tidak dapat membuka browser. Link disalin ke clipboard.',
    );
  }

  Future<void> _copyText(
    BuildContext context,
    String text,
    String message,
  ) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final features = const [
      (
        icon: Icons.bluetooth_connected_rounded,
        title: 'Printer Thermal Bluetooth',
        subtitle: 'Mendukung kertas 58mm & 80mm dengan auto-reconnect.',
      ),
      (
        icon: Icons.receipt_long_rounded,
        title: '4 Jenis Struk Transaksi',
        subtitle: 'Bukti Transfer, Penjualan, Token PLN, dan Tagihan.',
      ),
      (
        icon: Icons.document_scanner_rounded,
        title: 'Scan Bukti Transfer (OCR)',
        subtitle: 'Baca teks screenshot otomatis langsung di perangkat.',
      ),
      (
        icon: Icons.share_rounded,
        title: 'Bagikan Struk sebagai Gambar',
        subtitle: 'Kirim struk rapi (PNG) langsung ke WhatsApp & aplikasi lain.',
      ),
      (
        icon: Icons.tune_rounded,
        title: 'Biaya Admin Tetap & Dinamis',
        subtitle: 'Atur admin tetap atau otomatis sesuai rentang nominal.',
      ),
      (
        icon: Icons.backup_rounded,
        title: 'Cadangkan & Auto Backup',
        subtitle: 'Backup otomatis & pulihkan semua data di HP / SD Card.',
      ),
      (
        icon: Icons.bar_chart_rounded,
        title: 'Produk, Riwayat & Laporan',
        subtitle: 'Kelola barang dan pantau laporan harian s/d bulanan.',
      ),
      (
        icon: Icons.shield_outlined,
        title: '100% Offline & Aman',
        subtitle: 'Semua data tersimpan lokal di perangkat tanpa internet.',
      ),
    ];

    return Material3Background(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_rounded, color: AppColors.ink),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Text(
            'Tentang Aplikasi',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
              letterSpacing: -0.3,
            ),
          ),
          centerTitle: true,
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 32),
          children: [
            // Banner aplikasi (berbeda untuk mode terang & gelap)
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Image.asset(
                AppColors.isDark
                    ? 'assets/images/banner_light.png'
                    : 'assets/images/banner_dark.png',
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 16),

            // Deskripsi singkat
            M3Card(
              borderRadius: 22,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tentang',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Aplikasi cetak struk thermal Bluetooth 100% offline '
                    'yang dirancang khusus untuk usaha konter dan Toko UMKM '
                    'di Indonesia. Cepat, ringan, tanpa login, dan seluruh '
                    'data tersimpan aman di perangkat Anda.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: AppColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Fitur utama
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Text(
                'Fitur Utama',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                ),
              ),
            ),
            for (int i = 0; i < features.length; i++) ...[
              if (i > 0) const SizedBox(height: 3),
              M3Card(
                customBorderRadius: m3GroupBorderRadius(i, features.length),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: AppColors.limeContainer,
                      ),
                      child: Icon(
                        features[i].icon,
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
                            features[i].title,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            features[i].subtitle,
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
              ),
            ],
            const SizedBox(height: 18),

            // Informasi Aplikasi (Profile pembuat, Versi, Cek Pembaruan)
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Text(
                'Informasi Aplikasi',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                ),
              ),
            ),
            M3Card(
              customBorderRadius: m3GroupBorderRadius(0, 3),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              onTap: () => _showSocialSheet(context),
              child: Row(
                children: [
                  ClipOval(
                    child: Image.asset(
                      'assets/images/developer.jpg',
                      width: 44,
                      height: 44,
                      fit: BoxFit.cover,
                      alignment: const Alignment(0, -0.35),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pengembang',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.inkSubtle,
                          ),
                        ),
                        Text(
                          _creatorName,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          'Lihat profil & sosial media',
                          style: TextStyle(
                            fontSize: 11.5,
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
            const SizedBox(height: 3),
            M3Card(
              customBorderRadius: m3GroupBorderRadius(1, 3),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.tertiaryContainer,
                    ),
                    child: Icon(
                      Icons.info_outline_rounded,
                      color: AppColors.tertiary,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Versi Aplikasi',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.inkSubtle,
                          ),
                        ),
                        Text(
                          _appVersion,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 3),
            M3Card(
              customBorderRadius: m3GroupBorderRadius(2, 3),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              onTap: () => _openInBrowser(context, _releasesUrl),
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
                      Icons.system_update_rounded,
                      color: AppColors.secondary,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cek Pembaruan',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          'Lihat rilis terbaru di GitHub',
                          style: TextStyle(
                            fontSize: 11.5,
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
          ],
        ),
      ),
    );
  }
}
