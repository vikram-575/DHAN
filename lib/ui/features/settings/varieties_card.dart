import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../app_controller.dart';
import '../stock/stock_dialogs.dart';

/// Settings: every paddy variety with its weight per bag. Tap one to change it.
class VarietiesCard extends StatelessWidget {
  const VarietiesCard({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(
                'Paddy Varieties & Weight per Bag',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Text(
                'New slips fill in this weight by themselves. Old slips do not change.',
                style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
              ),
            ),
            for (final v in controller.varieties)
              ListTile(
                leading: const Icon(Icons.grass_outlined, color: AppColors.primary),
                title: Text(v.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${AppFormat.bagWeight(v.defaultBagWeightKg)} kg per bag'),
                trailing: const Icon(Icons.edit_outlined, size: 20),
                onTap: () => showVarietyFormDialog(context, controller, existing: v),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: OutlinedButton.icon(
                onPressed: () => showVarietyFormDialog(context, controller),
                icon: const Icon(Icons.add),
                label: const Text('Add Variety'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
