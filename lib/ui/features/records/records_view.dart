import 'package:flutter/material.dart';

import '../../../data/services/export_service.dart';
import '../../../domain/models/paddy_transaction.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_cards.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../app_controller.dart';
import 'buying_form_sheet.dart';
import 'loading_form_sheet.dart';
import 'transaction_detail_sheet.dart';

class RecordsView extends StatefulWidget {
  const RecordsView({super.key, required this.controller});
  final AppController controller;

  @override
  State<RecordsView> createState() => _RecordsViewState();
}

class _RecordsViewState extends State<RecordsView> {
  final _searchCtrl = TextEditingController();
  TransactionType? _typeFilter;
  int? _varietyFilterId;
  DateTimeRange? _dateRange;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<PaddyTransaction> get _filtered {
    final query = _searchCtrl.text.trim().toLowerCase();
    return widget.controller.transactions.where((tx) {
      if (_typeFilter != null && tx.type != _typeFilter) return false;
      if (_varietyFilterId != null && tx.varietyId != _varietyFilterId) return false;
      if (_dateRange != null) {
        final d = DateTime(tx.date.year, tx.date.month, tx.date.day);
        final start = DateTime(_dateRange!.start.year, _dateRange!.start.month, _dateRange!.start.day);
        final end = DateTime(_dateRange!.end.year, _dateRange!.end.month, _dateRange!.end.day);
        if (d.isBefore(start) || d.isAfter(end)) return false;
      }
      if (query.isNotEmpty) {
        final party = widget.controller.partyName(tx.partyId).toLowerCase();
        final variety = widget.controller.varietyName(tx.varietyId).toLowerCase();
        final hay = '${tx.slipNumber} $party $variety ${tx.vehicleNo} ${tx.notes}'.toLowerCase();
        if (!hay.contains(query)) return false;
      }
      return true;
    }).toList();
  }

