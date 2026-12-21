import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../data/services/export_service.dart';
import '../../../domain/models/analytics.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_cards.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../app_controller.dart';
import '../records/transaction_detail_sheet.dart';
import 'stock_dialogs.dart';

/// Stock register of one paddy variety: day by day opening, in, out and closing
/// stock, with every slip and adjustment under its day.
class VarietyStockRegisterView extends StatelessWidget {
  const VarietyStockRegisterView({super.key, required this.controller, required this.varietyId});
  final AppController controller;
  final int varietyId;

  static String _q(double kg) => (kg / 100).toStringAsFixed(2);

  Future<void> _pdf(BuildContext context, VarietyStockSummary s, List<VarietyStockDay> days) async {
    try {
      await ExportService.shareTablePdf(
        title: 'Stock Register • ${s.variety.name}',
        subtitle: 'As on ${AppFormat.date(DateTime.now())}',
        headers: const [
          'Date',
          'Opening Qtl',
          'In Qtl',
          'In Bags',
          'Out Qtl',
          'Out Bags',
          'Adjust Qtl',
          'Closing Qtl',
          'Closing Bags',
          'Avg Buy Rs/qtl',
        ],
        rows: [
          for (final d in days.reversed)
            [
              AppFormat.date(d.day),
              _q(d.openingKg),
              _q(d.inKg),
              '${d.inBags}',
              _q(d.outKg),
              '${d.outBags}',
              d.adjustKg == 0 ? '' : _q(d.adjustKg),
              _q(d.closingKg),
              '${d.closingBags}',
              d.avgPurchasePerQuintal > 0 ? d.avgPurchasePerQuintal.toStringAsFixed(0) : '',
            ],
        ],
        settings: controller.settings,
        filePrefix: 'stock_register',
        footerLines: [
          'Stock in hand: ${s.availableQuintals.toStringAsFixed(2)} qtl (${s.availableBags} bags)',
          'Bought ${s.purchaseQuintals.toStringAsFixed(2)} qtl for Rs ${s.purchaseAmount.toStringAsFixed(0)}'
              ' = average Rs ${s.avgPurchaseRatePerQuintal.toStringAsFixed(0)}/qtl',
          'Loaded ${s.loadedQuintals.toStringAsFixed(2)} qtl. Stock value at cost: Rs ${s.estimatedStockValue.toStringAsFixed(0)}',
        ],
        cellAlignments: {for (var i = 1; i < 10; i++) i: pw.Alignment.centerRight},
      );
    } catch (e) {
      if (context.mounted) showAppSnackBar(context, 'PDF export failed: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final matches = controller.varietyStocks.where((v) => v.variety.id == varietyId);
        if (matches.isEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
          });
          return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
        }
        final s = matches.first;
        final days = controller.stockRegisterForVariety(varietyId);

        return Scaffold(
          appBar: AppBar(
            title: Text('${s.variety.name} Stock'),
            actions: [
              IconButton(
                tooltip: 'Stock register PDF',
                onPressed: days.isEmpty ? null : () => _pdf(context, s, days),
                icon: const Icon(Icons.picture_as_pdf_outlined),
              ),
              IconButton(
                tooltip: 'Opening / adjust stock',
                onPressed: () => showStockAdjustmentDialog(context, controller, initialVarietyId: varietyId),
                icon: const Icon(Icons.tune_rounded),
              ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                children: [
                  _SummaryCard(s: s),
                  const SizedBox(height: 16),
                  const SectionHeader(title: 'Day-wise Stock Register'),
                  const SizedBox(height: 4),
                  const Text(
                    'Opening + In − Out ± Adjust = Closing. Stock weight = kanta weight − bori.',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 10),
                  if (days.isEmpty)
                    const EmptyStateCard(
                      icon: Icons.inventory_2_outlined,
                      title: 'No stock movement yet',
                      message: 'Buying, loading and stock adjustments of this variety will show here.',
                    )
                  else
                    for (final d in days) _DayCard(day: d, controller: controller),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.s});
  final VarietyStockSummary s;

  @override
  Widget build(BuildContext context) {
    Widget kv(String k, String v, {Color? color}) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(k, style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
          const SizedBox(height: 2),
          Text(
            v,
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: color, fontFeatures: tabularNums),
          ),
        ],
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Stock in Godown', style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
            const SizedBox(height: 2),
            Text(
              '${s.availableQuintals.toStringAsFixed(2)} qtl',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: s.availableKg < 0 ? AppColors.negative : AppColors.primary,
                fontFeatures: tabularNums,
              ),
            ),
            Text(
              '${AppFormat.bags(s.availableBags)} • ${AppFormat.kg(s.availableKg)} • value ${AppFormat.currency(s.estimatedStockValue)}',
              style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, fontFeatures: tabularNums),
            ),
            const Divider(height: 22),
            Row(
              children: [
                kv('Bought', '${s.purchaseQuintals.toStringAsFixed(2)} qtl'),
                kv('Loaded', '${s.loadedQuintals.toStringAsFixed(2)} qtl'),
                kv(
                  'Avg Buy',
                  s.avgPurchaseRatePerQuintal > 0 ? '₹${s.avgPurchaseRatePerQuintal.toStringAsFixed(0)}/qtl' : '—',
                  color: AppColors.amber,
                ),
              ],
            ),
            if (s.purchaseQuintals > 0) ...[
              const SizedBox(height: 8),
              Text(
                '${AppFormat.currency(s.purchaseAmount)} ÷ ${s.purchaseQuintals.toStringAsFixed(2)} qtl',
                style: const TextStyle(fontSize: 12, color: AppColors.textMuted, fontFeatures: tabularNums),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({required this.day, required this.controller});
  final VarietyStockDay day;
  final AppController controller;

  static String _q(double kg) => (kg / 100).toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    final d = day;
    Widget cell(String k, String v, {Color? color}) => Expanded(
      child: Column(
        children: [
          Text(k, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
          Text(
            v,
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: color, fontFeatures: tabularNums),
          ),
        ],
      ),
    );
    final rel = AppFormat.relativeDay(d.day);
    final dateText = rel == AppFormat.date(d.day) ? rel : '$rel • ${AppFormat.date(d.day)}';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: AppColors.surfaceMuted,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(dateText, style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                if (d.avgPurchasePerQuintal > 0)
                  Text(
                    'Avg buy ₹${d.avgPurchasePerQuintal.toStringAsFixed(0)}/qtl',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.amber,
                      fontWeight: FontWeight.w700,
                      fontFeatures: tabularNums,
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 6),
            child: Row(
              children: [
                cell('Opening', _q(d.openingKg)),
                cell('In', '+${_q(d.inKg)}', color: AppColors.primary),
                cell('Out', '−${_q(d.outKg)}', color: AppColors.loading),
                if (d.adjustKg != 0)
                  cell('Adjust', '${d.adjustKg > 0 ? '+' : '−'}${_q(d.adjustKg.abs())}', color: AppColors.amber),
                cell('Closing', _q(d.closingKg)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              'qtl • closing ${AppFormat.bags(d.closingBags)}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
          ),
          const Divider(height: 1),
          for (final e in d.entries) _EntryRow(e: e, controller: controller),
        ],
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({required this.e, required this.controller});
  final VarietyStockEntry e;
  final AppController controller;

  /// Open the slip (to view / edit / delete) or the adjustment form.
  void _open(BuildContext context) {
    if (e.transactionId != null) {
      final tx = controller.transactions.where((t) => t.id == e.transactionId);
      if (tx.isNotEmpty) showTransactionDetailSheet(context, controller, tx.first);
    } else if (e.adjustmentId != null) {
      final adj = controller.adjustments.where((a) => a.id == e.adjustmentId);
      if (adj.isNotEmpty) showStockAdjustmentDialog(context, controller, existing: adj.first);
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = e.isBuying
        ? AppColors.primary
        : e.isLoading
        ? AppColors.loading
        : (e.signedKg >= 0 ? AppColors.amber : AppColors.negative);
    final kind = e.isBuying ? 'Bought' : (e.isLoading ? 'Loaded' : 'Adjust');
    final sub = [
      kind,
      if (e.detail.trim().isNotEmpty) e.detail,
      if (e.ratePerKg > 0) AppFormat.rateQtl(e.ratePerKg),
    ].join(' • ');
    return InkWell(
      onTap: () => _open(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        child: Row(
          children: [
            Icon(
              e.isBuying
                  ? Icons.south_west_rounded
                  : e.isLoading
                  ? Icons.north_east_rounded
                  : Icons.tune_rounded,
              size: 16,
              color: color,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                  Text(sub, style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${e.signedKg >= 0 ? '+' : '−'}${(e.signedKg.abs() / 100).toStringAsFixed(2)} qtl',
                  style: TextStyle(fontWeight: FontWeight.w700, color: color, fontFeatures: tabularNums),
                ),
                Text(
                  '${e.signedBags >= 0 ? '+' : '−'}${e.signedBags.abs()} bags',
                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
              ],
            ),
            const SizedBox(width: 4),
            const Icon(Icons.edit_outlined, size: 16, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}
