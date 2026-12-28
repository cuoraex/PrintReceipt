import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Folio-inspired minimal, calm editorial palette (paper-white, charcoal ink,
/// muted accents, hairline borders).
class AppColors {
  // Primary charcoal ink & calm neutrals
  static const Color ink = Color(0xFF1A1A1D);
  static const Color inkMuted = Color(0xFF52525B);
  static const Color inkSubtle = Color(0xFF8A8A93);

  // Subtle paper surfaces & hairlines
  static const Color paper = Color(0xFFFFFFFF);
  static const Color surface = Color(0xFFF7F7F9);
  static const Color hairline = Color(0xFFE9E9EE);

  // Muted Folio editorial accents (no harsh neon)
  static const Color blue = Color(0xFF2F5580);      // Calm slate blue
  static const Color blueSoft = Color(0xFF4A719E);
  static const Color cyan = Color(0xFF5A84A8);
  static const Color amber = Color(0xFFB38239);     // Warm ochre
  static const Color orange = Color(0xFF9A6A28);    // Muted amber-brown
  static const Color emerald = Color(0xFF3D6B5E);   // Calm sage green
  static const Color teal = Color(0xFF345E53);      // Deep sage
  static const Color violet = Color(0xFF5C5470);
  static const Color rose = Color(0xFF9F4A54);      // Muted rose

  // Pure white background
  static const Color bgTop = Color(0xFFFFFFFF);
  static const Color bgMid = Color(0xFFFFFFFF);
  static const Color bgBottom = Color(0xFFFFFFFF);
}

ThemeData buildPrintReceiptTheme() {
  final base = ThemeData.light(useMaterial3: true);
  final googleSansTheme = GoogleFonts.googleSansTextTheme(base.textTheme).apply(
    bodyColor: AppColors.ink,
    displayColor: AppColors.ink,
  );
  return base.copyWith(
    scaffoldBackgroundColor: Colors.transparent,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.blue,
      brightness: Brightness.light,
      surface: Colors.white,
    ),
    textTheme: googleSansTheme,
    primaryTextTheme: googleSansTheme,
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.ink.withValues(alpha: 0.90),
      contentTextStyle: GoogleFonts.googleSans(
        color: Colors.white,
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
  );
}

/// Clean pure-white background across all screens.
class GlassBackground extends StatelessWidget {
  const GlassBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.white,
      child: child,
    );
  }
}
