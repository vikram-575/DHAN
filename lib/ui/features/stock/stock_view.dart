import 'package:flutter/material.dart';

import '../../../domain/models/stock_adjustment.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_cards.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../app_controller.dart';
import 'stock_dialogs.dart';
import 'variety_stock_register_view.dart';
import 'variety_stock_table.dart';

void openVarietyStockRegister(BuildContext context, AppController controller, int varietyId) {
  Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => VarietyStockRegisterView(controller: controller, varietyId: varietyId),
    ),
  );
}

class StockView extends StatelessWidget {
  const StockView({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final stocks = controller.varietyStocks;
    final adjustments = controller.adjustments;

    return RefreshIndicator(
      onRefresh: controller.refresh,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
            children: [
              // Summary metrics
              Row(
                children: [
                  Expanded(
                    child: MetricCard(
                      title: 'Total Available',
                      value: AppFormat.kg(controller.totalStockKg),
                      subtitle:
                          '${AppFormat.qtl(controller.totalStockKg)} • ${AppFormat.bags(controller.totalStockBags)}',
                      icon: Icons.inventory_2_outlined,
                      accentColor: AppColors.primary,
                      tintColor: AppColors.primaryLight,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: MetricCard(
                      title: 'Est. Stock Value',
                      value: AppFormat.compactCurrency(controller.totalStockValue),
                      subtitle: '${stocks.where((s) => s.availableKg > 0).length} active varieties',
                      icon: Icons.account_balance_wallet_outlined,
                      accentColor: AppColors.amber,
                      tintColor: AppColors.amberLight,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Action buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => showStockAdjustmentDialog(context, controller),
                      icon: const Icon(Icons.tune_rounded, size: 18),
                      label: const Text('Opening / Adjust'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => showVarietyFormDialog(context, controller),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add Variety'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              VarietyStockTable(controller: controller),
              const SizedBox(height: 16),

              if (stocks.any((s) => s.availableKg > 0)) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Stock Mix Across Varieties',
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                        ),
                        const SizedBox(height: 10),
                        StockDistributionBar(stocks: stocks),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              const SectionHeader(title: 'Variety-Wise Godown Stock'),
              const SizedBox(height: 10),
              if (stocks.isEmpty)
                EmptyStateCard(
                  icon: Icons.grass_outlined,
                  title: 'No varieties yet',
                  message: 'Add paddy varieties like Basmati 1121, PR-126, or Sona Masoori to track stock separately.',
                  actionLabel: 'Add Variety',
                  onAction: () => showVarietyFormDialog(context, controller),
                )
              else
                for (final s in stocks) ...[
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => openVarietyStockRegister(context, controller, s.variety.id),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        s.variety.name,
                                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                                      ),
                                      Text(
                                        'Std bag: ${AppFormat.bagWeight(s.variety.defaultBagWeightKg)} kg${s.variety.notes.isNotEmpty ? " • ${s.variety.notes}" : ""}',
                                        style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      AppFormat.kg(s.availableKg),
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                        color: s.availableKg < 0
                                            ? AppColors.negative
                                            : s.availableKg > 0
                                            ? AppColors.primary
                                            : AppColors.textMuted,
                                        fontFeatures: tabularNums,
                                      ),
                                    ),
                                    Text(
                                      '${AppFormat.bags(s.availableBags)} • ${AppFormat.qtl(s.availableKg)}',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.textSecondary,
                                        fontFeatures: tabularNums,
                                      ),
                                    ),
                                  ],
                                ),
                                PopupMenuButton<String>(
                                  onSelected: (action) async {
                                    if (action == 'edit') {
                                      await showVarietyFormDialog(context, controller, existing: s.variety);
                                    } else if (action == 'adjust') {
                                      await showStockAdjustmentDialog(
                                        context,
                                        controller,
                                        initialVarietyId: s.variety.id,
                                      );
                                    } else if (action == 'delete') {
                                      final ok = await showConfirmDialog(
                                        context,
                                        title: 'Delete ${s.variety.name}?',
                                        message:
                                            'Only varieties without buying, loading, or adjustment history can be deleted.',
                                        confirmLabel: 'Delete',
                                        destructive: true,
                                      );
                                      if (ok && context.mounted) {
                                        final deleted = await controller.deleteVariety(s.variety.id);
                                        if (!deleted && context.mounted) {
                                          showAppSnackBar(
                                            context,
                                            'Cannot delete: records exist for ${s.variety.name}.',
                                            isError: true,
                                          );
                                        }
                                      }
                                    }
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(value: 'adjust', child: Text('Adjust / Opening Stock')),
                                    PopupMenuItem(value: 'edit', child: Text('Edit Variety')),
                                    PopupMenuItem(value: 'delete', child: Text('Delete Variety')),
                                  ],
                                ),
                              ],
                            ),
                            const Divider(height: 18),
                            Row(
                              children: [
                                _miniCol('Bought', '${s.purchaseQuintals.toStringAsFixed(2)} qtl'),
                                _miniCol('Loaded', '${s.loadedQuintals.toStringAsFixed(2)} qtl'),
                                _miniCol(
                                  'Avg Buy',
                                  s.avgPurchaseRatePerQuintal > 0
                                      ? '₹${s.avgPurchaseRatePerQuintal.toStringAsFixed(0)}/qtl'
                                      : '—',
                                ),
                                _miniCol(
                                  'Avg Load',
                                  s.avgLoadingRatePerKg > 0
                                      ? '₹${(s.avgLoadingRatePerKg * 100).toStringAsFixed(0)}/qtl'
                                      : '—',
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Tap to open stock register →',
                              style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],

              if (adjustments.isNotEmpty) ...[
                const SizedBox(height: 8),
                const SectionHeader(title: 'Recent Stock Adjustments'),
                const SizedBox(height: 10),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (var i = 0; i < adjustments.length; i++) ...[
                        _AdjustmentTile(
                          adj: adjustments[i],
                          onTap: () => showStockAdjustmentDialog(context, controller, existing: adjustments[i]),
                          varietyName: controller.varietyName(adjustments[i].varietyId),
                          onDelete: () async {
                            final ok = await showConfirmDialog(
                              context,
                              title: 'Remove stock adjustment?',
                              message: 'This will update the variety available stock immediately.',
                              confirmLabel: 'Remove',
                              destructive: true,
                            );
                            if (ok) {
                              await controller.deleteStockAdjustment(adjustments[i].id);
                            }
                          },
                        ),
                        if (i != adjustments.length - 1) const Divider(height: 1),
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

  Widget _miniCol(String label, String value) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, fontFeatures: tabularNums),
        ),
      ],
    ),
  );
}

class _AdjustmentTile extends StatelessWidget {
  const _AdjustmentTile({required this.adj, required this.varietyName, required this.onDelete, required this.onTap});

  final VoidCallback onTap;
  final StockAdjustment adj;
  final String varietyName;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final isLoss = adj.type == AdjustmentType.shortage;
    final color = isLoss ? AppColors.negative : AppColors.positive;
    return ListTile(
      onTap: onTap,
      title: Text(
        '$varietyName • ${adj.type.label}',
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
      ),
      subtitle: Text(
        '${AppFormat.date(adj.date)}${adj.reason.isNotEmpty ? " • ${adj.reason}" : ""}',
        style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${isLoss ? "-" : "+"}${AppFormat.kg(adj.weightKg)}',
                style: TextStyle(fontWeight: FontWeight.w800, color: color, fontFeatures: tabularNums),
              ),
              Text(
                '${isLoss ? "-" : "+"}${AppFormat.bags(adj.bags)}',
                style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
              ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, size: 19, color: AppColors.textMuted),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}
