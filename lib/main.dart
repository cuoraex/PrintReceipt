import 'dart:async';

import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'controllers/app_controller.dart';
import 'models/receipt_record.dart';
import 'screens/splash_screen.dart';
import 'theme/material3_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  final controller = AppController();
  await controller.init();

  runApp(PrintReceiptApp(controller: controller));
}

class PrintReceiptApp extends StatelessWidget {
  const PrintReceiptApp({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final palette = controller.settings.themePalette;
        final mode = controller.settings.themeMode;
        final platformBrightness =
            WidgetsBinding.instance.platformDispatcher.platformBrightness;
        final isDark = switch (mode) {
          AppThemeMode.light => false,
          AppThemeMode.dark => true,
          AppThemeMode.system => platformBrightness == Brightness.dark,
        };

        AppColors.applyPalette(palette, isDark: isDark);
        final launchBg = AppColors.surface;
        unawaited(
          const MethodChannel('com.printreceipt/theme')
              .invokeMethod<bool>(
                'setDarkTheme',
                {
                  'isDark': isDark,
                  'launchBgColor': launchBg.toARGB32(),
                },
              )
              .catchError((_) => false),
        );

        final overlayStyle = SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness:
              isDark ? Brightness.light : Brightness.dark,
          statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness:
              isDark ? Brightness.light : Brightness.dark,
        );
        SystemChrome.setSystemUIOverlayStyle(overlayStyle);

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayStyle,
          child: MaterialApp(
            title: 'PrintReceipt',
            debugShowCheckedModeBanner: false,
            theme: buildMaterial3Theme(palette, isDark),
            builder: (context, child) {
              final mq = MediaQuery.of(context);
              return MediaQuery(
                data: mq.copyWith(
                  textScaler: mq.textScaler.clamp(
                    minScaleFactor: 0.85,
                    maxScaleFactor: 1.08,
                  ),
                ),
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: SplashScreen(controller: controller),
          ),
        );
      },
    );
  }
}
