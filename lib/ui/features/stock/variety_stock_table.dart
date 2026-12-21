import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../data/services/export_service.dart';
import '../../../domain/models/analytics.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_cards.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../app_controller.dart';
import 'stock_view.dart' show openVarietyStockRegister;

/// One table: stock in hand and average purchase rate for every paddy variety.
/// Average = total purchase amount ÷ total purchase quintals.
class VarietyStockTable extends StatelessWidget {
  const VarietyStockTable({super.key, required this.controller});
  final AppController controller;

  static const _headers = [
    'Variety',
    'Stock Qtl',
    'Stock Bags',
    'Bought Qtl',
    'Purchase Amt Rs',
    'Avg Rs/qtl',
    'Loaded Qtl',
    'Stock Value Rs',
  ];

  static String _q(double kg) => (kg / 100).toStringAsFixed(2);

  List<VarietyStockSummary> get _rows =>
      controller.varietyStocks.where((s) => s.boughtKg > 0 || s.loadedKg > 0 || s.adjustedKg != 0).toList()
        ..sort((a, b) => b.availableKg.compareTo(a.availableKg));

  List<List<String>> _table(List<VarietyStockSummary> rows) {
    final t = _Totals(rows);
    return [
      for (final s in rows)
        [
          s.variety.name,
          _q(s.availableKg),
          '${s.availableBags}',
          s.purchaseQuintals.toStringAsFixed(2),
          s.purchaseAmount.toStringAsFixed(0),
          s.avgPurchaseRatePerQuintal > 0 ? s.avgPurchaseRatePerQuintal.toStringAsFixed(0) : '-',
          _q(s.loadedKg),
          s.estimatedStockValue.toStringAsFixed(0),
        ],
      [
        'TOTAL',
        _q(t.stockKg),
        '${t.stockBags}',
        t.purchaseQtl.toStringAsFixed(2),
        t.purchaseAmount.toStringAsFixed(0),
        t.avgPerQtl > 0 ? t.avgPerQtl.toStringAsFixed(0) : '-',
        _q(t.loadedKg),
        t.stockValue.toStringAsFixed(0),
      ],
    ];
  }

  Future<void> _pdf(BuildContext context, List<VarietyStockSummary> rows) async {
    try {
      await ExportService.shareTablePdf(
        title: 'Variety-wise Stock & Average Purchase Rate',
        subtitle: 'As on ${AppFormat.date(DateTime.now())}',
        headers: _headers,
        rows: _table(rows),
        settings: controller.settings,
        filePrefix: 'variety_stock_average',
        footerLines: const [
          'Avg Rs/qtl = total purchase amount / total purchase quintals (payable weight after cuts).',
          'Stock = bought (gross minus bori) + adjustments - loaded. Stock value at purchase cost.',
        ],
        cellAlignments: {for (var i = 1; i < _headers.length; i++) i: pw.Alignment.centerRight},
      );
    } catch (e) {
      if (context.mounted) showAppSnackBar(context, 'PDF export failed: $e', isError: true);
    }
  }

