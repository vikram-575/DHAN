import 'package:flutter/material.dart';

import 'ui/core/theme/app_theme.dart';
import 'ui/features/app_controller.dart';
import 'ui/features/shell/app_shell.dart';

/// Shows save/load problems (e.g. "another device saved first") as a red
/// message instead of failing silently.
final GlobalKey<ScaffoldMessengerState> appMessengerKey = GlobalKey<ScaffoldMessengerState>();

void showAppError(Object error) {
  final text = error is StateError ? error.message : error.toString();
  appMessengerKey.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: AppColors.negative,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 8),
        margin: const EdgeInsets.all(14),
      ),
    );
}

class DhanManagerApp extends StatelessWidget {
  const DhanManagerApp({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Dhan Manager',
      scaffoldMessengerKey: appMessengerKey,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: AppShell(controller: controller),
    );
  }
}
