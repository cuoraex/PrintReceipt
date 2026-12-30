import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/material3_theme.dart';

/// Reusable Material 3 segmented pill switcher with a smoothly sliding
/// highlight indicator (used for 58mm/80mm, Sedang/Besar, Kecil/Sedang/Besar,
/// and Semua/Transfer/Token/Tagihan).
class M3SegmentedSwitch<T> extends StatelessWidget {
  const M3SegmentedSwitch({
    super.key,
    required this.values,
    required this.selectedValue,
    required this.labelBuilder,
    required this.onChanged,
    this.activeColor,
    this.activeTextColor,
    this.trackColor,
    this.height = 38,
    this.fontSize = 12,
    this.horizontalPadding = 12,
  });

  final List<T> values;
  final T selectedValue;
  final String Function(T value) labelBuilder;
  final ValueChanged<T> onChanged;
  final Color? activeColor;
  final Color? activeTextColor;
  final Color? trackColor;
  final double height;
  final double fontSize;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final index = values.indexOf(selectedValue).clamp(0, values.length - 1);
    final alignX = values.length <= 1
        ? 0.0
        : -1.0 + (2.0 * index / (values.length - 1));
    final pillColor = activeColor ?? AppColors.lime;
    final selectedInk = activeTextColor ?? AppColors.onLime;

    return Container(
      height: height,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: trackColor ?? AppColors.surfaceContainerLow,
        border: Border.all(
          color: AppColors.outlineVariant,
          width: 1.0,
        ),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            alignment: Alignment(alignX, 0),
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            child: FractionallySizedBox(
              widthFactor: 1 / values.length,
              heightFactor: 1.0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: pillColor,
                  border: Border.all(
                    color: AppColors.outline,
                    width: 1.0,
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: List.generate(values.length, (i) {
              final value = values[i];
              final active = i == index;
              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (!active) {
                      HapticFeedback.selectionClick();
                      onChanged(value);
                    }
                  },
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: horizontalPadding / 2,
                      ),
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        style: DefaultTextStyle.of(context).style.copyWith(
                              fontSize: fontSize,
                              fontWeight:
                                  active ? FontWeight.w600 : FontWeight.w400,
                              color: active ? selectedInk : AppColors.inkSubtle,
                            ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            labelBuilder(value),
                            maxLines: 1,
                          ),
                        ),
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
  }
}

/// Smooth horizontal slide route for opening & closing secondary screens.
Route<T> m3SlideRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 340),
    reverseTransitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (_, _, _) => page,
    transitionsBuilder: (_, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutQuart,
        reverseCurve: Curves.easeInCubic,
      );
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(1.0, 0.0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      );
    },
  );
}

/// Returns Android 16 / Material 3 Expressive grouped-list corner radii:
/// outer ends rounded (`22`), inner junctions subtle (`6`).
BorderRadius m3GroupBorderRadius(
  int index,
  int count, {
  double outer = 22,
  double inner = 6,
}) {
  if (count <= 1) return BorderRadius.circular(outer);
  if (index == 0) {
    return BorderRadius.vertical(
      top: Radius.circular(outer),
      bottom: Radius.circular(inner),
    );
  }
  if (index == count - 1) {
    return BorderRadius.vertical(
      top: Radius.circular(inner),
      bottom: Radius.circular(outer),
    );
  }
  return BorderRadius.circular(inner);
}

/// Subtle tactile press-scale wrapper using Listener so it never interferes
/// with InkWell ripple or tap gestures inside.
class _PressScale extends StatefulWidget {
  const _PressScale({required this.child});

  final Widget child;

  @override
  State<_PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<_PressScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => setState(() => _pressed = true),
      onPointerUp: (_) => setState(() => _pressed = false),
      onPointerCancel: (_) => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.965 : 1.0,
        duration: Duration(milliseconds: _pressed ? 100 : 190),
        curve: _pressed ? Curves.easeOutCubic : Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

/// Material 3 tonal surface card with customizable expressive corner radii.
class M3Card extends StatelessWidget {
  const M3Card({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 24,
    this.customBorderRadius,
    this.color,
    this.borderColor,
    this.onTap,
    this.elevation = 0,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final BorderRadius? customBorderRadius;
  final Color? color;
  final Color? borderColor;
  final VoidCallback? onTap;
  final double elevation;

  @override
  Widget build(BuildContext context) {
    final radius = customBorderRadius ?? BorderRadius.circular(borderRadius);
    final fill = color ?? AppColors.surfaceContainerLow;
    final outline = borderColor;

    final inner = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: outline != null ? Border.all(color: outline, width: 1.0) : null,
      ),
      child: child,
    );

    final card = Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: elevation > 0
            ? [
                BoxShadow(
                  color: AppColors.ink.withValues(alpha: 0.06),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                  spreadRadius: -8,
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          color: fill,
          child: onTap == null
              ? inner
              : InkWell(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    onTap!();
                  },
                  splashColor: AppColors.ink.withValues(alpha: 0.06),
                  highlightColor: AppColors.ink.withValues(alpha: 0.03),
                  child: inner,
                ),
        ),
      ),
    );

