import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../controllers/app_controller.dart';
import '../models/receipt_record.dart';
import '../services/excel_export_service.dart';
import '../services/receipt_formatter.dart';
import '../theme/material3_theme.dart';
import '../widgets/m3_components.dart';
import 'receipt_preview_screen.dart';

enum _ReportPeriod {
  daily,
  weekly,
  monthly;

  String get label => switch (this) {
    _ReportPeriod.daily => 'Harian',
    _ReportPeriod.weekly => 'Mingguan',
    _ReportPeriod.monthly => 'Bulanan',
  };
}

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  final _calendarBtnKey = GlobalKey();
  _ReportPeriod _period = _ReportPeriod.daily;
  DateTime _anchor = DateTime.now();
  DateTimeRange? _customRange;

  static const _fullMonths = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  DateTime get _rangeStart {
    if (_period == _ReportPeriod.weekly && _customRange != null) {
      final s = _customRange!.start;
      return DateTime(s.year, s.month, s.day);
    }
    final d = DateTime(_anchor.year, _anchor.month, _anchor.day);
    return switch (_period) {
      _ReportPeriod.daily => d,
      _ReportPeriod.weekly => d.subtract(Duration(days: d.weekday - 1)),
      _ReportPeriod.monthly => DateTime(d.year, d.month, 1),
    };
  }

  DateTime get _rangeEndExclusive {
    if (_period == _ReportPeriod.weekly && _customRange != null) {
      final e = _customRange!.end;
      return DateTime(e.year, e.month, e.day).add(const Duration(days: 1));
    }
    final start = _rangeStart;
    return switch (_period) {
      _ReportPeriod.daily => start.add(const Duration(days: 1)),
      _ReportPeriod.weekly => start.add(const Duration(days: 7)),
      _ReportPeriod.monthly => DateTime(start.year, start.month + 1, 1),
    };
  }

  String get _periodLabel {
    final start = _rangeStart;
    final end = _rangeEndExclusive.subtract(const Duration(days: 1));
    return switch (_period) {
      _ReportPeriod.daily => ReceiptFormatter.dateShort(start),
      _ReportPeriod.weekly =>
        '${ReceiptFormatter.dateShort(start).replaceAll(' ${start.year}', '')} – ${ReceiptFormatter.dateShort(end)}',
      _ReportPeriod.monthly => '${_fullMonths[start.month - 1]} ${start.year}',
    };
  }

  Alignment _calendarOriginAlignment() {
    final box =
        _calendarBtnKey.currentContext?.findRenderObject() as RenderBox?;
    final size = MediaQuery.sizeOf(context);
    if (box == null || size.width == 0 || size.height == 0) {
      return const Alignment(0, -0.55);
    }
    final center = box.localToGlobal(box.size.center(Offset.zero));
    final ax = (center.dx / size.width) * 2.0 - 1.0;
    final ay = (center.dy / size.height) * 2.0 - 1.0;
    return Alignment(ax.clamp(-1.0, 1.0), ay.clamp(-1.0, 1.0));
  }

  Future<void> _pickCustomDate() async {
    final origin = _calendarOriginAlignment();
    final result = await showGeneralDialog<_PickerResult>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup kalender',
      barrierColor: Colors.black.withValues(alpha: 0.45),
      transitionDuration: const Duration(milliseconds: 360),
      pageBuilder: (ctx, _, _) => Center(
        child: _CustomCalendarDialog(
          period: _period,
          initialAnchor: _anchor,
          initialRange: _customRange ??
              DateTimeRange(
                start: _rangeStart,
                end: _rangeEndExclusive.subtract(const Duration(days: 1)),
              ),
          today: _today,
          months: _fullMonths,
        ),
      ),
      transitionBuilder: (_, anim, _, child) {
        final scaleYCurve = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOutQuart,
          reverseCurve: Curves.easeInCubic,
        );
        final scaleXCurve = CurvedAnimation(
          parent: anim,
          curve: const Interval(0.0, 0.88, curve: Curves.easeOutCubic),
          reverseCurve: const Interval(0.12, 1.0, curve: Curves.easeInQuart),
        );
        final fadeCurve = CurvedAnimation(
          parent: anim,
          curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
          reverseCurve: const Interval(0.35, 1.0, curve: Curves.easeIn),
        );

        return AnimatedBuilder(
          animation: anim,
          builder: (_, innerChild) {
            final sx = 0.28 + (0.72 * scaleXCurve.value);
            final sy = 0.06 + (0.94 * scaleYCurve.value);
            final dy = -0.06 * (1.0 - scaleYCurve.value);
            return Opacity(
              opacity: fadeCurve.value,
              child: FractionalTranslation(
                translation: Offset(0, dy),
                child: Transform(
                  alignment: origin,
                  transform: Matrix4.diagonal3Values(sx, sy, 1.0),
                  child: innerChild,
                ),
              ),
            );
          },
          child: child,
        );
      },
    );

    if (result == null || !mounted) return;
    setState(() {
      if (result.range != null) {
        _customRange = result.range;
      } else if (result.date != null) {
        _anchor = result.date!;
      }
    });
  }

  static const _filesChannel = MethodChannel('com.printreceipt/files');

  Future<void> _exportExcel(List<ReceiptRecord> items) async {
    widget.controller.setSuppressResumeReconnect(true);
    try {
      final s = widget.controller.settings;
      final label = _periodLabel;
      final bytes = ExcelExportService.buildWorkbook(
        storeName: s.storeName,
        storePhone: s.storePhone,
        periodLabel: label,
        receipts: items,
      );
      final safePeriod = label
          .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
          .replaceAll(RegExp(r'^_+|_+$'), '');
      final saved = await _filesChannel.invokeMethod<bool>(
        'saveBinaryFile',
        {
          'fileName': 'PrintReceipt_Laporan_$safePeriod.xlsx',
          'bytes': bytes,
          'mimeType':
              'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        },
      );
      if (!mounted) return;
      if (saved == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Laporan Excel (.xlsx) berhasil disimpan.'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengekspor Excel: $e')),
      );
    } finally {
      Future<void>.delayed(const Duration(milliseconds: 800), () {
        widget.controller.setSuppressResumeReconnect(false);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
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
          title: const Text('Laporan Struk'),
          centerTitle: true,
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Center(
                child: M3Card(
                  borderRadius: 999,
                  padding: EdgeInsets.zero,
                  color: AppColors.surfaceContainerLow,
                  borderColor: AppColors.outlineVariant,
                  onTap: () {
                    final start = _rangeStart;
                    final end = _rangeEndExclusive;
                    final items = widget.controller.receipts
                        .where(
                          (r) =>
                              !r.createdAt.isBefore(start) &&
                              r.createdAt.isBefore(end),
                        )
                        .toList();
                    _exportExcel(items);
                  },
                  child: SizedBox(
                    width: 38,
                    height: 38,
                    child: Icon(
                      Icons.file_download_outlined,
                      size: 20,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        body: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final start = _rangeStart;
            final end = _rangeEndExclusive;
            final items = widget.controller.receipts.where((r) {
              return !r.createdAt.isBefore(start) && r.createdAt.isBefore(end);
            }).toList();

            final totalAmount = items.fold<int>(0, (s, r) => s + r.total);
            final totalAdmin = items.fold<int>(0, (s, r) => s + r.adminFee);

            final transferList =
                items.where((r) => r.type == ReceiptType.transfer).toList();
            final penjualanList =
                items.where((r) => r.type == ReceiptType.penjualan).toList();
            final tokenList =
                items.where((r) => r.type == ReceiptType.tokenListrik).toList();
            final tagihanList =
                items.where((r) => r.type == ReceiptType.tagihan).toList();

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
              children: [
                // Period switcher (Harian / Mingguan / Bulanan)
                M3SegmentedSwitch<_ReportPeriod>(
                  values: _ReportPeriod.values,
                  selectedValue: _period,
                  labelBuilder: (p) => p.label,
                  height: 42,
                  fontSize: 13,
                  onChanged: (p) => setState(() {
                    _period = p;
                    _anchor = DateTime.now();
                    _customRange = null;
                  }),
                ),
                const SizedBox(height: 12),

                // Tappable custom date picker pill
                KeyedSubtree(
                  key: _calendarBtnKey,
                  child: M3Card(
                    borderRadius: 999,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 11,
                    ),
                    color: AppColors.surfaceContainerLow,
                    borderColor: AppColors.outlineVariant,
                    onTap: _pickCustomDate,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.calendar_today_rounded,
                          size: 16,
                          color: AppColors.isDark
                              ? AppColors.lime
                              : AppColors.secondary,
                        ),
                        const SizedBox(width: 9),
                        Flexible(
                          child: Text(
                            _periodLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 19,
                          color: AppColors.inkSubtle,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Hero summary card
                M3Card(
                  borderRadius: 24,
                  padding: const EdgeInsets.all(20),
                  color: AppColors.darkCard,
                  borderColor:
                      AppColors.isDark ? AppColors.outlineVariant : null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Total ${_period.label}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFFB5BECC),
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              color: AppColors.darkCardSurface,
                            ),
                            child: Text(
                              '${items.length} struk',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFFE1E6EE),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        ReceiptFormatter.rupiah(totalAmount),
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w700,
                          color: AppColors.lime,
                          letterSpacing: -0.8,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Total admin: ${ReceiptFormatter.rupiah(totalAdmin)}',
                        style: const TextStyle(
                          fontSize: 12.2,
                          color: Color(0xFFB5BECC),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Breakdown by receipt type
                Text(
                  'Ringkasan',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                _BreakdownRow(
                  radius: m3GroupBorderRadius(0, 4),
                  icon: Icons.swap_horiz_rounded,
                  iconBg: AppColors.primaryContainer,
                  iconColor: AppColors.ink,
                  label: 'Transfer',
                  count: transferList.length,
                  total: transferList.fold(0, (s, r) => s + r.total),
                ),
                const SizedBox(height: 3),
                _BreakdownRow(
                  radius: m3GroupBorderRadius(1, 4),
                  icon: Icons.shopping_bag_outlined,
                  iconBg: AppColors.limeContainer,
                  iconColor: AppColors.secondary,
                  label: 'Penjualan',
                  count: penjualanList.length,
                  total: penjualanList.fold(0, (s, r) => s + r.total),
                ),
                const SizedBox(height: 3),
                _BreakdownRow(
                  radius: m3GroupBorderRadius(2, 4),
                  icon: Icons.bolt_rounded,
                  iconBg: AppColors.tertiaryContainer,
                  iconColor: AppColors.tertiary,
                  label: 'Token PLN',
                  count: tokenList.length,
                  total: tokenList.fold(0, (s, r) => s + r.total),
                ),
                const SizedBox(height: 3),
                _BreakdownRow(
                  radius: m3GroupBorderRadius(3, 4),
                  icon: Icons.receipt_long_rounded,
                  iconBg: AppColors.secondaryContainer,
                  iconColor: AppColors.secondary,
                  label: 'Tagihan',
                  count: tagihanList.length,
                  total: tagihanList.fold(0, (s, r) => s + r.total),
                ),
                const SizedBox(height: 20),

                // Transaction list for selected period
                Text(
                  'Daftar Struk (${items.length})',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                if (items.isEmpty)
                  M3Card(
                    borderRadius: 20,
                    padding: const EdgeInsets.symmetric(
                      vertical: 28,
                      horizontal: 18,
                    ),
                    color: AppColors.surfaceContainerLow,
                    borderColor: AppColors.outlineVariant,
                    child: Column(
                      children: [
                        Icon(
                          Icons.bar_chart_rounded,
                          size: 36,
                          color: AppColors.inkSubtle,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Belum ada transaksi pada periode ini',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Column(
                    children: List.generate(items.length, (i) {
                      final record = items[i];
                      return Padding(
                        padding: EdgeInsets.only(
                          bottom: i == items.length - 1 ? 0 : 3,
                        ),
                        child: M3Card(
                          customBorderRadius:
                              m3GroupBorderRadius(i, items.length),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          color: AppColors.surfaceContainerLow,
                          onTap: () {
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
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  color: record.type.containerColor,
                                ),
                                child: Icon(
                                  record.type.icon,
                                  color: record.type.color,
                                  size: 21,
                                ),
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
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.ink,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${record.type.shortLabel} • ${ReceiptFormatter.dateTimeShort(record.createdAt)}',
                                      style: TextStyle(
                                        fontSize: 11.2,
                                        color: AppColors.inkSubtle,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                ReceiptFormatter.rupiah(record.total),
                                style: TextStyle(
                                  fontSize: 13.2,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.ink,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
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
        ),
      ),
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({
    required this.radius,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.count,
    required this.total,
  });

  final BorderRadius radius;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final int count;
  final int total;

  @override
  Widget build(BuildContext context) {
    return M3Card(
      customBorderRadius: radius,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      color: AppColors.surfaceContainerLow,
      borderColor: AppColors.isDark ? AppColors.outlineVariant : null,
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              color: iconBg,
            ),
            child: Icon(icon, color: iconColor, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.8,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                  ),
                ),
                Text(
                  '$count struk',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.inkSubtle,
                  ),
                ),
              ],
            ),
          ),
          Text(
            ReceiptFormatter.rupiah(total),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppColors.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _PickerResult {
  const _PickerResult({this.date, this.range});

  final DateTime? date;
  final DateTimeRange? range;
}

class _CustomCalendarDialog extends StatefulWidget {
  const _CustomCalendarDialog({
    required this.period,
    required this.initialAnchor,
    required this.initialRange,
    required this.today,
    required this.months,
  });

  final _ReportPeriod period;
  final DateTime initialAnchor;
  final DateTimeRange initialRange;
  final DateTime today;
  final List<String> months;

  @override
  State<_CustomCalendarDialog> createState() => _CustomCalendarDialogState();
}

class _CustomCalendarDialogState extends State<_CustomCalendarDialog> {
  static const _weekdays = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
  static const _shortMonths = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];

  static const _firstYear = 2020;

  late int _viewYear;
  late int _viewMonth;
  late DateTime _selectedDay;
  DateTime? _rangeStart;
  DateTime? _rangeEnd;
  late final PageController _pageCtrl;

  bool get _isMonthly => widget.period == _ReportPeriod.monthly;

  int get _totalPages => _isMonthly
      ? (widget.today.year - _firstYear + 1)
      : ((widget.today.year - _firstYear) * 12 + widget.today.month);

  int _pageIndexFor(int year, int month) => _isMonthly
      ? (year - _firstYear)
      : ((year - _firstYear) * 12 + (month - 1));

  @override
  void initState() {
    super.initState();
    final init = widget.initialAnchor.isAfter(widget.today)
        ? widget.today
        : widget.initialAnchor;
    _viewYear = init.year;
    _viewMonth = init.month;
    _selectedDay = DateTime(init.year, init.month, init.day);
    _rangeStart = DateTime(
      widget.initialRange.start.year,
      widget.initialRange.start.month,
      widget.initialRange.start.day,
    );
    _rangeEnd = DateTime(
      widget.initialRange.end.year,
      widget.initialRange.end.month,
      widget.initialRange.end.day,
    );
    _pageCtrl = PageController(
      initialPage: _pageIndexFor(_viewYear, _viewMonth).clamp(0, _totalPages - 1),
    );
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  void _goToOffset(int delta) {
    final current = _pageCtrl.hasClients
        ? (_pageCtrl.page?.round() ?? _pageIndexFor(_viewYear, _viewMonth))
        : _pageIndexFor(_viewYear, _viewMonth);
    final target = (current + delta).clamp(0, _totalPages - 1);
    if (target == current) return;
    _pageCtrl.animateToPage(
      target,
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeOutQuart,
    );
  }

  void _onPageChanged(int index) {
    setState(() {
      if (_isMonthly) {
        _viewYear = _firstYear + index;
      } else {
        _viewYear = _firstYear + (index ~/ 12);
        _viewMonth = (index % 12) + 1;
      }
    });
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool _isAfterToday(DateTime d) => d.isAfter(widget.today);

  void _onDayTap(DateTime d) {
    if (_isAfterToday(d)) return;

    if (widget.period == _ReportPeriod.daily) {
      Navigator.of(context).pop(_PickerResult(date: d));
      return;
    }

    // Weekly / custom range selection (max 7 days inclusive)
    setState(() {
      if (_rangeStart == null || (_rangeStart != null && _rangeEnd != null)) {
        _rangeStart = d;
        _rangeEnd = null;
      } else if (d.isBefore(_rangeStart!)) {
        final diff = _rangeStart!.difference(d).inDays;
        final clampedStart = diff > 6
            ? _rangeStart!.subtract(const Duration(days: 6))
            : d;
        _rangeEnd = _rangeStart;
        _rangeStart = clampedStart;
      } else {
        final diff = d.difference(_rangeStart!).inDays;
        final clampedEnd =
            diff > 6 ? _rangeStart!.add(const Duration(days: 6)) : d;
        _rangeEnd = clampedEnd.isAfter(widget.today) ? widget.today : clampedEnd;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isMonthly = widget.period == _ReportPeriod.monthly;
    final isWeekly = widget.period == _ReportPeriod.weekly;

    return Material(
      color: Colors.transparent,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.all(18),
        constraints: const BoxConstraints(maxWidth: 380),
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: AppColors.outlineVariant),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 28,
              offset: const Offset(0, 12),
              spreadRadius: -8,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Row(
              children: [
                Text(
                  isMonthly
                      ? 'Pilih Bulan'
                      : isWeekly
                          ? 'Pilih Rentang Tanggal'
                          : 'Pilih Tanggal',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const Spacer(),
                M3Card(
                  borderRadius: 999,
                  padding: EdgeInsets.zero,
                  color: AppColors.surfaceContainer,
                  onTap: () => Navigator.of(context).pop(),
                  child: SizedBox(
                    width: 32,
                    height: 32,
                    child: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: AppColors.inkMuted,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Month / Year switcher pill
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                children: [
                  Builder(
                    builder: (_) {
                      final canPrev = _pageIndexFor(_viewYear, _viewMonth) > 0;
                      return Opacity(
                        opacity: canPrev ? 1.0 : 0.35,
                        child: M3Card(
                          borderRadius: 999,
                          padding: EdgeInsets.zero,
                          color: AppColors.surfaceContainerLow,
                          onTap: canPrev ? () => _goToOffset(-1) : null,
                          child: SizedBox(
                            width: 32,
                            height: 32,
                            child: Icon(
                              Icons.chevron_left_rounded,
                              size: 20,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: child,
                      ),
                      child: Text(
                        isMonthly
                            ? '$_viewYear'
                            : '${widget.months[_viewMonth - 1]} $_viewYear',
                        key: ValueKey('title-$_viewYear-$_viewMonth-$isMonthly'),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ),
                  Builder(
                    builder: (_) {
                      final canNext = _pageIndexFor(_viewYear, _viewMonth) <
                          _totalPages - 1;
                      return Opacity(
                        opacity: canNext ? 1.0 : 0.35,
                        child: M3Card(
                          borderRadius: 999,
                          padding: EdgeInsets.zero,
                          color: AppColors.surfaceContainerLow,
                          onTap: canNext ? () => _goToOffset(1) : null,
                          child: SizedBox(
                            width: 32,
                            height: 32,
                            child: Icon(
                              Icons.chevron_right_rounded,
                              size: 20,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Fluid native horizontal PageView (supports swipe + arrow tap)
            SizedBox(
              height: isMonthly ? 204 : 284,
              child: PageView.builder(
                controller: _pageCtrl,
                physics: const BouncingScrollPhysics(),
                itemCount: _totalPages,
                onPageChanged: _onPageChanged,
                itemBuilder: (context, index) {
                  if (isMonthly) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: _buildMonthGrid(_firstYear + index),
                    );
                  }
                  final year = _firstYear + (index ~/ 12);
                  final month = (index % 12) + 1;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: _buildDayGrid(isWeekly, year, month),
                  );
                },
              ),
            ),

            if (isWeekly) ...[
              const SizedBox(height: 10),
              Text(
                _rangeStart != null && _rangeEnd != null
                    ? 'Dipilih ${(_rangeEnd!.difference(_rangeStart!).inDays) + 1} tanggal (maks. 7 tanggal)'
                    : 'Pilih tanggal akhir (maks. 7 tanggal)',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.inkSubtle,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.surfaceContainer,
                        foregroundColor: AppColors.ink,
                        elevation: 0,
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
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
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      onPressed: _rangeStart == null
                          ? null
                          : () {
                              final end = _rangeEnd ?? _rangeStart!;
                              Navigator.of(context).pop(
                                _PickerResult(
                                  range: DateTimeRange(
                                    start: _rangeStart!,
                                    end: end,
                                  ),
                                ),
                              );
                            },
                      child: const Text(
                        'Terapkan',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMonthGrid(int year) {
    return Column(
      children: List.generate(4, (row) {
        return Padding(
          padding: EdgeInsets.only(bottom: row == 3 ? 0 : 8),
          child: Row(
            children: List.generate(3, (col) {
              final monthIndex = row * 3 + col + 1;
              final isSelected = year == widget.initialAnchor.year &&
                  monthIndex == widget.initialAnchor.month;
              final isFuture = year > widget.today.year ||
                  (year == widget.today.year &&
                      monthIndex > widget.today.month);

              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: col == 2 ? 0 : 8),
                  child: Opacity(
                    opacity: isFuture ? 0.32 : 1.0,
                    child: M3Card(
                      borderRadius: 14,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      color: isSelected ? AppColors.lime : AppColors.surface,
                      borderColor: isSelected
                          ? AppColors.outline
                          : AppColors.outlineVariant,
                      onTap: isFuture
                          ? null
                          : () => Navigator.of(context).pop(
                                _PickerResult(
                                  date: DateTime(year, monthIndex, 1),
                                ),
                              ),
                      child: Text(
                        _shortMonths[monthIndex - 1],
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.2,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected ? AppColors.onLime : AppColors.ink,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        );
      }),
    );
  }

  Widget _buildDayGrid(bool isWeekly, int year, int month) {
    final firstOfMonth = DateTime(year, month, 1);
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final leadingEmpty = firstOfMonth.weekday - 1;
    final totalCells = leadingEmpty + daysInMonth;
    final rows = (totalCells / 7).ceil();

    return Column(
      children: [
        // Weekday header
        Row(
          children: _weekdays
              .map(
                (w) => Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      w,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.2,
                        fontWeight: FontWeight.w600,
                        color: AppColors.inkSubtle,
                      ),
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        // Days grid
        ...List.generate(rows, (row) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: List.generate(7, (col) {
                final cellIndex = row * 7 + col;
                final dayNum = cellIndex - leadingEmpty + 1;
                if (dayNum < 1 || dayNum > daysInMonth) {
                  return const Expanded(child: SizedBox(height: 38));
                }

                final date = DateTime(year, month, dayNum);
                final isFuture = _isAfterToday(date);
                final isToday = _sameDay(date, widget.today);

                bool isSelected = false;
                bool inRange = false;
                if (isWeekly) {
                  if (_rangeStart != null && _sameDay(date, _rangeStart!)) {
                    isSelected = true;
                  }
                  if (_rangeEnd != null && _sameDay(date, _rangeEnd!)) {
                    isSelected = true;
                  }
                  if (_rangeStart != null &&
                      _rangeEnd != null &&
                      date.isAfter(_rangeStart!) &&
                      date.isBefore(_rangeEnd!)) {
                    inRange = true;
                  }
                } else {
                  isSelected = _sameDay(date, _selectedDay);
                }

                return Expanded(
                  child: GestureDetector(
                    onTap: isFuture ? null : () => _onDayTap(date),
                    child: Container(
                      height: 38,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.lime
                            : inRange
                                ? AppColors.limeContainer
                                : Colors.transparent,
                        borderRadius: BorderRadius.circular(999),
                        border: isToday && !isSelected
                            ? Border.all(
                                color: AppColors.isDark
                                    ? AppColors.lime
                                    : AppColors.outline,
                                width: 1.2,
                              )
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: Opacity(
                        opacity: isFuture ? 0.28 : 1.0,
                        child: Text(
                          '$dayNum',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: isSelected || isToday
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isSelected
                                ? AppColors.onLime
                                : inRange
                                    ? AppColors.onSecondaryContainer
                                    : AppColors.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          );
        }),
      ],
    );
  }
}
