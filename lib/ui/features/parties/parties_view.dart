import 'package:flutter/material.dart';

import '../../../domain/models/analytics.dart';
import '../../../domain/models/party.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_cards.dart';
import '../app_controller.dart';
import 'farmer_list_view.dart';
import 'party_detail_view.dart';
import 'party_dialogs.dart';

enum _PartyFilter { all, suppliers, buyers, pending }

class PartiesView extends StatefulWidget {
  const PartiesView({super.key, required this.controller});
  final AppController controller;

  @override
  State<PartiesView> createState() => _PartiesViewState();
}

class _PartiesViewState extends State<PartiesView> {
  final _searchCtrl = TextEditingController();
  _PartyFilter _filter = _PartyFilter.all;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<PartySummary> get _filtered {
    final q = _searchCtrl.text.trim().toLowerCase();
    return widget.controller.partySummaries.where((s) {
      final p = s.party;
      switch (_filter) {
        case _PartyFilter.suppliers:
          if (p.type == PartyType.buyer) return false;
        case _PartyFilter.buyers:
          if (p.type == PartyType.supplier) return false;
        case _PartyFilter.pending:
          if (s.netBalance.abs() < 0.01) return false;
        case _PartyFilter.all:
          break;
      }
      if (q.isNotEmpty) {
        final hay = '${p.name} ${p.village} ${p.phone}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final items = _filtered;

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
                        child: MetricCard(
                          title: 'To Pay',
                          value: AppFormat.currency(
                            widget.controller.totalToPay,
                          ),
                          icon: Icons.arrow_upward_rounded,
                          accentColor: AppColors.negative,
                          tintColor: AppColors.negativeLight,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: MetricCard(
                          title: 'To Receive',
                          value: AppFormat.currency(
                            widget.controller.totalToReceive,
                          ),
                          icon: Icons.arrow_downward_rounded,
                          accentColor: AppColors.positive,
                          tintColor: AppColors.positiveLight,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      hintText: 'Search farmer, mill, village, phone...',
                      prefixIcon: Icon(Icons.search, size: 20),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  FarmerListView(controller: widget.controller),
                            ),
                          ),
                          icon: const Icon(
                            Icons.agriculture_outlined,
                            size: 18,
                          ),
                          label: const Text('Farmer List'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () =>
                              showPartyFormDialog(context, widget.controller),
                          icon: const Icon(
                            Icons.person_add_alt_1_outlined,
                            size: 18,
                          ),
                          label: const Text('Add Party'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final entry in const [
                          (_PartyFilter.all, 'All'),
                          (_PartyFilter.suppliers, 'Suppliers'),
                          (_PartyFilter.buyers, 'Buyers / Mills'),
                          (_PartyFilter.pending, 'Pending Dues'),
                        ]) ...[
                          FilterChip(
                            label: Text(entry.$2),
                            selected: _filter == entry.$1,
                            onSelected: (_) =>
                                setState(() => _filter = entry.$1),
                          ),
                          const SizedBox(width: 6),
                        ],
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
                          icon: Icons.people_outline,
                          title: 'No parties found',
                          message: widget.controller.parties.isEmpty
                              ? 'Add farmers, suppliers, or rice mills to manage their ledger and pending balances.'
                              : 'Try changing your filter or search query.',
                          actionLabel: 'Add Party',
                          onAction: () =>
                              showPartyFormDialog(context, widget.controller),
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 96),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (ctx, i) {
                        final s = items[i];
                        final p = s.party;
                        final bal = s.netBalance;
                        final balColor = bal > 0.01
                            ? AppColors.positive
                            : bal < -0.01
                            ? AppColors.negative
                            : AppColors.textMuted;
                        final isBuyer = p.type == PartyType.buyer;
                        return Card(
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => PartyDetailView(
                                  controller: widget.controller,
                                  partyId: p.id,
                                ),
                              ),
                            ),
                            leading: CircleAvatar(
                              backgroundColor: isBuyer
                                  ? AppColors.loadingLight
                                  : AppColors.primaryLight,
                              foregroundColor: isBuyer
                                  ? AppColors.loading
                                  : AppColors.primary,
                              child: Text(
                                p.name.isNotEmpty
                                    ? p.name[0].toUpperCase()
                                    : '?',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            title: Text(
                              p.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            subtitle: Text(
                              [
                                p.type.label,
                                if (p.village.isNotEmpty) p.village,
                                if (p.phone.isNotEmpty) p.phone,
                                if (s.totalTradedKg > 0)
                                  AppFormat.kg(s.totalTradedKg),
                              ].join(' • '),
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textMuted,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  bal.abs() < 0.01
                                      ? 'Settled'
                                      : AppFormat.currency(bal.abs()),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14.5,
                                    color: balColor,
                                    fontFeatures: tabularNums,
                                  ),
                                ),
                                if (bal.abs() >= 0.01)
                                  Text(
                                    bal > 0 ? 'To Receive' : 'To Pay',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: balColor,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
