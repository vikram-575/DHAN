import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../data/services/export_service.dart';
import '../../../domain/models/analytics.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_cards.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../app_controller.dart';

/// Variety-wise average buying rate: for the whole period and for each day.
class VarietyRatesSection extends StatefulWidget {
  const VarietyRatesSection({
    super.key,
    required this.controller,
    required this.start,
    required this.end,
    required this.periodLabel,
  });

  final AppController controller;
  final DateTime start;
  final DateTime end;
  final String periodLabel;

  @override
  State<VarietyRatesSection> createState() => _VarietyRatesSectionState();
}

class _VarietyRatesSectionState extends State<VarietyRatesSection> {
  int? _varietyId; // null = all varieties

  static String _rs(double v) => '₹${v.toStringAsFixed(2)}';
  static String _qtlRate(double perKg) => '₹${(perKg * 100).toStringAsFixed(0)}';

  static const _headers = [
    'Date',
    'Variety',
    'Slips',
    'Bags',
    'Qtl',
    'Avg Rs/qtl',
    'Avg Rs/kg',
    'Min Rs/kg',
    'Max Rs/kg',
    'Amount Rs',
  ];

  List<String> _row(VarietyBuyingRate r) => [
        r.day != null ? AppFormat.date(r.day!) : 'Period',
        r.varietyName,
        '${r.slips}',
        '${r.bags}',
        r.quintals.toStringAsFixed(2),
        r.avgRatePerQuintal.toStringAsFixed(0),
        r.avgRatePerKg.toStringAsFixed(2),
        r.minRatePerKg.toStringAsFixed(2),
        r.maxRatePerKg.toStringAsFixed(2),
        r.grainAmount.toStringAsFixed(0),
      ];

  Future<void> _exportPdf(List<VarietyBuyingRate> daily, List<VarietyBuyingRate> period) async {
    try {
      await ExportService.shareTablePdf(
        title: 'Variety-wise Daily Average Buying Rate',
        subtitle: '${widget.periodLabel} • ${AppFormat.date(widget.start)} to ${AppFormat.date(widget.end)}',
        headers: _headers,
        rows: [for (final r in daily) _row(r)],
        settings: widget.controller.settings,
        filePrefix: 'variety_avg_rates',
        footerLines: [
          'Period average by variety:',
          for (final p in period)
            '${p.varietyName}: Rs ${p.avgRatePerQuintal.toStringAsFixed(0)}/qtl '
                '= Rs ${p.grainAmount.toStringAsFixed(0)} / ${p.quintals.toStringAsFixed(2)} qtl, '
                '${p.slips} slips, range Rs ${p.minRatePerKg.toStringAsFixed(2)}-${p.maxRatePerKg.toStringAsFixed(2)}/kg',
        ],
        cellAlignments: {for (var i = 2; i < _headers.length; i++) i: pw.Alignment.centerRight},
      );
    } catch (e) {
      if (mounted) showAppSnackBar(context, 'PDF export failed: $e', isError: true);
    }
  }

