import 'package:flutter/material.dart';

import '../../../domain/models/labour_earning.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../app_controller.dart';

/// Shows how much labour earns on each variety and how it is worked out.
class EarningBreakdown extends StatelessWidget {
  const EarningBreakdown({super.key, required this.controller, required this.earning});
  final AppController controller;
  final LabourEarning earning;

  @override
  Widget build(BuildContext context) {
    final pct = AppFormat.percent(earning.percent);
    Widget row(String title, String detail, double amount, {bool total = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontWeight: total ? FontWeight.w800 : FontWeight.w700)),
                Text(detail, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            AppFormat.currency(amount, decimals: true),
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: total ? 17 : 14.5,
              color: total ? AppColors.amber : null,
              fontFeatures: tabularNums,
            ),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final v in earning.varieties)
          row(
            controller.varietyName(v.varietyId),
            '${v.quintals.toStringAsFixed(2)} qtl × ${AppFormat.rateQtl(v.avgRatePerKg)} avg'
            ' = ${AppFormat.currency(v.purchaseAmount)}\n'
            '$pct of ${AppFormat.currency(v.purchaseAmount)}',
            v.earned,
          ),
        const Divider(height: 12),
        row('Total labour', '$pct of ${AppFormat.currency(earning.purchaseAmount)} purchase', earning.earned, total: true),
      ],
    );
  }
}