    return onTap == null ? card : _PressScale(child: card);
  }
}

/// Compact Material 3 tonal status chip.
class M3StatusChip extends StatelessWidget {
  const M3StatusChip({
    super.key,
    required this.label,
    required this.dotColor,
    this.icon,
    this.onTap,
  });

  final String label;
  final Color dotColor;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return M3Card(
      borderRadius: 999,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      color: dotColor.withValues(alpha: 0.12),
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: dotColor),
            const SizedBox(width: 5),
          ] else ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: dotColor,
                letterSpacing: -0.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Crisp white floating pill navigation bar with a sliding Obsidian Black
/// active circle (matching the reference design).
class M3FloatingNavBar extends StatelessWidget {
  const M3FloatingNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  static const _items = <_NavItem>[
    _NavItem(
      label: 'Beranda',
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
    ),
    _NavItem(
      label: 'Produk',
      icon: Icons.inventory_2_outlined,
      activeIcon: Icons.inventory_2_rounded,
    ),
    _NavItem(
      label: 'Printer',
      icon: Icons.print_outlined,
      activeIcon: Icons.print_rounded,
    ),
    _NavItem(
      label: 'Setelan',
      icon: Icons.settings_outlined,
      activeIcon: Icons.settings_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final screenW = MediaQuery.sizeOf(context).width;
    final isCompact = screenW < 380;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        isCompact ? 12 : 20,
        0,
        isCompact ? 12 : 20,
        bottomPadding > 0 ? bottomPadding + (isCompact ? 8 : 10) : (isCompact ? 12 : 18),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF141517).withValues(alpha: 0.08),
              blurRadius: isCompact ? 16 : 24,
              offset: const Offset(0, 8),
              spreadRadius: -8,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: BackdropFilter(
            filter: ImageFilter.blur(
              sigmaX: isCompact ? 10 : 14,
              sigmaY: isCompact ? 10 : 14,
            ),
            child: Container(
              height: isCompact ? 58 : 64,
              padding: const EdgeInsets.all(4.5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                color: AppColors.surfaceContainerLow.withValues(alpha: 0.94),
                border: Border.all(
                  color: AppColors.isDark
                      ? AppColors.lime.withValues(alpha: 0.42)
                      : AppColors.darkCard.withValues(alpha: 0.22),
                  width: 1.0,
                ),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final totalW = constraints.maxWidth;
                  final count = _items.length;
                  final extra = isCompact ? 26.0 : 38.0;
                  final baseW = (totalW - extra) / count;
                  final activeBg =
                      AppColors.isDark ? AppColors.lime : AppColors.darkCard;
                  final activeFg =
                      AppColors.isDark ? AppColors.onLime : AppColors.lime;

                  return Stack(
                    children: [
                      // Single smoothly gliding active capsule
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 360),
                        curve: Curves.easeOutQuart,
                        top: 0,
                        bottom: 0,
                        left: currentIndex * baseW,
                        width: baseW + extra,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            color: activeBg,
                          ),
                        ),
                      ),
                      // Tab slots smoothly shifting out of the way of the capsule
                      ...List.generate(count, (index) {
                        final item = _items[index];
                        final selected = index == currentIndex;
                        final left = index * baseW +
                            (index > currentIndex ? extra : 0.0);
                        final width = selected ? baseW + extra : baseW;

                        return AnimatedPositioned(
                          duration: const Duration(milliseconds: 360),
                          curve: Curves.easeOutQuart,
                          top: 0,
                          bottom: 0,
                          left: left,
                          width: width,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              if (!selected) {
                                HapticFeedback.selectionClick();
                              }
                              onTap(index);
                            },
                            child: Center(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    selected ? item.activeIcon : item.icon,
                                    size: 21,
                                    color: selected
                                        ? activeFg
                                        : AppColors.inkSubtle,
                                  ),
                                  if (selected) ...[
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        item.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.fade,
                                        softWrap: false,
                                        style: DefaultTextStyle.of(context)
                                            .style
                                            .copyWith(
                                              fontSize: 12.6,
                                              fontWeight: FontWeight.w600,
                                              color: activeFg,
                                              letterSpacing: -0.1,
                                            ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
}

/// Material 3 filled pill button for primary actions.
class M3FilledButton extends StatelessWidget {
  const M3FilledButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.color,
    this.foregroundColor,
    this.borderColor,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color? color;
  final Color? foregroundColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final fg = foregroundColor ?? Colors.white;
    final radius = BorderRadius.circular(999);
    final button = Opacity(
      opacity: enabled ? 1.0 : 0.45,
      child: Material(
        color: color ?? AppColors.primary,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: borderColor != null
              ? BorderSide(color: borderColor!, width: 1.0)
              : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: enabled
              ? () {
                  HapticFeedback.mediumImpact();
                  onPressed!();
                }
              : null,
          child: SizedBox(
            height: 52,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, color: fg, size: 19),
                  const SizedBox(width: 8),
                ],
                Text(
                  label,
                  style: TextStyle(
                    color: fg,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return enabled ? _PressScale(child: button) : button;
  }
}

/// Material 3 outlined/filled text field.
class M3TextField extends StatelessWidget {
  const M3TextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.prefixIcon,
    this.keyboardType,
    this.inputFormatters,
    this.maxLines = 1,
    this.onChanged,
    this.suffix,
    this.validator,
    this.textAlign = TextAlign.start,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final IconData? prefixIcon;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final int maxLines;
  final ValueChanged<String>? onChanged;
  final Widget? suffix;
  final String? Function(String?)? validator;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12.2,
            fontWeight: FontWeight.w500,
            color: AppColors.inkMuted,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          textAlign: textAlign,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          maxLines: maxLines,
          onChanged: onChanged,
          onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
          validator: validator,
          style: TextStyle(
            fontSize: 14.2,
            fontWeight: FontWeight.w400,
            color: AppColors.ink,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w400,
              color: AppColors.inkSubtle.withValues(alpha: 0.72),
            ),
            prefixIcon: prefixIcon != null
                ? Icon(prefixIcon, size: 18, color: AppColors.inkSubtle)
                : null,
            suffixIcon: suffix,
            filled: true,
            fillColor: AppColors.surfaceContainerLow,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 13,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(22),
              borderSide: BorderSide(color: AppColors.outline),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(22),
              borderSide: BorderSide(color: AppColors.outline),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(22),
              borderSide: BorderSide(color: AppColors.primary, width: 1.4),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(22),
              borderSide: BorderSide(color: AppColors.error, width: 1.2),
            ),
          ),
        ),
      ],
    );
  }
}

/// Reusable circular Material 3 back button matching the active app theme.
class M3BackButton extends StatelessWidget {
  const M3BackButton({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 14),
      child: Center(
        child: M3Card(
          borderRadius: 999,
          padding: EdgeInsets.zero,
          color: AppColors.surfaceContainerLow,
          borderColor: AppColors.outlineVariant,
          onTap: onPressed ?? () => Navigator.of(context).maybePop(),
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(
              Icons.arrow_back_rounded,
              size: 20,
              color: AppColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows a gentle warning dialog when a scanned screenshot shares the same
/// SN / reference number as an already-saved receipt.
/// Returns `true` if the user chooses to continue anyway.
Future<bool> showDuplicateReceiptDialog(
  BuildContext context, {
  required String existingDate,
  required String existingTitle,
  required String existingAmount,
  required String externalRef,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: AppColors.outlineVariant),
      ),
      title: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.tertiaryContainer,
            ),
            child: Icon(
              Icons.warning_amber_rounded,
              color: AppColors.tertiary,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Struk Terdeteksi Duplikat',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
          ),
        ],
      ),
      content: Text(
        'Transaksi dengan SN/Ref ini sudah pernah tercatat sebelumnya:\n\n'
        '• $existingTitle\n'
        '• $existingAmount\n'
        '• $existingDate\n'
        '• SN: $externalRef\n\n'
        'Tetap lanjutkan membuka struk ini?',
        style: TextStyle(
          fontSize: 13,
          height: 1.45,
          color: AppColors.inkMuted,
        ),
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
                  minimumSize: const Size.fromHeight(44),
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
                  minimumSize: const Size.fromHeight(44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Tetap Lanjut'),
              ),
            ),
          ],
        ),
      ],
    ),
  );
  return result == true;
}