  Future<void> _exportCsv(List<PaddyTransaction> items) async {
    if (items.isEmpty) {
      showAppSnackBar(context, 'No records to export.', isError: true);
      return;
    }
    try {
      await ExportService.shareTransactionsCsv(
        transactions: items,
        partyNames: widget.controller.partyNames,
        varietyNames: widget.controller.varietyNames,
      );
    } catch (e) {
      if (mounted) showAppSnackBar(context, 'Export failed: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _filtered;
    final totalKg = items.fold<double>(0.0, (s, t) => s + t.netWeightKg);
    final totalBags = items.fold<int>(0, (s, t) => s + t.bags);
    final totalAmt = items.fold<double>(0.0, (s, t) => s + t.totalAmount);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            hintText: 'Search party, slip #, vehicle, variety...',
                            prefixIcon: const Icon(Icons.search, size: 20),
                            suffixIcon: _searchCtrl.text.isNotEmpty
                                ? IconButton(
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      setState(() {});
                                    },
                                    icon: const Icon(Icons.clear, size: 18),
                                  )
                                : null,
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.outlined(
                        tooltip: 'Filter date range',
                        onPressed: () async {
                          final picked = await showDateRangePicker(
                            context: context,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2100),
                            initialDateRange: _dateRange,
                          );
                          if (picked != null) setState(() => _dateRange = picked);
                        },
                        icon: Icon(
                          Icons.date_range_outlined,
                          color: _dateRange != null ? AppColors.primary : null,
                        ),
                      ),
                      IconButton.outlined(
                        tooltip: 'Export filtered CSV',
                        onPressed: () => _exportCsv(items),
                        icon: const Icon(Icons.file_download_outlined),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: SegmentedButton<TransactionType?>(
                          segments: const [
                            ButtonSegment(value: null, label: Text('All')),
                            ButtonSegment(value: TransactionType.buying, label: Text('Buying')),
                            ButtonSegment(value: TransactionType.loading, label: Text('Loading')),
                          ],
                          selected: {_typeFilter},
                          onSelectionChanged: (s) => setState(() => _typeFilter = s.first),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        if (_dateRange != null) ...[
                          InputChip(
                            label: Text('${AppFormat.dayMonth(_dateRange!.start)} - ${AppFormat.dayMonth(_dateRange!.end)}'),
                            onDeleted: () => setState(() => _dateRange = null),
                          ),
                          const SizedBox(width: 6),
                        ],
                        FilterChip(
                          label: const Text('All Varieties'),
                          selected: _varietyFilterId == null,
                          onSelected: (_) => setState(() => _varietyFilterId = null),
                        ),
                        const SizedBox(width: 6),
                        for (final v in widget.controller.varieties) ...[
                          FilterChip(
                            label: Text(v.name),
                            selected: _varietyFilterId == v.id,
                            onSelected: (_) => setState(() {
                              _varietyFilterId = _varietyFilterId == v.id ? null : v.id;
                            }),
                          ),
                          const SizedBox(width: 6),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Compact summary bar
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceMuted,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Text(
                          '${items.length} entries • ${AppFormat.bags(totalBags)}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary, fontFeatures: tabularNums),
                        ),
                        Text(
                          '${AppFormat.kg(totalKg)} • ${AppFormat.currency(totalAmt)}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textPrimary, fontFeatures: tabularNums),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
              ),
            ),
            Expanded(
              child: items.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(20),
                      child: Center(
                        child: EmptyStateCard(
                          icon: Icons.receipt_long_outlined,
                          title: 'No matching records',
                          message: widget.controller.transactions.isEmpty
                              ? 'Tap + to add your first paddy buying or loading entry.'
                              : 'Try clearing your search or filters.',
                          actionLabel: widget.controller.transactions.isEmpty ? 'Add Buying' : null,
                          onAction: widget.controller.transactions.isEmpty
                              ? () => showBuyingFormSheet(context, widget.controller)
                              : null,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 96),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (ctx, i) {
                        final tx = items[i];
                        final isBuy = tx.type == TransactionType.buying;
                        final color = isBuy ? AppColors.primary : AppColors.loading;
                        final tint = isBuy ? AppColors.primaryLight : AppColors.loadingLight;
                        return Card(
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => showTransactionDetailSheet(context, widget.controller, tx),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      StatusPill(
                                        label: isBuy ? 'BUY' : 'LOAD',
                                        color: color,
                                        backgroundColor: tint,
                                        icon: isBuy ? Icons.south_west_rounded : Icons.north_east_rounded,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        tx.slipNumber,
                                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary, fontFeatures: tabularNums),
                                      ),
                                      const Spacer(),
                                      Text(
                                        AppFormat.date(tx.date),
                                        style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              widget.controller.partyName(tx.partyId),
                                              style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${widget.controller.varietyName(tx.varietyId)} • ${AppFormat.bags(tx.bags)} • ${AppFormat.rateKg(tx.ratePerKg)}${tx.moisturePercent != null ? " • ${tx.moisturePercent!.toStringAsFixed(1)}% moist" : ""}',
                                              style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          Text(
                                            AppFormat.kg(tx.netWeightKg),
                                            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: color, fontFeatures: tabularNums),
                                          ),
                                          Text(
                                            AppFormat.currency(tx.totalAmount),
                                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary, fontFeatures: tabularNums),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  if (tx.balanceOnSlip > 0 || tx.vehicleNo.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        if (tx.vehicleNo.isNotEmpty)
                                          Expanded(
                                            child: Text(
                                              'Truck: ${tx.vehicleNo}',
                                              style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          )
                                        else
                                          const Spacer(),
                                        const SizedBox(width: 8),
                                        if (tx.balanceOnSlip > 0)
                                          StatusPill(
                                            label: 'Due ${AppFormat.currency(tx.balanceOnSlip)}',
                                            color: AppColors.negative,
                                            backgroundColor: AppColors.negativeLight,
                                          )
                                        else
                                          const StatusPill(
                                            label: 'Settled',
                                            color: AppColors.positive,
                                            backgroundColor: AppColors.positiveLight,
                                          ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
            // Quick dual bar at bottom? No, the shell FAB handles adding cleanly.
          ],
        ),
      ),
    );
  }
}

/// Optional helper sheet triggered by shell FAB for quick entry choice.
Future<void> showQuickAddSheet(BuildContext context, AppController controller) async {
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Quick Add', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            ListTile(
              leading: _sheetIcon(Icons.south_west_rounded, AppColors.primary, AppColors.primaryLight),
              title: const Text('Buy Paddy', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('Record farmer purchase, bags, weight & rate'),
              onTap: () {
                Navigator.pop(ctx);
                showBuyingFormSheet(context, controller);
              },
            ),
            ListTile(
              leading: _sheetIcon(Icons.north_east_rounded, AppColors.loading, AppColors.loadingLight),
              title: const Text('Load / Dispatch Paddy', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('Record mill loading challan, truck & freight'),
              onTap: () {
                Navigator.pop(ctx);
                showLoadingFormSheet(context, controller);
              },
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _sheetIcon(IconData icon, Color fg, Color bg) => Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Icon(icon, color: fg),
    );
