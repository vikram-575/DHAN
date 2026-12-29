import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../data/services/export_service.dart';
import '../../../domain/models/analytics.dart';
import '../../../domain/models/party.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_cards.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../app_controller.dart';
import 'delete_party_dialog.dart';
import 'party_detail_view.dart';
import 'party_dialogs.dart';

/// Register of all farmers (suppliers) with village and mobile number.
class FarmerListView extends StatefulWidget {
  const FarmerListView({super.key, required this.controller});
  final AppController controller;

  @override
  State<FarmerListView> createState() => _FarmerListViewState();
}

class _FarmerListViewState extends State<FarmerListView> {
  final _searchCtrl = TextEditingController();
  String? _village; // null = all villages
  bool _noRecordOnly = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<PartySummary> get _allFarmers => widget.controller.partySummaries
      .where((s) => s.party.type != PartyType.buyer)
      .toList();

  List<String> get _villages {
    final set = <String>{};
    for (final s in _allFarmers) {
      set.add(_villageLabel(s.party));
    }
    return set.toList()..sort();
  }

  static String _villageLabel(Party p) => p.village.trim().isEmpty ? 'No village' : p.village.trim();

  List<PartySummary> get _filtered {
    final q = _searchCtrl.text.trim().toLowerCase();
    final list = _allFarmers.where((s) {
      final p = s.party;
      if (_noRecordOnly && s.hasRecords) return false;
      if (_village != null && _villageLabel(p) != _village) return false;
      if (q.isEmpty) return true;
      return '${p.name} ${p.village} ${p.phone}'.toLowerCase().contains(q);
    }).toList();
    list.sort((a, b) {
      final v = _villageLabel(a.party).toLowerCase().compareTo(_villageLabel(b.party).toLowerCase());
      return v != 0 ? v : a.party.name.toLowerCase().compareTo(b.party.name.toLowerCase());
    });
    return list;
  }

  List<String> _row(int i, PartySummary s) {
    final bal = s.netBalance;
    return [
      '${i + 1}',
      s.party.name,
      s.party.village,
      s.party.phone,
      s.buyingKg > 0 ? (s.buyingKg / 100).toStringAsFixed(2) : '',
      bal < -0.5 ? bal.abs().toStringAsFixed(0) : '',
    ];
  }

  Future<void> _exportPdf(List<PartySummary> items) async {
    final totalDue = items.fold<double>(0, (sum, s) => s.netBalance < 0 ? sum + s.netBalance.abs() : sum);
    try {
      await ExportService.shareTablePdf(
        title: 'Farmer List',
        subtitle: '${items.length} farmers${_village != null ? ' • Village: $_village' : ''} • ${AppFormat.date(DateTime.now())}',
        headers: const ['#', 'Farmer Name', 'Village', 'Mobile No.', 'Paddy (qtl)', 'To Pay (Rs)'],
        rows: [for (var i = 0; i < items.length; i++) _row(i, items[i])],
        settings: widget.controller.settings,
        filePrefix: 'farmer_list',
        footerLines: ['Total to pay farmers: Rs ${totalDue.toStringAsFixed(0)}'],
        cellAlignments: const {
          0: pw.Alignment.center,
          4: pw.Alignment.centerRight,
          5: pw.Alignment.centerRight,
        },
      );
    } catch (e) {
      if (mounted) showAppSnackBar(context, 'Export failed: $e', isError: true);
    }
  }