/// Shared swipe-left wrapper revealing a seamless Delete button attached to
/// the card's right edge, clipped to [borderRadius].
class M3SwipeToRevealDelete extends StatefulWidget {
  const M3SwipeToRevealDelete({
    super.key,
    required this.borderRadius,
    required this.isOpen,
    this.enabled = true,
    required this.onOpenChanged,
    required this.onDelete,
    required this.child,
  });

  final BorderRadius borderRadius;
  final bool isOpen;
  final bool enabled;
  final ValueChanged<bool> onOpenChanged;
  final VoidCallback onDelete;
  final Widget child;

  @override
  State<M3SwipeToRevealDelete> createState() => _M3SwipeToRevealDeleteState();
}

class _M3SwipeToRevealDeleteState extends State<M3SwipeToRevealDelete> {
  static const double _actionWidth = 58;
  double _dragOffset = 0;
  bool _dragging = false;
  bool _pressedDelete = false;

  @override
  void didUpdateWidget(covariant M3SwipeToRevealDelete oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && oldWidget.enabled) {
      _dragging = false;
      _dragOffset = 0;
    } else if (!widget.isOpen && oldWidget.isOpen && !_dragging) {
      _dragOffset = 0;
    }
  }

  double get _currentOffset {
    if (_dragging) return _dragOffset;
    return widget.isOpen ? -_actionWidth : 0;
  }

  void _onDragStart(DragStartDetails _) {
    _dragging = true;
    _dragOffset = widget.isOpen ? -_actionWidth : 0;
  }

  void _onDragUpdate(DragUpdateDetails details) {
    setState(() {
      _dragOffset = (_dragOffset + details.delta.dx).clamp(-_actionWidth, 0.0);
    });
  }

  void _onDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final shouldOpen = velocity < -200 || _dragOffset <= -_actionWidth * 0.45;
    setState(() {
      _dragging = false;
      _dragOffset = shouldOpen ? -_actionWidth : 0;
    });
    widget.onOpenChanged(shouldOpen);
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = AppColors.isDark
        ? AppColors.errorContainer
        : const Color(0xFFB71C1C);
    final fgColor = AppColors.isDark ? AppColors.error : Colors.white;
    final duration = _dragging
        ? Duration.zero
        : const Duration(milliseconds: 220);

    final showAction = _dragging || _currentOffset < -0.5;

    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: GestureDetector(
        onHorizontalDragStart: widget.enabled ? _onDragStart : null,
        onHorizontalDragUpdate: widget.enabled ? _onDragUpdate : null,
        onHorizontalDragEnd: widget.enabled ? _onDragEnd : null,
        child: Stack(
          children: [
            if (showAction)
              Positioned(
                top: 0,
                bottom: 0,
                right: -_actionWidth,
                width: _actionWidth + 24,
                child: AnimatedContainer(
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  transform: Matrix4.translationValues(_currentOffset, 0, 0),
                  child: Material(
                    color: bgColor,
                    child: InkWell(
                      onTap: widget.onDelete,
                      child: const Padding(
                        padding: EdgeInsets.only(left: 24),
                        child: SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),
              ),
            if (showAction)
              Positioned(
                top: 0,
                bottom: 0,
                right: -_actionWidth,
                width: _actionWidth,
                child: AnimatedContainer(
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  transform: Matrix4.translationValues(_currentOffset, 0, 0),
                  child: IgnorePointer(
                    ignoring: _currentOffset > -20,
                    child: Listener(
                      onPointerDown: (_) =>
                          setState(() => _pressedDelete = true),
                      onPointerUp: (_) =>
                          setState(() => _pressedDelete = false),
                      onPointerCancel: (_) =>
                          setState(() => _pressedDelete = false),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: widget.onDelete,
                        child: AnimatedScale(
                          scale: _pressedDelete ? 0.84 : 1.0,
                          duration: Duration(
                            milliseconds: _pressedDelete ? 90 : 180,
                          ),
                          curve: _pressedDelete
                              ? Curves.easeOutCubic
                              : Curves.easeOutBack,
                          child: Center(
                            child: Icon(
                              Icons.delete_outline_rounded,
                              color: fgColor,
                              size: 21,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            AnimatedContainer(
              duration: duration,
              curve: Curves.easeOutCubic,
              transform: Matrix4.translationValues(_currentOffset, 0, 0),
              child: widget.child,
            ),
          ],
        ),
      ),
    );
  }
}
