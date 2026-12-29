import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../data/services/export_service.dart';
import '../../../domain/models/labour.dart';
import '../../../domain/models/wage_part.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_cards.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../app_controller.dart';
import 'labour_dialogs.dart';
import 'labourer_detail_view.dart';
import 'wage_parts_editor.dart';

/// Labour tab: labourers, dues, and the day-by-day wage register.
class LabourView extends StatelessWidget {
  const LabourView({super.key, required this.controller});
  final AppController controller;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  Future<void> _exportRegister(BuildContext context, List<LabourWage> wages) async {
    final rows = [
      for (final w in wages)
        [
          AppFormat.date(w.date),
          controller.labourerName(w.labourerId),
          w.quintals.toStringAsFixed(2),
          w.kgPerQuintal.toString(),
          w.wageKg.toStringAsFixed(2),
          w.paddyRatePerKg.toStringAsFixed(2),
          w.amount.toStringAsFixed(0),
          w.parts.where((p) => p.type != WagePartType.paddy).map(describeWagePart).join(', ').replaceAll('₹', 'Rs ').replaceAll('×', 'x'),
        ],
    ];
    final total = wages.fold<double>(0, (s, w) => s + w.amount);
    try {
      await ExportService.shareTablePdf(
        title: 'Labour Wage Register',
        subtitle: '${wages.length} entries • printed ${AppFormat.date(DateTime.now())}',
        headers: const ['Date', 'Labourer', 'Qtl', 'Kg/qtl', 'Wage kg', 'Rate Rs/kg', 'Wage Rs', 'Loading / other'],
        rows: rows,
        settings: controller.settings,
        filePrefix: 'labour_register',
        footerLines: [
          'Total wages: Rs ${total.toStringAsFixed(0)}',
          'Pending to pay: Rs ${controller.totalLabourDue.toStringAsFixed(0)}',
        ],
        cellAlignments: const {
          2: pw.Alignment.centerRight,
          3: pw.Alignment.centerRight,
          4: pw.Alignment.centerRight,
          5: pw.Alignment.centerRight,
          6: pw.Alignment.centerRight,
        },
      );
    } catch (e) {
      if (context.mounted) showAppSnackBar(context, 'Export failed: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = _day(DateTime.now());
    final todayWeigh = controller.dailyWeighing(today);
    final todayWages = controller.labourWages.where((w) => _day(w.date) == today).toList();
    final todayWageTotal = todayWages.fold<double>(0, (s, w) => s + w.amount);
    final suggested = LabourWage.calculate(
      quintals: todayWeigh.buyingQuintals,
      kgPerQuintal: controller.settings.labourKgPerQuintal,
      paddyRatePerKg: todayWeigh.avgBuyingRatePerKg,
    );

    // Group wages by day for the register.
    final byDay = <DateTime, List<LabourWage>>{};
    for (final w in controller.labourWages) {
      byDay.putIfAbsent(_day(w.date), () => []).add(w);
    }
    final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
    final summaries = List<LabourerSummary>.from(controller.labourerSummaries)
      ..sort((a, b) => b.due.compareTo(a.due));

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            Row(
              children: [
                Expanded(
                  child: MetricCard(
                    title: 'Labour Due',
                    value: AppFormat.currency(controller.totalLabourDue),
                    subtitle: 'Wages not yet paid',
                    icon: Icons.engineering_outlined,
                    accentColor: AppColors.negative,
                    tintColor: AppColors.negativeLight,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: MetricCard(
                    title: "Today's Wage",
                    value: todayWages.isNotEmpty ? AppFormat.currency(todayWageTotal) : AppFormat.currency(suggested),
                    subtitle: todayWages.isNotEmpty
                        ? 'Entered for today'
                        : todayWeigh.buyingKg > 0
                            ? 'Not entered • ${todayWeigh.buyingQuintals.toStringAsFixed(1)} qtl weighed'
                            : 'No paddy weighed today',
                    icon: Icons.today_outlined,
                    accentColor: AppColors.amber,
                    tintColor: AppColors.amberLight,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.amberLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, size: 18, color: AppColors.amber),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Wage = paddy of each variety (quintals × kg × price) + loading (bori × ₹ per bori) + other amounts.',
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: () => controller.labourers.isEmpty
                      ? showLabourerFormSheet(context, controller)
                      : showDailyWageSheet(context, controller),
                  icon: const Icon(Icons.add_task_outlined, size: 18),
                  label: Text(todayWages.isEmpty ? "Add Today's Wage" : 'Add Daily Wage'),
                ),
                OutlinedButton.icon(
                  onPressed: controller.labourers.isEmpty ? null : () => showLabourPaymentSheet(context, controller),
                  icon: const Icon(Icons.currency_rupee, size: 18),
                  label: const Text('Pay Labour'),
                ),
                OutlinedButton.icon(
                  onPressed: () => showLabourerFormSheet(context, controller),
                  icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                  label: const Text('Add Labourer'),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const SectionHeader(title: 'Labourers'),
            const SizedBox(height: 10),
            if (summaries.isEmpty)
              EmptyStateCard(
                icon: Icons.engineering_outlined,
                title: 'No labourers yet',
                message: 'Add each labourer, or a labour gang under one name, with mobile and village.',
                actionLabel: 'Add Labourer',
                onAction: () => showLabourerFormSheet(context, controller),
              )
            else
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (final s in summaries)
                      ListTile(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => LabourerDetailView(controller: controller, labourerId: s.labourer.id),
                          ),
                        ),
                        leading: CircleAvatar(
                          backgroundColor: AppColors.amberLight,
                          foregroundColor: AppColors.amber,
                          child: Text(
                            s.labourer.name.isNotEmpty ? s.labourer.name[0].toUpperCase() : '?',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        title: Text(s.labourer.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(
                          [
                            if (s.labourer.village.isNotEmpty) s.labourer.village,
                            if (s.labourer.phone.isNotEmpty) s.labourer.phone,
                            '${s.workDays} day${s.workDays == 1 ? '' : 's'} • ${s.totalQuintals.toStringAsFixed(1)} qtl',
                          ].join(' • '),
                          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              s.due.abs() < 0.5 ? 'Settled' : AppFormat.currency(s.due.abs()),
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: s.due > 0.5
                                    ? AppColors.negative
                                    : s.due < -0.5
                                        ? AppColors.loading
                                        : AppColors.textMuted,
                                fontFeatures: tabularNums,
                              ),
                            ),
                            if (s.due.abs() >= 0.5)
                              Text(
                                s.due > 0 ? 'To Pay' : 'Advance',
                                style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 18),
            SectionHeader(
              title: 'Daily Wage Register',
              actionLabel: controller.labourWages.isEmpty ? null : 'Print PDF',
              onAction: controller.labourWages.isEmpty
                  ? null
                  : () => _exportRegister(context, controller.labourWages),
            ),
            const SizedBox(height: 10),
            if (days.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'No wages entered yet. Use "Add Today\'s Wage" after the day\'s weighing.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ),
              )
            else
              for (final d in days.take(30)) _DayCard(controller: controller, day: d, wages: byDay[d]!),
          ],
        ),
      ),
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({required this.controller, required this.day, required this.wages});
  final AppController controller;
  final DateTime day;
  final List<LabourWage> wages;

  @override
  Widget build(BuildContext context) {
    final qtl = wages.fold<double>(0, (s, w) => s + w.quintals);
    final kg = wages.fold<double>(0, (s, w) => s + w.wageKg);
    final total = wages.fold<double>(0, (s, w) => s + w.amount);
    final people = wages.map((w) => w.labourerId).toSet().length;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        shape: const Border(),
        title: Row(
          children: [
            Expanded(
              child: Text(
                AppFormat.relativeDay(day) == AppFormat.date(day)
                    ? AppFormat.date(day)
                    : '${AppFormat.relativeDay(day)} • ${AppFormat.date(day)}',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
            ),
            Text(
              AppFormat.currency(total),
              style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: tabularNums),
            ),
          ],
        ),
        subtitle: Text(
          [
            if (qtl > 0) '${qtl.toStringAsFixed(2)} qtl weighed • ${kg.toStringAsFixed(2)} kg paddy wage',
            '$people labourer${people == 1 ? '' : 's'}',
          ].join(' • '),
          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
        ),
        children: [
          for (final w in wages)
            ListTile(
              dense: true,
              title: Text(controller.labourerName(w.labourerId), style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                describeWage(w),
                style: const TextStyle(fontSize: 12),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(AppFormat.currency(w.amount, decimals: true),
                      style: const TextStyle(fontWeight: FontWeight.w700, fontFeatures: tabularNums)),
                  IconButton(
                    tooltip: 'Delete wage entry',
                    icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.textMuted),
                    onPressed: () async {
                      final ok = await showConfirmDialog(
                        context,
                        title: 'Delete wage entry?',
                        message:
                            '${controller.labourerName(w.labourerId)} • ${AppFormat.date(w.date)} • ${AppFormat.currency(w.amount)}. '
                            'Any payment made for it stays in the labourer\'s khata.',
                        confirmLabel: 'Delete',
                        destructive: true,
                      );
                      if (ok) await controller.deleteLabourWage(w.id);
                    },
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
