import 'package:flutter/material.dart';

import '../../../data/services/export_service.dart';
import '../../../domain/models/analytics.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_cards.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../app_controller.dart';
import 'variety_rates_section.dart';

enum _ReportPeriod { today, week, month, all, custom }

class ReportsView extends StatefulWidget {
  const ReportsView({super.key, required this.controller});
  final AppController controller;

  @override
  State<ReportsView> createState() => _ReportsViewState();
}

class _ReportsViewState extends State<ReportsView> {
  _ReportPeriod _period = _ReportPeriod.week;
  DateTimeRange? _customRange;

  String get _periodLabel => switch (_period) {
        _ReportPeriod.today => 'Today',
        _ReportPeriod.week => 'Last 7 Days',
        _ReportPeriod.month => 'Last 30 Days',
        _ReportPeriod.all => 'All Time',
        _ReportPeriod.custom => _customRange != null
            ? '${AppFormat.dayMonth(_customRange!.start)} - ${AppFormat.dayMonth(_customRange!.end)}'
            : 'Custom Range',
      };

  PeriodSummary get _summary => switch (_period) {
        _ReportPeriod.today => widget.controller.todaySummary,
        _ReportPeriod.week => widget.controller.last7DaysSummary,
        _ReportPeriod.month => widget.controller.last30DaysSummary,
        _ReportPeriod.all => widget.controller.allTimeSummary,
        _ReportPeriod.custom => _customRange != null
            ? widget.controller.periodSummary(start: _customRange!.start, end: _customRange!.end)
            : widget.controller.last7DaysSummary,
      };

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDateRange: _customRange ?? DateTimeRange(start: now.subtract(const Duration(days: 6)), end: now),
    );
    if (picked != null) {
      setState(() {
        _customRange = picked;
        _period = _ReportPeriod.custom;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _summary;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            // Period selector chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final entry in const [
                    (_ReportPeriod.today, 'Today'),
                    (_ReportPeriod.week, '7 Days'),
                    (_ReportPeriod.month, '30 Days'),
                    (_ReportPeriod.all, 'All Time'),
                  ]) ...[
                    ChoiceChip(
                      label: Text(entry.$2),
                      selected: _period == entry.$1,
                      onSelected: (_) => setState(() => _period = entry.$1),
                    ),
                    const SizedBox(width: 6),
                  ],
                  ActionChip(
                    avatar: const Icon(Icons.date_range_outlined, size: 16),
                    label: Text(_period == _ReportPeriod.custom ? _periodLabel : 'Custom'),
                    onPressed: _pickCustomRange,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Export buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: s.dailyMetrics.isEmpty
                        ? null
                        : () async {
                            try {
                              await ExportService.shareDailySummaryCsv(
                                s,
                                periodLabel: _periodLabel,
                              );
                            } catch (e) {
                              if (context.mounted) showAppSnackBar(context, 'CSV export failed: $e', isError: true);
                            }
                          },
                    icon: const Icon(Icons.table_chart_outlined, size: 18),
                    label: const Text('Export CSV'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () async {
                      try {
                        await ExportService.sharePeriodReportPdf(
                          summary: s,
                          stocks: widget.controller.varietyStocks,
                          settings: widget.controller.settings,
                          periodLabel: _periodLabel,
                        );
                      } catch (e) {
                        if (context.mounted) showAppSnackBar(context, 'PDF export failed: $e', isError: true);
                      }
                    },
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                    label: const Text('Share PDF'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Daily Average Highlights
            SectionHeader(title: 'Daily Averages • ${s.activeDays} Active Day${s.activeDays == 1 ? "" : "s"}'),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: MetricCard(
                    title: 'Avg Daily Buying',
                    value: AppFormat.kg(s.avgDailyBuyingKg),
                    subtitle:
                        '${s.avgDailyBuyingBags.toStringAsFixed(0)} bags/day • ${AppFormat.qtl(s.avgDailyBuyingKg)}/day',
                    icon: Icons.south_west_rounded,
                    accentColor: AppColors.primary,
                    tintColor: AppColors.primaryLight,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: MetricCard(
                    title: 'Avg Daily Loading',
                    value: AppFormat.kg(s.avgDailyLoadingKg),
                    subtitle:
                        '${s.avgDailyLoadingBags.toStringAsFixed(0)} bags/day • ${AppFormat.qtl(s.avgDailyLoadingKg)}/day',
                    icon: Icons.north_east_rounded,
                    accentColor: AppColors.loading,
                    tintColor: AppColors.loadingLight,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: MetricCard(
                    title: 'Avg Buy Rate',
                    value: s.avgBuyingRatePerKg > 0 ? AppFormat.rateKg(s.avgBuyingRatePerKg) : '—',
                    subtitle: s.avgBuyingRatePerKg > 0
                        ? '${AppFormat.rateQtl(s.avgBuyingRatePerKg)}${s.avgMoisturePercent != null ? " • ${s.avgMoisturePercent!.toStringAsFixed(1)}% moist" : ""}'
                        : 'No buying data',
                    icon: Icons.trending_down_rounded,
                    accentColor: AppColors.amber,
                    tintColor: AppColors.amberLight,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: MetricCard(
                    title: 'Avg Load Rate',
                    value: s.avgLoadingRatePerKg > 0 ? AppFormat.rateKg(s.avgLoadingRatePerKg) : '—',
                    subtitle: s.avgLoadingRatePerKg > 0 ? AppFormat.rateQtl(s.avgLoadingRatePerKg) : 'No loading data',
                    icon: Icons.trending_up_rounded,
                    accentColor: AppColors.loading,
                    tintColor: AppColors.loadingLight,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Totals & Margin Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    _kv('Total Buying', '${AppFormat.kg(s.totalBuyingKg)} (${AppFormat.bags(s.totalBuyingBags)}) • ${AppFormat.currency(s.totalBuyingAmount)}'),
                    const SizedBox(height: 6),
                    _kv('Total Loading', '${AppFormat.kg(s.totalLoadingKg)} (${AppFormat.bags(s.totalLoadingBags)}) • ${AppFormat.currency(s.totalLoadingAmount)}'),
                    if (s.minBuyingRatePerKg > 0) ...[
                      const SizedBox(height: 6),
                      _kv(
                        'Buying Rate Range',
                        '${AppFormat.rateKg(s.minBuyingRatePerKg)} – ${AppFormat.rateKg(s.maxBuyingRatePerKg)}',
                      ),
                    ],
                    const Divider(height: 18),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Est. Trading Margin', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            s.avgMarginPerKg != 0
                                ? '${s.avgMarginPerKg >= 0 ? "+" : ""}₹${s.avgMarginPerKg.toStringAsFixed(2)}/kg (${s.estimatedGrossProfit >= 0 ? "+" : ""}${AppFormat.currency(s.estimatedGrossProfit)})'
                                : '—',
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                              color: s.avgMarginPerKg >= 0 ? AppColors.positive : AppColors.negative,
                              fontFeatures: tabularNums,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Charts
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Daily Buying vs Loading (kg)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    BuyingLoadingBarChart(metrics: s.dailyMetrics, height: 170),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Daily Weighted Avg Buying Rate (₹/kg)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    RateTrendChart(metrics: s.dailyMetrics, height: 135),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Variety-wise average buying rate (period + daily)
            VarietyRatesSection(
              controller: widget.controller,
              start: s.start,
              end: s.end,
              periodLabel: _periodLabel,
            ),
            const SizedBox(height: 18),

            // Day-by-Day Register Table
            const SectionHeader(title: 'Day-by-Day Register'),
            const SizedBox(height: 10),
            if (s.dailyMetrics.isEmpty)
              const EmptyStateCard(
                icon: Icons.bar_chart_outlined,
                title: 'No data in this period',
                message: 'Add buying or loading records, or pick a wider date range above.',
              )
            else
              Card(
                clipBehavior: Clip.antiAlias,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingRowColor: WidgetStateProperty.all(AppColors.surfaceMuted),
                    columnSpacing: 18,
                    columns: const [
                      DataColumn(label: Text('Date', style: TextStyle(fontWeight: FontWeight.w700))),
                      DataColumn(label: Text('Buy kg', style: TextStyle(fontWeight: FontWeight.w700)), numeric: true),
                      DataColumn(label: Text('Buy Avg', style: TextStyle(fontWeight: FontWeight.w700)), numeric: true),
                      DataColumn(label: Text('Load kg', style: TextStyle(fontWeight: FontWeight.w700)), numeric: true),
                      DataColumn(label: Text('Load Avg', style: TextStyle(fontWeight: FontWeight.w700)), numeric: true),
                      DataColumn(label: Text('Net kg', style: TextStyle(fontWeight: FontWeight.w700)), numeric: true),
                    ],
                    rows: s.dailyMetrics.reversed.map((d) {
                      return DataRow(
                        cells: [
                          DataCell(Text(AppFormat.dayMonth(d.day), style: const TextStyle(fontWeight: FontWeight.w600))),
                          DataCell(Text(AppFormat.kg(d.buyingKg, withUnit: false), style: const TextStyle(fontFeatures: tabularNums))),
                          DataCell(Text(
                            d.buyingWeightedRateKg > 0 ? '₹${d.buyingWeightedRateKg.toStringAsFixed(2)}' : '—',
                            style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontFeatures: tabularNums),
                          )),
                          DataCell(Text(AppFormat.kg(d.loadingKg, withUnit: false), style: const TextStyle(fontFeatures: tabularNums))),
                          DataCell(Text(
                            d.loadingWeightedRateKg > 0 ? '₹${d.loadingWeightedRateKg.toStringAsFixed(2)}' : '—',
                            style: const TextStyle(color: AppColors.loading, fontWeight: FontWeight.w600, fontFeatures: tabularNums),
                          )),
                          DataCell(Text(
                            '${d.netFlowKg >= 0 ? "+" : ""}${AppFormat.kg(d.netFlowKg, withUnit: false)}',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: d.netFlowKg >= 0 ? AppColors.primary : AppColors.loading,
                              fontFeatures: tabularNums,
                            ),
                          )),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _kv(String label, String value) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, fontFeatures: tabularNums),
            ),
          ),
        ],
      );
}
