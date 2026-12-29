import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../data/services/export_service.dart';
import '../../../domain/models/labour.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../app_controller.dart';
import 'labour_dialogs.dart';
import 'wage_parts_editor.dart';

/// One line in a labourer's khata.
class LabourLedgerLine {
  const LabourLedgerLine({
    required this.date,
    required this.title,
    required this.subtitle,
    required this.wage,
    required this.paid,
    required this.runningDue,
    this.wageEntry,
    this.payment,
  });

  final DateTime date;
  final String title;
  final String subtitle;
  final double wage;
  final double paid;
  final double runningDue;
  final LabourWage? wageEntry;
  final LabourPayment? payment;
}

/// Wages and payments in date order with the running amount still owed.
List<LabourLedgerLine> buildLabourLedger(
  Labourer labourer,
  List<LabourWage> wages,
  List<LabourPayment> payments,
) {
  final items = <(DateTime, int, LabourWage?, LabourPayment?)>[
    for (final w in wages.where((w) => w.labourerId == labourer.id)) (w.date, 0, w, null),
    for (final p in payments.where((p) => p.labourerId == labourer.id)) (p.date, 1, null, p),
  ]..sort((a, b) {
      final c = a.$1.compareTo(b.$1);
      return c != 0 ? c : a.$2.compareTo(b.$2);
    });

  var due = labourer.openingDue;
  final lines = <LabourLedgerLine>[];
  if (labourer.openingDue != 0) {
    lines.add(LabourLedgerLine(
      date: labourer.createdAt,
      title: 'Opening balance',
      subtitle: 'Old wages pending',
      wage: labourer.openingDue,
      paid: 0,
      runningDue: due,
    ));
  }
  for (final (date, _, w, p) in items) {
    if (w != null) {
      due += w.amount;
      lines.add(LabourLedgerLine(
        date: date,
        title: w.quintals > 0 ? 'Wage • ${w.quintals.toStringAsFixed(2)} qtl' : 'Wage',
        subtitle: describeWage(w),
        wage: w.amount,
        paid: 0,
        runningDue: due,
        wageEntry: w,
      ));
    } else if (p != null) {
      due -= p.amount;
      lines.add(LabourLedgerLine(
        date: date,
        title: 'Paid',
        subtitle: [p.mode, p.notes].where((s) => s.trim().isNotEmpty).join(' • '),
        wage: 0,
        paid: p.amount,
        runningDue: due,
        payment: p,
      ));
    }
  }
  return lines;
}

class LabourerDetailView extends StatelessWidget {
  const LabourerDetailView({super.key, required this.controller, required this.labourerId});
  final AppController controller;
  final int labourerId;

