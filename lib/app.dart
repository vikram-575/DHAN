import 'package:flutter/material.dart';

import 'ui/core/theme/app_theme.dart';
import 'ui/features/app_controller.dart';
import 'ui/features/shell/app_shell.dart';

class DhanManagerApp extends StatelessWidget {
  const DhanManagerApp({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Dhan Manager',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: AppShell(controller: controller),
    );
  }
}
