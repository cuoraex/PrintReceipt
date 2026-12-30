import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../controllers/app_controller.dart';
import '../models/receipt_record.dart';
import '../services/bluetooth_printer_service.dart';
import '../services/receipt_formatter.dart';
import '../theme/material3_theme.dart';
import '../widgets/m3_components.dart';

class PrinterScreen extends StatefulWidget {
  const PrinterScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<PrinterScreen> createState() => _PrinterScreenState();
}

class _PrinterScreenState extends State<PrinterScreen> {
  final _bluetooth = const BluetoothPrinterService();
  final List<PrinterDevice> _devices = [];

  bool _scanning = false;
  bool _connecting = false;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _scanDevices(silent: true);
      }
    });
  }

  Future<void> _scanDevices({bool silent = false}) async {
    if (!silent) {
      HapticFeedback.lightImpact();
    }
    setState(() {
      _scanning = true;
      _statusMessage = null;
    });

    final result = await _bluetooth.scanPairedDevices(
      defaultPaperWidthMm: widget.controller.settings.paperWidthMm,
    );

    if (!mounted) return;
    setState(() {
      _scanning = false;
      if (result.status == BluetoothScanStatus.ok) {
        _devices
          ..clear()
          ..addAll(result.devices);
        _statusMessage = result.devices.isEmpty
            ? 'Belum ada printer Bluetooth yang di-pairing di setelan HP.'
            : null;
      } else {
        _statusMessage = result.message;
      }
    });

    if (silent) return;

    if (result.message != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.message!)),
      );
    } else if (result.devices.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Ditemukan ${result.devices.length} perangkat Bluetooth.'),
        ),
      );
    }
  }

  Future<void> _toggleConnection(PrinterDevice device) async {
    final active = widget.controller.connectedPrinter;
    final isSameAndConnected =
        widget.controller.isPrinterConnected && active?.address == device.address;

    setState(() => _connecting = true);

    if (isSameAndConnected) {
      await _bluetooth.disconnect();
      await widget.controller.disconnectPrinter();
      if (!mounted) return;
      setState(() => _connecting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Terputus dari ${device.name}.')),
      );
      return;
    }

    final ok = await _bluetooth.connect(device.address);
    if (!mounted) return;
    setState(() => _connecting = false);

    if (ok) {
      await widget.controller.connectPrinter(device);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Terhubung ke ${device.name}.')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Gagal terhubung ke ${device.name}. Pastikan printer menyala & dekat.',
          ),
        ),
      );
    }
  }

  Future<void> _handleTestPrint() async {
    final connected = widget.controller.isPrinterConnected;
    final activePrinter = widget.controller.connectedPrinter;
    final paperWidth = widget.controller.settings.paperWidthMm;

    if (!connected || activePrinter == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Hubungkan printer terlebih dahulu untuk test print.'),
        ),
      );
      return;
    }

    final text = ReceiptFormatter.buildTestPrintText(
      printerName: activePrinter.name,
      paperWidthMm: paperWidth,
    );

    final ok = await _bluetooth.printText(
      text,
      logoPath: widget.controller.settings.logoPath,
      paperWidthMm: paperWidth,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Struk uji cetak dikirim ke ${activePrinter.name}.'
              : 'Gagal mencetak. Periksa koneksi Bluetooth printer.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final connected = widget.controller.isPrinterConnected;
        final activePrinter = widget.controller.connectedPrinter;
        final paperWidth = widget.controller.settings.paperWidthMm;

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 114),
          children: [
            Text(
              'Printer',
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
              'Pindai & hubungkan printer Bluetooth ESC/POS.',
              style: TextStyle(fontSize: 13, color: AppColors.inkSubtle),
            ),
            const SizedBox(height: 24),

            // Status card: Vibrant accent when connected, Obsidian when disconnected
            M3Card(
              borderRadius: 28,
              padding: const EdgeInsets.all(18),
              color: connected ? AppColors.lime : AppColors.darkCard,
              borderColor: (!connected && AppColors.isDark)
                  ? AppColors.outlineVariant
                  : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: connected
                              ? AppColors.darkCard
                              : AppColors.lime.withValues(alpha: 0.18),
                        ),
                        child: Icon(
                          connected
                              ? Icons.print_rounded
                              : Icons.bluetooth_searching_rounded,
                          color: AppColors.lime,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              connected ? activePrinter!.name : 'Belum Terhubung',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                                color: connected
                                    ? AppColors.onLime
                                    : Colors.white,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              connected
                                  ? '${activePrinter!.address} • Kertas ${paperWidth}mm'
                                  : 'Pilih printer di bawah untuk menghubungkan',
                              style: TextStyle(
                                fontSize: 12.2,
                                color: connected
                                    ? AppColors.onLime.withValues(alpha: 0.72)
                                    : const Color(0xFFB5B7BE),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          color: connected
                              ? AppColors.darkCard
                              : Colors.white,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: connected
                                    ? const Color(0xFF22C55E)
                                    : const Color(0xFFEF4444),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              connected ? 'Aktif' : 'Terputus',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: connected
                                    ? Colors.white
                                    : AppColors.onLime,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: M3Card(
                          borderRadius: 999,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          color: connected
                              ? (AppColors.isDark
                                  ? Colors.white.withValues(alpha: 0.72)
                                  : Colors.white.withValues(alpha: 0.75))
                              : AppColors.lime,
                          borderColor: connected
                              ? AppColors.onLime.withValues(alpha: 0.14)
                              : null,
                          onTap: _scanning ? null : _scanDevices,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (_scanning)
                                const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.onLime,
                                  ),
                                )
                              else
                                const Icon(
                                  Icons.bluetooth_searching_rounded,
                                  size: 18,
                                  color: AppColors.onLime,
                                ),
                              const SizedBox(width: 6),
                              Text(
                                _scanning ? 'Memindai...' : 'Pindai',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.onLime,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: M3Card(
                          borderRadius: 999,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          color: connected
                              ? AppColors.darkCard
                              : AppColors.darkCardSurface,
                          borderColor:
                              connected ? null : AppColors.outline,
                          onTap: _handleTestPrint,
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.receipt_outlined,
                                size: 18,
                                color: Colors.white,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'Test Print',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Paper width selector with soft amber badge & segmented pill track
            M3Card(
              borderRadius: 22,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.tertiaryContainer,
                    ),
                    child: Icon(
                      Icons.straighten_rounded,
                      color: AppColors.tertiary,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Lebar Kertas',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: AppColors.ink,
                    ),
                  ),
                  const Spacer(),
                  SizedBox(
                    width: 146,
                    child: M3SegmentedSwitch<int>(
                      values: const [58, 80],
                      selectedValue: paperWidth,
                      labelBuilder: (mm) => '${mm}mm',
                      height: 36,
                      onChanged: (mm) {
                        widget.controller.updateSettings(
                          widget.controller.settings
                              .copyWith(paperWidthMm: mm),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Paired devices list
            Row(
              children: [
                Text(
                  'Perangkat Terdeteksi',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.ink,
                  ),
                ),
                const Spacer(),
                if (_connecting)
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: AppColors.isDark
                          ? AppColors.lime
                          : AppColors.secondary,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),

            if (_devices.isEmpty)
              M3Card(
                borderRadius: 20,
                padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                child: Column(
                  children: [
                    Icon(Icons.print_disabled_outlined,
                        size: 34, color: AppColors.inkSubtle),
                    const SizedBox(height: 8),
                    Text(
                      _statusMessage ?? 'Belum ada printer ditemukan',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.inkMuted,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Pairing printer dulu di setelan Bluetooth HP, lalu tekan Pindai.',
                      style: TextStyle(fontSize: 12, color: AppColors.inkSubtle),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              )
            else
              for (int i = 0; i < _devices.length; i++) ...[
                Padding(
                  padding: EdgeInsets.only(
                    bottom: i == _devices.length - 1 ? 0 : 3,
                  ),
                  child: _PrinterDeviceTile(
                    device: _devices[i],
                    radius: m3GroupBorderRadius(i, _devices.length),
                    isActive: connected &&
                        activePrinter?.address == _devices[i].address,
                    onToggle: () => _toggleConnection(_devices[i]),
                  ),
                ),
              ],
          ],
        );
      },
    );
  }
}

class _PrinterDeviceTile extends StatelessWidget {
  const _PrinterDeviceTile({
    required this.device,
    required this.radius,
    required this.isActive,
    required this.onToggle,
  });

  final PrinterDevice device;
  final BorderRadius radius;
  final bool isActive;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return M3Card(
      customBorderRadius: radius,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      color: isActive ? AppColors.limeContainer : AppColors.surfaceContainerLow,
      onTap: onToggle,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isActive
                  ? AppColors.secondary.withValues(alpha: 0.16)
                  : AppColors.surfaceContainer,
            ),
            child: Icon(
              Icons.print_rounded,
              color: isActive ? AppColors.secondary : AppColors.inkMuted,
              size: 21,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  device.name,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                    color: isActive
                        ? AppColors.onSecondaryContainer
                        : AppColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${device.address} • ${device.paperWidthMm}mm',
                  style: TextStyle(
                    fontSize: 12,
                    color: isActive
                        ? AppColors.onSecondaryContainer.withValues(alpha: 0.78)
                        : AppColors.inkSubtle,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              color: isActive
                  ? (AppColors.isDark
                      ? AppColors.errorContainer
                      : const Color(0xFFFDECEC))
                  : AppColors.limeContainer,
            ),
            child: Text(
              isActive ? 'Putuskan' : 'Hubungkan',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isActive
                    ? (AppColors.isDark
                        ? AppColors.error
                        : const Color(0xFFB71C1C))
                    : AppColors.onSecondaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
