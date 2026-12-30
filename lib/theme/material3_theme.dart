import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/receipt_record.dart';

/// Signature PrintReceipt palette:
/// Obsidian Black + Warm Stone (`#E7E7E1`) or Deep Dark (`#111211`)
/// + selectable accent palette.
class AppColors {
  static bool _isDark = false;
  static bool get isDark => _isDark;

  static Color _accent = const Color(0xFFA8E6CF);
  static Color _accentContainer = const Color(0xFFE2F7EE);
  static Color _accentDark = const Color(0xFF1B5E44);
  static Color _onAccentContainer = const Color(0xFF124230);
  static Color _accentOutline = const Color(0xFF72BEA1);

  static void applyPalette(AppThemePalette palette, {bool isDark = false}) {
    _isDark = isDark;
    _accent = swatchFor(palette);
    _accentContainer = containerSwatchFor(palette);
    _accentDark = darkSwatchFor(palette);
    _onAccentContainer = onContainerSwatchFor(palette);
    _accentOutline = outlineSwatchFor(palette);
  }

  static Color swatchFor(AppThemePalette palette) => switch (palette) {
    AppThemePalette.electricLime => const Color(0xFFC8F135),
    AppThemePalette.warmAmber => const Color(0xFFF5C542),
    AppThemePalette.terracotta => const Color(0xFFF27B4E),
    AppThemePalette.softCoral => const Color(0xFFFF8E72),
    AppThemePalette.sageMint => const Color(0xFFA8E6CF),
    AppThemePalette.champagne => const Color(0xFFE6D3A3),
  };

  static Color containerSwatchFor(AppThemePalette palette) => switch (palette) {
    AppThemePalette.electricLime => const Color(0xFFEBF7BC),
    AppThemePalette.warmAmber => const Color(0xFFFDF3D1),
    AppThemePalette.terracotta => const Color(0xFFFCE5DB),
    AppThemePalette.softCoral => const Color(0xFFFFE6DF),
    AppThemePalette.sageMint => const Color(0xFFE2F7EE),
    AppThemePalette.champagne => const Color(0xFFF7F1E1),
  };

  static Color darkSwatchFor(AppThemePalette palette) => switch (palette) {
    AppThemePalette.electricLime => const Color(0xFF3A5E0A),
    AppThemePalette.warmAmber => const Color(0xFF7A5600),
    AppThemePalette.terracotta => const Color(0xFF8C3111),
    AppThemePalette.softCoral => const Color(0xFF8F3420),
    AppThemePalette.sageMint => const Color(0xFF1B5E44),
    AppThemePalette.champagne => const Color(0xFF6B5828),
  };

  static Color onContainerSwatchFor(AppThemePalette palette) => switch (palette) {
    AppThemePalette.electricLime => const Color(0xFF263E06),
    AppThemePalette.warmAmber => const Color(0xFF563C00),
    AppThemePalette.terracotta => const Color(0xFF64210A),
    AppThemePalette.softCoral => const Color(0xFF682314),
    AppThemePalette.sageMint => const Color(0xFF124230),
    AppThemePalette.champagne => const Color(0xFF4B3D1A),
  };

  static Color outlineSwatchFor(AppThemePalette palette) => switch (palette) {
    AppThemePalette.electricLime => const Color(0xFF9AC21E),
    AppThemePalette.warmAmber => const Color(0xFFCFA122),
    AppThemePalette.terracotta => const Color(0xFFC95E36),
    AppThemePalette.softCoral => const Color(0xFFD46D53),
    AppThemePalette.sageMint => const Color(0xFF72BEA1),
    AppThemePalette.champagne => const Color(0xFFC2AE7C),
  };

  // Obsidian Black primary & ink
  static const Color primary = Color(0xFF131413);
  static Color get primaryContainer =>
      _isDark ? const Color(0xFF363A36) : const Color(0xFFE5E6DF);
  static Color get onPrimaryContainer =>
      _isDark ? const Color(0xFFF2F3EF) : const Color(0xFF131413);

  // Dynamic accent colors driven by selected AppThemePalette
  static Color get lime => _accent;
  static Color get limeContainer => _isDark
      ? Color.alphaBlend(
          _accent.withValues(alpha: 0.16),
          const Color(0xFF292C29),
        )
      : _accentContainer;
  static const Color onLime = Color(0xFF131413);

  // Deep accent in light mode, bright accent in dark mode
  // (Tagihan / Printer Active / Semua chip / Edit icon / Stat numbers)
  static Color get secondary => _isDark ? _accent : _accentDark;
  static Color get secondaryContainer => limeContainer;
  static Color get onSecondaryContainer =>
      _isDark ? _accent : _onAccentContainer;

