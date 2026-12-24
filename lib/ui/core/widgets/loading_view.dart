import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Full-page loading screen. Looks the same as the one in web/index.html, so
/// opening the app shows one steady screen until the data is there.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.message = 'Loading your data…'});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(24)),
              child: const Icon(Icons.grass_rounded, size: 50, color: Colors.white),
            ),
            const SizedBox(height: 18),
            const Text(
              'Dhan Manager',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.primaryDark),
            ),
            const SizedBox(height: 6),
            Text(message, style: const TextStyle(fontSize: 14, color: AppColors.textSecondary)),
            const SizedBox(height: 22),
            SizedBox(
              width: 180,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: const LinearProgressIndicator(minHeight: 5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
