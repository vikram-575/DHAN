import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'config/cloud_config.dart';
import 'data/repositories/repo_factory.dart';
import 'ui/features/app_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  PlatformDispatcher.instance.onError = (error, stack) {
    showAppError(error);
    return true;
  };
  if (CloudConfig.enabled) {
    await Supabase.initialize(url: CloudConfig.supabaseUrl, publishableKey: CloudConfig.supabaseAnonKey);
  }
  final repository = createDefaultRepository();
  final controller = AppController(repository: repository);
  // In cloud mode the data loads after sign-in (see AuthGate).
  if (!CloudConfig.enabled) await controller.initialize();
  runApp(DhanManagerApp(controller: controller));
}