  Future<void> _csv(BuildContext context, List<VarietyStockSummary> rows) async {
    try {
      await ExportService.shareTableCsv(
        headers: _headers,
        rows: _table(rows),
        filePrefix: 'variety_stock_average',
        subject: 'Variety-wise Stock & Average Purchase Rate',
      );
    } catch (e) {
      if (context.mounted) showAppSnackBar(context, 'CSV export failed: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    if (rows.isEmpty) return const SizedBox.shrink();
    final t = _Totals(rows);
    const head = TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5);
    const num = TextStyle(fontFeatures: tabularNums, fontSize: 13);
    const bold = TextStyle(fontFeatures: tabularNums, fontSize: 13, fontWeight: FontWeight.w800);

    DataRow row(
      String name,
      int? varietyId,
      double stockKg,
      int bags,
      double qtl,
      double amt,
      double avg,
      double loadedKg,
      double value, {
      bool total = false,
    }) {
      final st = total ? bold : num;
      return DataRow(
        color: total ? WidgetStateProperty.all(AppColors.surfaceMuted) : null,
        onSelectChanged: varietyId == null ? null : (_) => openVarietyStockRegister(context, controller, varietyId),
        cells: [
          DataCell(
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(name, style: TextStyle(fontWeight: total ? FontWeight.w800 : FontWeight.w600)),
                if (!total) const Icon(Icons.chevron_right_rounded, size: 16, color: AppColors.textMuted),
              ],
            ),
          ),
          DataCell(
            Text(
              (stockKg / 100).toStringAsFixed(2),
              style: st.copyWith(
                color: stockKg < 0 ? AppColors.negative : AppColors.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          DataCell(Text('$bags', style: st)),
          DataCell(Text(qtl.toStringAsFixed(2), style: st)),
          DataCell(Text(AppFormat.currency(amt), style: st)),
          DataCell(
            Text(
              avg > 0 ? '₹${avg.toStringAsFixed(0)}' : '—',
              style: st.copyWith(color: AppColors.amber, fontWeight: FontWeight.w800),
            ),
          ),
          DataCell(Text((loadedKg / 100).toStringAsFixed(2), style: st)),
          DataCell(Text(AppFormat.currency(value), style: st)),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: SectionHeader(title: 'Stock & Average by Variety')),
            TextButton.icon(
              onPressed: () => _csv(context, rows),
              icon: const Icon(Icons.table_chart_outlined, size: 16),
              label: const Text('CSV'),
            ),
            TextButton.icon(
              onPressed: () => _pdf(context, rows),
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
              label: const Text('PDF'),
            ),
          ],
        ),
        const Text(
          'Avg ₹/qtl = total purchase amount ÷ total purchase quintals. Tap a variety for its stock register.',
          style: TextStyle(fontSize: 12, color: AppColors.textMuted),
        ),
        const SizedBox(height: 8),
        Card(
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(AppColors.surfaceMuted),
              columnSpacing: 18,
              horizontalMargin: 12,
              showCheckboxColumn: false,
              columns: const [
                DataColumn(label: Text('Variety', style: head)),
                DataColumn(label: Text('Stock Qtl', style: head), numeric: true),
                DataColumn(label: Text('Bags', style: head), numeric: true),
                DataColumn(label: Text('Bought Qtl', style: head), numeric: true),
                DataColumn(label: Text('Purchase Amt', style: head), numeric: true),
                DataColumn(label: Text('Avg ₹/qtl', style: head), numeric: true),
                DataColumn(label: Text('Loaded Qtl', style: head), numeric: true),
                DataColumn(label: Text('Stock Value', style: head), numeric: true),
              ],
              rows: [
                for (final s in rows)
                  row(
                    s.variety.name,
                    s.variety.id,
                    s.availableKg,
                    s.availableBags,
                    s.purchaseQuintals,
                    s.purchaseAmount,
                    s.avgPurchaseRatePerQuintal,
                    s.loadedKg,
                    s.estimatedStockValue,
                  ),
                row(
                  'TOTAL',
                  null,
                  t.stockKg,
                  t.stockBags,
                  t.purchaseQtl,
                  t.purchaseAmount,
                  t.avgPerQtl,
                  t.loadedKg,
                  t.stockValue,
                  total: true,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Totals {
  _Totals(List<VarietyStockSummary> rows) {
    for (final s in rows) {
      stockKg += s.availableKg;
      stockBags += s.availableBags;
      purchaseQtl += s.purchaseQuintals;
      purchaseAmount += s.purchaseAmount;
      loadedKg += s.loadedKg;
      stockValue += s.estimatedStockValue;
    }
  }
  double stockKg = 0;
  int stockBags = 0;
  double purchaseQtl = 0;
  double purchaseAmount = 0;
  double loadedKg = 0;
  double stockValue = 0;

  double get avgPerQtl => purchaseQtl > 0 ? purchaseAmount / purchaseQtl : 0;
}
