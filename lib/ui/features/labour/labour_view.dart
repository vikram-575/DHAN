import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../data/services/export_service.dart';
import '../../../domain/models/labour.dart';
import '../../../domain/models/labour_earning.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_cards.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../app_controller.dart';
import 'earning_breakdown.dart';
import 'labour_dialogs.dart';
import 'labourer_detail_view.dart';

/// Labour tab: labourers, dues, and the day-by-day wage register.
class LabourView extends StatelessWidget {
  const LabourView({super.key, required this.controller});
  final AppController controller;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  Future<void> _exportRegister(BuildContext context, List<DateTime> days, Map<DateTime, LabourEarning> earnings) async {
    final rows = [
      for (final d in days)
        for (final v in earnings[d]?.varieties ?? const <VarietyEarning>[])
          [
            AppFormat.date(d),
            controller.varietyName(v.varietyId),
            v.quintals.toStringAsFixed(2),
            (v.avgRatePerKg * 100).toStringAsFixed(0),
            v.purchaseAmount.toStringAsFixed(0),
            AppFormat.percent(v.percent),
            v.earned.toStringAsFixed(2),
          ],
    ];
    final total = earnings.values.fold<double>(0, (s, e) => s + e.earned);
    try {
      await ExportService.shareTablePdf(
        title: 'Labour Earning Register',
        subtitle: '${days.length} days • printed ${AppFormat.date(DateTime.now())}',
        headers: const ['Date', 'Variety', 'Qtl', 'Avg Rs/qtl', 'Purchase Rs', 'Labour %', 'Labour Rs'],
        rows: rows,
        settings: controller.settings,
        filePrefix: 'labour_register',
        footerLines: [
          'Total labour earned: Rs ${total.toStringAsFixed(2)}',
          'Saved wages still to pay: Rs ${controller.totalLabourDue.toStringAsFixed(0)}',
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
    final percent = AppFormat.percent(controller.settings.labourEarningPercent);
    final earnings = controller.labourEarningsByDay;
    final todayEarning = controller.labourEarningOn(today);
    final month = LabourEarning.fromSlips(
      controller.transactions.where((t) => t.date.year == today.year && t.date.month == today.month),
      controller.settings.labourEarningPercent,
    );
    final todayWages = controller.labourWages.where((w) => _day(w.date) == today).toList();
    // Group wages by day for the register.
    final byDay = <DateTime, List<LabourWage>>{};
    for (final w in controller.labourWages) {
      byDay.putIfAbsent(_day(w.date), () => []).add(w);
    }
    final days = {...earnings.keys, ...byDay.keys}.toList()..sort((a, b) => b.compareTo(a));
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
                    subtitle: 'Saved wages not yet paid',
                    icon: Icons.engineering_outlined,
                    accentColor: AppColors.negative,
                    tintColor: AppColors.negativeLight,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: MetricCard(
                    title: "Today's Labour",
                    value: AppFormat.currency(todayEarning.earned),
                    subtitle: todayEarning.isEmpty
                        ? 'No paddy bought today'
                        : '$percent of ${AppFormat.currency(todayEarning.purchaseAmount)}',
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
                      'Labour earns $percent of each day\'s purchase amount (payable weight × rate). '
                      'It is added by itself from the buying slips. Change the % in Settings.',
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
            SectionHeader(
              title: 'Labour by Day & Variety',
              actionLabel: earnings.isEmpty ? null : 'Print PDF',
              onAction: earnings.isEmpty ? null : () => _exportRegister(context, days, earnings),
            ),
            const SizedBox(height: 10),
            if (days.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Labour appears here by itself when you save a buying slip.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ),
              )
            else
              for (final (i, d) in days.take(30).indexed)
                _DayCard(
                  key: ValueKey(d),
                  controller: controller,
                  day: d,
                  earning: controller.labourEarningOn(d),
                  wages: byDay[d] ?? const [],
                  open: i == 0,
                ),
            if (!month.isEmpty) ...[
              const SizedBox(height: 18),
              const SectionHeader(title: 'This Month by Variety'),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: EarningBreakdown(controller: controller, earning: month),
                ),
              ),
            ],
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
          ],
        ),
      ),
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({
    super.key,
    required this.controller,
    required this.day,
    required this.earning,
    required this.wages,
    required this.open,
  });
  final AppController controller;
  final DateTime day;
  final LabourEarning earning;
  final List<LabourWage> wages;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final saved = wages.fold<double>(0, (s, w) => s + w.amount);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        shape: const Border(),
        initiallyExpanded: open,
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
              AppFormat.currency(earning.isEmpty ? saved : earning.earned),
              style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: tabularNums),
            ),
          ],
        ),
        subtitle: Text(
          [
            if (!earning.isEmpty) '${AppFormat.percent(earning.percent)} of ${AppFormat.currency(earning.purchaseAmount)}',
            wages.isEmpty ? 'Wage not saved yet' : 'Wage saved ${AppFormat.currency(saved)}',
          ].join(' • '),
          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
        ),
        children: [
          if (!earning.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: EarningBreakdown(controller: controller, earning: earning),
            ),
          if (wages.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: OutlinedButton.icon(
                onPressed: () => controller.labourers.isEmpty
                    ? showLabourerFormSheet(context, controller)
                    : showDailyWageSheet(context, controller, date: day),
                icon: const Icon(Icons.add_task_outlined, size: 18),
                label: Text(controller.labourers.isEmpty ? 'Add a labourer to save this wage' : 'Save wage for this day'),
              ),
            ),
          for (final w in wages)
            ListTile(
              dense: true,
              title: Text(controller.labourerName(w.labourerId), style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                '${AppFormat.percent(w.percent)} of ${AppFormat.currency(w.purchaseAmount)}'
                '${w.notes.isNotEmpty ? ' • ${w.notes}' : ''}',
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