  Future<void> _exportStatement(BuildContext context, LabourerSummary s, List<LabourLedgerLine> lines) async {
    try {
      await ExportService.shareTablePdf(
        title: 'Labour Khata • ${s.labourer.name}',
        subtitle: [
          if (s.labourer.village.isNotEmpty) s.labourer.village,
          if (s.labourer.phone.isNotEmpty) 'Mob: ${s.labourer.phone}',
          AppFormat.date(DateTime.now()),
        ].join(' • '),
        headers: const ['Date', 'Particulars', 'Wage (Rs)', 'Paid (Rs)', 'Due (Rs)'],
        rows: [
          for (final l in lines)
            [
              AppFormat.date(l.date),
              '${l.title}${l.subtitle.isNotEmpty ? ' - ${l.subtitle}' : ''}'
                  .replaceAll('₹', 'Rs ')
                  .replaceAll('×', 'x')
                  .replaceAll('•', '-'),
              l.wage > 0 ? l.wage.toStringAsFixed(0) : '',
              l.paid > 0 ? l.paid.toStringAsFixed(0) : '',
              l.runningDue.toStringAsFixed(0),
            ],
        ],
        settings: controller.settings,
        filePrefix: 'labour_khata',
        footerLines: [
          'Total wages: Rs ${s.totalWages.toStringAsFixed(0)}   Total paid: Rs ${s.totalPaid.toStringAsFixed(0)}',
          s.due >= 0 ? 'Balance to pay: Rs ${s.due.toStringAsFixed(0)}' : 'Advance given: Rs ${(-s.due).toStringAsFixed(0)}',
        ],
        cellAlignments: const {
          2: pw.Alignment.centerRight,
          3: pw.Alignment.centerRight,
          4: pw.Alignment.centerRight,
        },
      );
    } catch (e) {
      if (context.mounted) showAppSnackBar(context, 'Export failed: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final s = controller.summaryForLabourer(labourerId);
        if (s == null) {
          // Deleted while open: go back to the labour list.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
          });
          return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
        }
        final l = s.labourer;
        final lines = buildLabourLedger(l, controller.labourWages, controller.labourPayments);
        final due = s.due;

        return Scaffold(
          appBar: AppBar(
            title: Text(l.name),
            actions: [
              IconButton(
                tooltip: 'Share khata PDF',
                onPressed: () => _exportStatement(context, s, lines),
                icon: const Icon(Icons.picture_as_pdf_outlined),
              ),
              IconButton(
                tooltip: 'Edit labourer',
                onPressed: () => showLabourerFormSheet(context, controller, existing: l),
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            [
                              if (l.village.isNotEmpty) l.village,
                              if (l.phone.isNotEmpty) 'Mob: ${l.phone}',
                            ].join(' • ').ifEmpty('No village / mobile saved'),
                            style: const TextStyle(color: AppColors.textSecondary),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              _stat('Work days', '${s.workDays}'),
                              _stat('Weighed', '${s.totalQuintals.toStringAsFixed(1)} qtl'),
                              _stat('Total wages', AppFormat.currency(s.totalWages)),
                            ],
                          ),
                          const Divider(height: 20),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  due > 0.5 ? 'To Pay' : (due < -0.5 ? 'Advance Given' : 'Settled'),
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                                ),
                              ),
                              Text(
                                AppFormat.currency(due.abs()),
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 20,
                                  color: due > 0.5 ? AppColors.negative : AppColors.textPrimary,
                                  fontFeatures: tabularNums,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => showDailyWageSheet(context, controller, preselectedLabourerId: l.id),
                                  icon: const Icon(Icons.add_task_outlined, size: 18),
                                  label: const Text('Add Wage'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: FilledButton.icon(
                                  onPressed: () => showLabourPaymentSheet(context, controller, labourerId: l.id),
                                  icon: const Icon(Icons.currency_rupee, size: 18),
                                  label: const Text('Pay'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text('Khata', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 8),
                  if (lines.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No wages or payments yet.', style: TextStyle(color: AppColors.textSecondary)),
                      ),
                    )
                  else
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          for (final line in lines.reversed)
                            ListTile(
                              dense: true,
                              title: Text(
                                '${AppFormat.date(line.date)} • ${line.title}',
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text(line.subtitle, style: const TextStyle(fontSize: 12)),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        line.wage > 0
                                            ? '+ ${AppFormat.currency(line.wage)}'
                                            : '− ${AppFormat.currency(line.paid)}',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: line.wage > 0 ? AppColors.negative : AppColors.positive,
                                          fontFeatures: tabularNums,
                                        ),
                                      ),
                                      Text(
                                        'Due ${AppFormat.currency(line.runningDue)}',
                                        style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                      ),
                                    ],
                                  ),
                                  if (line.wageEntry != null || line.payment != null)
                                    IconButton(
                                      tooltip: 'Delete',
                                      icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.textMuted),
                                      onPressed: () async {
                                        final ok = await showConfirmDialog(
                                          context,
                                          title: 'Delete this entry?',
                                          message: '${AppFormat.date(line.date)} • ${line.title} • '
                                              '${AppFormat.currency(line.wage > 0 ? line.wage : line.paid)}',
                                          confirmLabel: 'Delete',
                                          destructive: true,
                                        );
                                        if (!ok) return;
                                        if (line.wageEntry != null) {
                                          await controller.deleteLabourWage(line.wageEntry!.id);
                                        } else {
                                          await controller.deleteLabourPayment(line.payment!.id);
                                        }
                                      },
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
          ),
        );
      },
    );
  }

  Widget _stat(String label, String value) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
            const SizedBox(height: 2),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: tabularNums)),
          ],
        ),
      );
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