  Future<void> _exportCsv(List<VarietyBuyingRate> daily, List<VarietyBuyingRate> period) async {
    try {
      await ExportService.shareTableCsv(
        headers: _headers,
        rows: [
          for (final r in daily) _row(r),
          for (final p in period) _row(p),
        ],
        filePrefix: 'variety_avg_rates',
        subject: 'Variety-wise Daily Average Buying Rate',
      );
    } catch (e) {
      if (mounted) showAppSnackBar(context, 'CSV export failed: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rates = widget.controller.varietyBuyingRates(start: widget.start, end: widget.end);
    final period = rates.period;
    if (_varietyId != null && !period.any((p) => p.varietyId == _varietyId)) _varietyId = null;
    final daily = _varietyId == null ? rates.daily : rates.daily.where((r) => r.varietyId == _varietyId).toList();

    final byDay = <DateTime, List<VarietyBuyingRate>>{};
    for (final r in daily) {
      byDay.putIfAbsent(r.day!, () => []).add(r);
    }
    final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'Average Buying Rate by Variety',
          actionLabel: period.isEmpty ? null : 'PDF',
          onAction: period.isEmpty ? null : () => _exportPdf(daily, period),
        ),
        const SizedBox(height: 4),
        const Text(
          'Average = total purchase amount ÷ total quintals bought (payable weight after cuts).',
          style: TextStyle(fontSize: 12, color: AppColors.textMuted),
        ),
        const SizedBox(height: 10),
        if (period.isEmpty)
          const EmptyStateCard(
            icon: Icons.grass_outlined,
            title: 'No buying in this period',
            message: 'Add buying slips, or pick a wider date range above.',
          )
        else ...[
          LayoutBuilder(
            builder: (context, c) {
              // As many ~210px columns as fit, stretched to fill the row.
              final cols = ((c.maxWidth + 10) / 220).floor().clamp(1, 6);
              final w = (c.maxWidth - 10 * (cols - 1)) / cols;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [for (final p in period) _PeriodRateCard(rate: p, width: w)],
              );
            },
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Expanded(
                child: Text('Daily Average by Variety', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              ),
              TextButton.icon(
                onPressed: () => _exportCsv(daily, period),
                icon: const Icon(Icons.table_chart_outlined, size: 16),
                label: const Text('CSV'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                ChoiceChip(
                  label: const Text('All varieties'),
                  selected: _varietyId == null,
                  onSelected: (_) => setState(() => _varietyId = null),
                ),
                for (final p in period) ...[
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: Text(p.varietyName),
                    selected: _varietyId == p.varietyId,
                    onSelected: (_) => setState(() => _varietyId = p.varietyId),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          for (final d in days)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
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
                          child: Text(
                            AppFormat.relativeDay(d) == AppFormat.date(d)
                                ? AppFormat.date(d)
                                : '${AppFormat.relativeDay(d)} • ${AppFormat.date(d)}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          '${byDay[d]!.fold<double>(0, (s, r) => s + r.quintals).toStringAsFixed(2)} qtl',
                          style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, fontFeatures: tabularNums),
                        ),
                      ],
                    ),
                  ),
                  for (final r in byDay[d]!) _DailyRateRow(rate: r),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

class _PeriodRateCard extends StatelessWidget {
  const _PeriodRateCard({required this.rate, required this.width});
  final VarietyBuyingRate rate;
  final double width;

  @override
  Widget build(BuildContext context) {
    final r = rate;
    return SizedBox(
      width: width,
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(r.varietyName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              const SizedBox(height: 6),
              Text(
                '${_VarietyRatesSectionState._qtlRate(r.avgRatePerKg)}/qtl',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
                  color: AppColors.primary,
                  fontFeatures: tabularNums,
                ),
              ),
              Text(
                'avg ${_VarietyRatesSectionState._rs(r.avgRatePerKg)}/kg',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontFeatures: tabularNums),
              ),
              const SizedBox(height: 6),
              Text(
                '${AppFormat.currency(r.grainAmount)} ÷ ${r.quintals.toStringAsFixed(2)} qtl',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontFeatures: tabularNums),
              ),
              Text(
                '${r.bags} bags • ${r.slips} slip${r.slips == 1 ? '' : 's'}',
                style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
              if (r.hasRateSpread)
                Text(
                  'Range ${_VarietyRatesSectionState._rs(r.minRatePerKg)} – ${_VarietyRatesSectionState._rs(r.maxRatePerKg)}/kg',
                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted, fontFeatures: tabularNums),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DailyRateRow extends StatelessWidget {
  const _DailyRateRow({required this.rate});
  final VarietyBuyingRate rate;

  @override
  Widget build(BuildContext context) {
    final r = rate;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(r.varietyName, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(
                  '${AppFormat.currency(r.grainAmount)} ÷ ${r.quintals.toStringAsFixed(2)} qtl • ${r.slips} slip${r.slips == 1 ? '' : 's'}'
                  '${r.hasRateSpread ? ' • ${_VarietyRatesSectionState._rs(r.minRatePerKg)}–${_VarietyRatesSectionState._rs(r.maxRatePerKg)}' : ''}',
                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted, fontFeatures: tabularNums),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${_VarietyRatesSectionState._qtlRate(r.avgRatePerKg)}/qtl',
                style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primary, fontFeatures: tabularNums),
              ),
              Text(
                '${_VarietyRatesSectionState._rs(r.avgRatePerKg)}/kg',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontFeatures: tabularNums),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
