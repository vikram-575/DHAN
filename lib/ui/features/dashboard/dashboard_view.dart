import 'package:flutter/material.dart';

import '../../../domain/models/analytics.dart';
import '../../../domain/models/paddy_transaction.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_cards.dart';
import '../../core/widgets/charts.dart';
import '../app_controller.dart';
import '../parties/party_detail_view.dart';
import '../parties/party_dialogs.dart';
import '../records/buying_form_sheet.dart';
import '../records/loading_form_sheet.dart';
import '../records/transaction_detail_sheet.dart';

class DashboardView extends StatelessWidget {
  const DashboardView({
    super.key,
    required this.controller,
    required this.onNavigateTab,
  });

  final AppController controller;
  final ValueChanged<int> onNavigateTab;

  @override
  Widget build(BuildContext context) {
    final today = controller.todaySummary;
    final week = controller.last7DaysSummary;
    final recent = controller.transactions.take(6).toList();
    final stocks = controller.varietyStocks;

    return RefreshIndicator(
      onRefresh: controller.refresh,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
            children: [
              // Welcome / Business header strip
              _StockHeroCard(
                totalKg: controller.totalStockKg,
                totalBags: controller.totalStockBags,
                totalValue: controller.totalStockValue,
                businessName: controller.settings.businessName,
                onTap: () => onNavigateTab(2),
              ),
              const SizedBox(height: 14),

              // Quick Actions
              Row(
                children: [
                  Expanded(
                    child: _QuickActionBtn(
                      icon: Icons.south_west_rounded,
                      label: 'Buy Paddy',
                      color: AppColors.primary,
                      tint: AppColors.primaryLight,
                      onTap: () => showBuyingFormSheet(context, controller),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _QuickActionBtn(
                      icon: Icons.north_east_rounded,
                      label: 'Load Dispatch',
                      color: AppColors.loading,
                      tint: AppColors.loadingLight,
                      onTap: () => showLoadingFormSheet(context, controller),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _QuickActionBtn(
                      icon: Icons.payments_outlined,
                      label: 'Payment',
                      color: AppColors.amber,
                      tint: AppColors.amberLight,
                      onTap: () => showPaymentFormDialog(context, controller),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _QuickActionBtn(
                      icon: Icons.person_add_outlined,
                      label: 'Party',
                      color: AppColors.textPrimary,
                      tint: AppColors.surfaceMuted,
                      onTap: () => showPartyFormDialog(context, controller),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Brand new, empty data file: show how to start.
              if (controller.transactions.isEmpty && controller.parties.isEmpty) ...[
                const EmptyStateCard(
                  icon: Icons.agriculture_outlined,
                  title: 'Welcome to Dhan Manager',
                  message:
                      'Start by adding a farmer in Parties, then tap Buy Paddy above for your first buying slip. '
                      'Everything is saved on this computer.',
                ),
                const SizedBox(height: 16),
              ],

              // Today's Summary 2x2 grid
              const SectionHeader(title: "Today's Activity"),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: MetricCard(
                      title: 'Today Buying',
                      value: AppFormat.kg(today.totalBuyingKg),
                      subtitle: today.buyingCount > 0
                          ? '${AppFormat.bags(today.totalBuyingBags)} • ${AppFormat.rateKg(today.avgBuyingRatePerKg)}'
                          : 'No buying today',
                      icon: Icons.south_west_rounded,
                      accentColor: AppColors.primary,
                      tintColor: AppColors.primaryLight,
                      onTap: () => onNavigateTab(1),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: MetricCard(
                      title: 'Today Loading',
                      value: AppFormat.kg(today.totalLoadingKg),
                      subtitle: today.loadingCount > 0
                          ? '${AppFormat.bags(today.totalLoadingBags)} • ${AppFormat.rateKg(today.avgLoadingRatePerKg)}'
                          : 'No loading today',
                      icon: Icons.north_east_rounded,
                      accentColor: AppColors.loading,
                      tintColor: AppColors.loadingLight,
                      onTap: () => onNavigateTab(1),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: MetricCard(
                      title: 'To Pay (Suppliers)',
                      value: AppFormat.compactCurrency(controller.totalToPay),
                      subtitle: 'Pending farmer/party dues',
                      icon: Icons.arrow_upward_rounded,
                      accentColor: AppColors.negative,
                      tintColor: AppColors.negativeLight,
                      onTap: () => onNavigateTab(3),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: MetricCard(
                      title: 'To Receive (Buyers)',
                      value: AppFormat.compactCurrency(controller.totalToReceive),
                      subtitle: 'Pending mill/buyer dues',
                      icon: Icons.arrow_downward_rounded,
                      accentColor: AppColors.positive,
                      tintColor: AppColors.positiveLight,
                      onTap: () => onNavigateTab(3),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Farmer payments by promised date
              if (controller.farmerPaymentDues.isNotEmpty) ...[
                SectionHeader(
                  title: 'Farmer Payments Due',
                  actionLabel: 'Parties',
                  onAction: () => onNavigateTab(3),
                ),
                const SizedBox(height: 10),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (final due in controller.farmerPaymentDues.take(6))
                        _PaymentDueTile(
                          due: due,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => PartyDetailView(controller: controller, partyId: due.party.id),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
              ],

              // 7-day Daily Average summary card
              SectionHeader(
                title: '7-Day Daily Averages',
                actionLabel: 'Full Report',
                onAction: () => onNavigateTab(5),
              ),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _AvgStat(
                              label: 'Avg Buy / Day',
                              value: AppFormat.kg(week.avgDailyBuyingKg),
                              sub: week.avgBuyingRatePerKg > 0
                                  ? AppFormat.rateKg(week.avgBuyingRatePerKg)
                                  : '—',
                              color: AppColors.primary,
                            ),
                          ),
                          Container(width: 1, height: 42, color: AppColors.border),
                          Expanded(
                            child: _AvgStat(
                              label: 'Avg Load / Day',
                              value: AppFormat.kg(week.avgDailyLoadingKg),
                              sub: week.avgLoadingRatePerKg > 0
                                  ? AppFormat.rateKg(week.avgLoadingRatePerKg)
                                  : '—',
                              color: AppColors.loading,
                            ),
                          ),
                          Container(width: 1, height: 42, color: AppColors.border),
                          Expanded(
                            child: _AvgStat(
                              label: 'Avg Margin',
                              value: week.avgMarginPerKg != 0
                                  ? '${week.avgMarginPerKg > 0 ? "+" : ""}₹${week.avgMarginPerKg.toStringAsFixed(2)}'
                                  : '—',
                              sub: 'per kg',
                              color: week.avgMarginPerKg >= 0 ? AppColors.positive : AppColors.negative,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 24),
                      BuyingLoadingBarChart(metrics: week.dailyMetrics, height: 155),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Stock by Variety
              if (stocks.any((s) => s.availableKg != 0 || s.boughtKg > 0)) ...[
                SectionHeader(
                  title: 'Godown Stock by Variety',
                  actionLabel: 'Manage',
                  onAction: () => onNavigateTab(2),
                ),
                const SizedBox(height: 10),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        StockDistributionBar(stocks: stocks),
                        const SizedBox(height: 12),
                        const Divider(height: 1),
                        for (final s in stocks.where((e) => e.availableKg != 0 || e.boughtKg > 0).take(5))
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(s.variety.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                            subtitle: Text(
                              'Avg Buy ${s.avgBuyingRatePerKg > 0 ? AppFormat.rateKg(s.avgBuyingRatePerKg) : "—"} • ${AppFormat.bags(s.availableBags)}',
                              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                            ),
                            trailing: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  AppFormat.kg(s.availableKg),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                    color: s.availableKg >= 0 ? AppColors.textPrimary : AppColors.negative,
                                    fontFeatures: tabularNums,
                                  ),
                                ),
                                Text(
                                  AppFormat.qtl(s.availableKg),
                                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted, fontFeatures: tabularNums),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
              ],

              // Recent Activity
              if (recent.isNotEmpty) ...[
                SectionHeader(
                  title: 'Recent Records',
                  actionLabel: 'See All',
                  onAction: () => onNavigateTab(1),
                ),
                const SizedBox(height: 10),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (var i = 0; i < recent.length; i++) ...[
                        _RecentTxTile(
                          tx: recent[i],
                          partyName: controller.partyName(recent[i].partyId),
                          varietyName: controller.varietyName(recent[i].varietyId),
                          onTap: () => showTransactionDetailSheet(context, controller, recent[i]),
                        ),
                        if (i != recent.length - 1) const Divider(height: 1, indent: 60),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StockHeroCard extends StatelessWidget {
  const _StockHeroCard({
    required this.totalKg,
    required this.totalBags,
    required this.totalValue,
    required this.businessName,
    required this.onTap,
  });

  final double totalKg;
  final int totalBags;
  final double totalValue;
  final String businessName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.inventory_2_outlined, color: Colors.white70, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'CURRENT PADDY STOCK',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  Text(
                    AppFormat.qtl(totalKg),
                    style: const TextStyle(
                      color: Color(0xFFFFD685),
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      fontFeatures: tabularNums,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                AppFormat.kg(totalKg),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  fontFeatures: tabularNums,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _heroPill(Icons.shopping_bag_outlined, AppFormat.bags(totalBags)),
                  _heroPill(Icons.currency_rupee_rounded, 'Est. ${AppFormat.compactCurrency(totalValue)}'),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heroPill(IconData icon, String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 14),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                fontFeatures: tabularNums,
              ),
            ),
          ],
        ),
      );
}

class _QuickActionBtn extends StatelessWidget {
  const _QuickActionBtn({
    required this.icon,
    required this.label,
    required this.color,
    required this.tint,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color tint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, color: color, size: 19),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AvgStat extends StatelessWidget {
  const _AvgStat({
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
  });

  final String label;
  final String value;
  final String sub;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: color, fontFeatures: tabularNums),
            ),
          ),
          Text(sub, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, fontFeatures: tabularNums)),
        ],
      ),
    );
  }
}

class _RecentTxTile extends StatelessWidget {
  const _RecentTxTile({
    required this.tx,
    required this.partyName,
    required this.varietyName,
    required this.onTap,
  });

  final PaddyTransaction tx;
  final String partyName;
  final String varietyName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isBuy = tx.type == TransactionType.buying;
    final color = isBuy ? AppColors.primary : AppColors.loading;
    final tint = isBuy ? AppColors.primaryLight : AppColors.loadingLight;

    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(10)),
        child: Icon(
          isBuy ? Icons.south_west_rounded : Icons.north_east_rounded,
          color: color,
          size: 19,
        ),
      ),
      title: Text(
        partyName,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${tx.slipNumber} • $varietyName • ${AppFormat.relativeDay(tx.date)}',
        style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            AppFormat.kg(tx.netWeightKg),
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: color, fontFeatures: tabularNums),
          ),
          Text(
            '${AppFormat.currency(tx.totalAmount)} • ${AppFormat.bags(tx.bags)}',
            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, fontFeatures: tabularNums),
          ),
        ],
      ),
    );
  }
}

class _PaymentDueTile extends StatelessWidget {
  const _PaymentDueTile({required this.due, required this.onTap});

  final PaymentDue due;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final days = due.daysLeft(DateTime.now());
    final (String label, Color color, Color tint) = days < 0
        ? ('${-days} day${days == -1 ? '' : 's'} overdue', AppColors.negative, AppColors.negativeLight)
        : days == 0
            ? ('Due today', AppColors.amber, AppColors.amberLight)
            : days <= 3
                ? ('In $days day${days == 1 ? '' : 's'}', AppColors.amber, AppColors.amberLight)
                : ('In $days days', AppColors.textSecondary, AppColors.background);
    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: tint,
        foregroundColor: color,
        child: const Icon(Icons.event_note_outlined, size: 20),
      ),
      title: Text(due.party.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
      subtitle: Text(
        'Pay by ${AppFormat.date(due.dueDate)} • ${due.unpaidSlipCount} slip${due.unpaidSlipCount == 1 ? '' : 's'}',
        style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            AppFormat.currency(due.amountDue),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, fontFeatures: tabularNums),
          ),
          Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }
}
