import 'dart:ui';

import 'package:flutter/material.dart';

import 'app.dart';
import 'data/repositories/repo_factory.dart';
import 'ui/features/app_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  PlatformDispatcher.instance.onError = (error, stack) {
    showAppError(error);
    return true;
  };
  final repository = createDefaultRepository();
  final controller = AppController(repository: repository);
  await controller.initialize();
  runApp(DhanManagerApp(controller: controller));
}