  Future<void> _exportCsv(List<PartySummary> items) async {
    try {
      await ExportService.shareTableCsv(
        headers: const ['#', 'Farmer Name', 'Village', 'Mobile No.', 'Paddy (qtl)', 'To Pay (Rs)'],
        rows: [for (var i = 0; i < items.length; i++) _row(i, items[i])],
        filePrefix: 'farmer_list',
        subject: 'Farmer List',
      );
    } catch (e) {
      if (mounted) showAppSnackBar(context, 'Export failed: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final items = _filtered;
        final villages = _villages;
        if (_village != null && !villages.contains(_village)) _village = null;
        final noRecord = _allFarmers.where((s) => !s.hasRecords).length;
        final withoutMobile = items.where((s) => s.party.phone.trim().isEmpty).length;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Farmer List'),
            actions: [
              PopupMenuButton<String>(
                tooltip: 'Export',
                icon: const Icon(Icons.ios_share_outlined),
                onSelected: (v) => v == 'pdf' ? _exportPdf(items) : _exportCsv(items),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'pdf', child: Text('Print / Share PDF')),
                  PopupMenuItem(value: 'csv', child: Text('Export CSV (Excel)')),
                ],
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => showPartyFormDialog(context, widget.controller, initialType: PartyType.supplier),
            icon: const Icon(Icons.person_add_alt_1_outlined),
            label: const Text('Add Farmer'),
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Column(
                      children: [
                        TextField(
                          controller: _searchCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            hintText: 'Search name, village or mobile...',
                            prefixIcon: Icon(Icons.search, size: 20),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 38,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              ChoiceChip(
                                label: Text('All villages (${_allFarmers.length})'),
                                selected: _village == null,
                                onSelected: (_) => setState(() => _village = null),
                              ),
                              if (noRecord > 0 || _noRecordOnly) ...[
                                const SizedBox(width: 6),
                                FilterChip(
                                  label: Text('No records ($noRecord)'),
                                  selected: _noRecordOnly,
                                  onSelected: (v) => setState(() => _noRecordOnly = v),
                                ),
                              ],
                              for (final v in villages) ...[
                                const SizedBox(width: 6),
                                ChoiceChip(
                                  label: Text(v),
                                  selected: _village == v,
                                  onSelected: (_) => setState(() => _village = v),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Text(
                              '${items.length} farmer${items.length == 1 ? '' : 's'}',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                            if (withoutMobile > 0) ...[
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '• $withoutMobile without mobile no.',
                                  style: const TextStyle(fontSize: 12, color: AppColors.amber, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: items.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(20),
                            child: Center(
                              child: EmptyStateCard(
                                icon: Icons.agriculture_outlined,
                                title: 'No farmers found',
                                message: _allFarmers.isEmpty
                                    ? 'Add your farmers with their village and mobile number.'
                                    : 'Try a different search or village.',
                                actionLabel: 'Add Farmer',
                                onAction: () => showPartyFormDialog(
                                  context,
                                  widget.controller,
                                  initialType: PartyType.supplier,
                                ),
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 6, 16, 96),
                            itemCount: items.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 6),
                            itemBuilder: (ctx, i) => _FarmerTile(
                              index: i,
                              summary: items[i],
                              onOpen: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => PartyDetailView(
                                    controller: widget.controller,
                                    partyId: items[i].party.id,
                                  ),
                                ),
                              ),
                              onEdit: () => showPartyFormDialog(
                                context,
                                widget.controller,
                                existing: items[i].party,
                              ),
                              onDelete: items[i].hasRecords
                                  ? null
                                  : () => deletePartyWithConfirm(context, widget.controller, items[i].party),
                            ),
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
}

class _FarmerTile extends StatelessWidget {
  const _FarmerTile({
    required this.index,
    required this.summary,
    required this.onOpen,
    required this.onEdit,
    required this.onDelete,
  });

  final int index;
  final PartySummary summary;
  final VoidCallback onOpen;
  final VoidCallback onEdit;

  /// Null for a farmer with records, who cannot be deleted.
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final p = summary.party;
    final bal = summary.netBalance;
    const muted = TextStyle(fontSize: 12.5, color: AppColors.textSecondary);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: Text(
                  '${index + 1}',
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.textMuted),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 14,
                      runSpacing: 2,
                      children: [
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.location_on_outlined, size: 14, color: AppColors.textMuted),
                          const SizedBox(width: 3),
                          Text(p.village.isEmpty ? '—' : p.village, style: muted),
                        ]),
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.phone_outlined, size: 14, color: AppColors.textMuted),
                          const SizedBox(width: 3),
                          SelectableText(
                            p.phone.isEmpty ? 'No mobile' : p.phone,
                            style: p.phone.isEmpty
                                ? muted.copyWith(color: AppColors.amber)
                                : muted.copyWith(fontFeatures: tabularNums),
                          ),
                        ]),
                        if (summary.buyingKg > 0)
                          Text('${AppFormat.qtl(summary.buyingKg)} bought', style: muted),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    bal < -0.5 ? AppFormat.currency(bal.abs()) : (bal > 0.5 ? AppFormat.currency(bal) : 'Settled'),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: bal < -0.5
                          ? AppColors.negative
                          : bal > 0.5
                              ? AppColors.positive
                              : AppColors.textMuted,
                      fontFeatures: tabularNums,
                    ),
                  ),
                  if (bal.abs() > 0.5)
                    Text(
                      bal < 0 ? 'To Pay' : 'To Receive',
                      style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                    ),
                ],
              ),
              IconButton(
                tooltip: 'Edit farmer',
                visualDensity: VisualDensity.compact,
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 18),
              ),
              if (onDelete != null)
                IconButton(
                  tooltip: 'Delete farmer',
                  visualDensity: VisualDensity.compact,
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.negative),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
