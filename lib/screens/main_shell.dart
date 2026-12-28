import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../controllers/app_controller.dart';
import '../theme/material3_theme.dart';
import '../widgets/m3_components.dart';
import 'home_screen.dart';
import 'printer_screen.dart';
import 'products_screen.dart';
import 'settings_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.controller});

  final AppController controller;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int _tabIndex = 0;
  int _prevIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.controller.onAppResumed();
    }
  }

  void _selectTab(int next) {
    if (next == _tabIndex) return;
    setState(() {
      _prevIndex = _tabIndex;
      _tabIndex = next;
    });
  }

  Future<void> _confirmExit() async {
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: AppColors.outlineVariant),
        ),
        icon: Icon(
          Icons.exit_to_app_rounded,
          color: AppColors.ink,
          size: 30,
        ),
        title: Text(
          'Keluar dari Aplikasi?',
          style: TextStyle(color: AppColors.ink),
        ),
        content: Text(
          'Apakah Anda yakin ingin menutup PrintReceipt?',
          textAlign: TextAlign.center,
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
                  child: const Text('Tidak'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.darkCard,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('Ya'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    if (shouldExit == true) {
      SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final movingForward = _tabIndex >= _prevIndex;
    final pages = [
      HomeScreen(key: const ValueKey(0), controller: widget.controller),
      ProductsScreen(key: const ValueKey(1), controller: widget.controller),
      PrinterScreen(key: const ValueKey(2), controller: widget.controller),
      SettingsScreen(key: const ValueKey(3), controller: widget.controller),
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final focus = FocusManager.instance.primaryFocus;
        final isEditingText = focus != null &&
            focus != FocusManager.instance.rootScope &&
            (focus.context?.widget is EditableText ||
                focus.context?.findAncestorWidgetOfExactType<EditableText>() !=
                    null);
        if (isEditingText) {
          focus.unfocus();
          return;
        }
        if (_tabIndex != 0) {
          _selectTab(0);
          return;
        }
        _confirmExit();
      },
      child: Material3Background(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          extendBody: true,
          body: SafeArea(
            bottom: false,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) {
                final isIncoming = child.key == ValueKey(_tabIndex);
                final dir = movingForward ? 1.0 : -1.0;
                final beginOffset = isIncoming
                    ? Offset(0.10 * dir, 0)
                    : Offset(-0.10 * dir, 0);

                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: beginOffset,
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                );
              },
              child: pages[_tabIndex],
            ),
          ),
          bottomNavigationBar: M3FloatingNavBar(
            currentIndex: _tabIndex,
            onTap: _selectTab,
          ),
        ),
      ),
    );
  }
}
