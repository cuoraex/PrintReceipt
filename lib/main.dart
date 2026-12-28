import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'controllers/app_controller.dart';
import 'models/receipt_record.dart';
import 'screens/main_shell.dart';
import 'theme/material3_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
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

        SystemChrome.setSystemUIOverlayStyle(
          SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness:
                isDark ? Brightness.light : Brightness.dark,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness:
                isDark ? Brightness.light : Brightness.dark,
          ),
        );

        return MaterialApp(
          title: 'PrintReceipt',
          debugShowCheckedModeBanner: false,
          theme: buildMaterial3Theme(palette, isDark),
          home: MainShell(controller: controller),
        );
      },
    );
  }
}