  // Warm Cream-Amber (Token Listrik & Cetak Struk)
  static Color get tertiary =>
      _isDark ? const Color(0xFFF5C84B) : const Color(0xFF8C6908);
  static Color get tertiaryContainer =>
      _isDark ? const Color(0xFF3E3417) : const Color(0xFFFCF2CE);
  static Color get onTertiaryContainer =>
      _isDark ? const Color(0xFFF5D56E) : const Color(0xFF5A4202);

  // Neutral accent alias
  static Color get sky => secondary;
  static Color get skyContainer => primaryContainer;
  static Color get onSkyContainer => ink;

  // Muted Blush Rose (Delete / Putuskan)
  static Color get error =>
      _isDark ? const Color(0xFFF27485) : const Color(0xFFA83546);
  static Color get errorContainer =>
      _isDark ? const Color(0xFF422127) : const Color(0xFFFAE7EA);

  // Warm stone-gray (light) or soft warm charcoal (dark)
  static Color get surface =>
      _isDark ? const Color(0xFF1E201E) : const Color(0xFFE7E7E1);
  static Color get surfaceContainerLow =>
      _isDark ? const Color(0xFF292C29) : const Color(0xFFFFFFFF);
  static Color get surfaceContainer =>
      _isDark ? const Color(0xFF353935) : const Color(0xFFDDDDD6);
  static Color get outline => _accentOutline;
  static Color get outlineVariant =>
      _isDark ? const Color(0xFF454A45) : const Color(0xFFD4D4CC);

  static const Color darkCard = Color(0xFF131413);
  static const Color darkCardSurface = Color(0xFF242624);

  static Color get ink =>
      _isDark ? const Color(0xFFF2F3EF) : const Color(0xFF131413);
  static Color get inkMuted =>
      _isDark ? const Color(0xFFC3C7BE) : const Color(0xFF52544E);
  static Color get inkSubtle =>
      _isDark ? const Color(0xFF9CA197) : const Color(0xFF7D8078);

  // Aliases used across screens
  static Color get blue => secondary;
  static Color get teal => secondary;
  static Color get emerald => secondary;
  static Color get orange => tertiary;
  static Color get amber =>
      _isDark ? const Color(0xFFF5C84B) : const Color(0xFFC08A00);
  static Color get rose => error;
  static Color get hairline => outlineVariant;
}

ThemeData buildMaterial3Theme([
  AppThemePalette palette = AppThemePalette.sageMint,
  bool isDark = false,
]) {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: AppColors.lime,
    brightness: isDark ? Brightness.dark : Brightness.light,
    surface: AppColors.surface,
    primary: isDark ? AppColors.lime : AppColors.primary,
    primaryContainer: AppColors.primaryContainer,
    secondary: AppColors.secondary,
    secondaryContainer: AppColors.secondaryContainer,
    tertiary: AppColors.tertiary,
    tertiaryContainer: AppColors.tertiaryContainer,
    error: AppColors.error,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: AppColors.surface,
  );

  final googleSansTheme = base.textTheme.apply(
    fontFamily: 'Google Sans',
    bodyColor: AppColors.ink,
    displayColor: AppColors.ink,
  );

  return base.copyWith(
    textTheme: googleSansTheme,
    primaryTextTheme: googleSansTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        fontFamily: 'Google Sans',
        fontSize: 23.4,
        fontWeight: FontWeight.w700,
        color: AppColors.ink,
        letterSpacing: -0.4,
      ),
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness:
            isDark ? Brightness.light : Brightness.dark,
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return AppColors.onLime;
        return AppColors.inkSubtle;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return AppColors.lime;
        return AppColors.surfaceContainer;
      }),
      trackOutlineColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return AppColors.outline.withValues(alpha: 0.45);
        }
        return AppColors.outlineVariant.withValues(alpha: 0.6);
      }),
    ),
    sliderTheme: SliderThemeData(
      // ignore: deprecated_member_use
      year2023: false,
      activeTrackColor: AppColors.isDark ? AppColors.lime : AppColors.outline,
      inactiveTrackColor: AppColors.outlineVariant,
      thumbColor: AppColors.isDark ? AppColors.lime : AppColors.outline,
      overlayColor: (AppColors.isDark ? AppColors.lime : AppColors.outline)
          .withValues(alpha: 0.22),
      trackHeight: 10,
      thumbSize: const WidgetStatePropertyAll(Size(6, 30)),
      trackGap: 6,
      tickMarkShape: SliderTickMarkShape.noTickMark,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      dismissDirection: DismissDirection.horizontal,
      backgroundColor: AppColors.darkCard,
      contentTextStyle: const TextStyle(
        fontFamily: 'Google Sans',
        color: Colors.white,
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  );
}

/// Warm stone-gray canvas matching the reference image.
class Material3Background extends StatelessWidget {
  const Material3Background({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.surface,
      child: child,
    );
  }
}
