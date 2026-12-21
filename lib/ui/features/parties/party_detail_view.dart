import 'package:flutter/material.dart';

import '../../../data/services/export_service.dart';
import '../../../domain/models/party.dart';
import '../../../domain/models/payment.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_cards.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../app_controller.dart';
import '../records/buying_form_sheet.dart';
import '../records/loading_form_sheet.dart';
import '../records/transaction_detail_sheet.dart';
import 'party_dialogs.dart';

class PartyDetailView extends StatelessWidget {
  const PartyDetailView({
    super.key,
    required this.controller,
    required this.partyId,
  });

  final AppController controller;
  final int partyId;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final party = controller.partyById(partyId);
        final summary = controller.summaryForParty(partyId);
        if (party == null || summary == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Party Ledger')),
            body: const Center(child: Text('Party not found.')),
          );
        }

        final entries = controller.ledgerForParty(party);
        final bal = summary.netBalance;
        final balColor = bal > 0.01
            ? AppColors.positive
            : bal < -0.01
                ? AppColors.negative
                : AppColors.textMuted;

        return Scaffold(
          appBar: AppBar(
            title: Text(party.name),
            actions: [
              IconButton(
                tooltip: 'Share Statement PDF',
                onPressed: () async {
                  try {
                    await ExportService.sharePartyStatementPdf(
                      summary: summary,
                      entries: entries,
                      settings: controller.settings,
                    );
                  } catch (e) {
                    if (context.mounted) {
                      showAppSnackBar(context, 'PDF export failed: $e', isError: true);
                    }
                  }
                },
                icon: const Icon(Icons.picture_as_pdf_outlined),
              ),
              PopupMenuButton<String>(
                onSelected: (action) async {
                  if (action == 'edit') {
                    await showPartyFormDialog(context, controller, existing: party);
                  } else if (action == 'delete') {
                    final ok = await showConfirmDialog(
                      context,
                      title: 'Delete ${party.name}?',
                      message: 'Only parties with no buying, loading, or payment records can be deleted.',
                      confirmLabel: 'Delete',
                      destructive: true,
                    );
                    if (ok && context.mounted) {
                      final deleted = await controller.deleteParty(party.id);
                      if (deleted && context.mounted) {
                        Navigator.pop(context);
                        showAppSnackBar(context, '${party.name} deleted.');
                      } else if (context.mounted) {
                        showAppSnackBar(
                          context,
                          'Cannot delete: records exist for ${party.name}.',
                          isError: true,
                        );
                      }
                    }
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit Party')),
                  PopupMenuItem(value: 'delete', child: Text('Delete Party')),
                ],
              ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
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
                                      party.type.label,
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                                    ),
                                    if (party.village.isNotEmpty || party.phone.isNotEmpty)
                                      Text(
                                        [
                                          if (party.village.isNotEmpty) party.village,
                                          if (party.phone.isNotEmpty) party.phone,
                                        ].join(' • '),
                                        style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
                                      ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    bal.abs() < 0.01
                                        ? 'Settled'
                                        : bal > 0
                                            ? 'To Receive'
                                            : 'To Pay',
                                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: balColor),
                                  ),
                                  Text(
                                    AppFormat.currency(bal.abs()),
                                    style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      color: balColor,
                                      fontFeatures: tabularNums,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const Divider(height: 22),
                          Row(
                            children: [
                              Expanded(child: _stat('Bought', AppFormat.kg(summary.buyingKg), AppFormat.currency(summary.buyingTotal))),
                              Expanded(child: _stat('Loaded', AppFormat.kg(summary.loadingKg), AppFormat.currency(summary.loadingTotal))),
                              Expanded(child: _stat('Paid Out', AppFormat.currency(summary.totalPaidOut), 'Rcvd ${AppFormat.compactCurrency(summary.totalReceivedIn)}')),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => showPaymentFormDialog(
                            context,
                            controller,
                            preselectedParty: party,
                            initialDirection: party.type == PartyType.buyer
                                ? PaymentDirection.received
                                : PaymentDirection.paid,
                          ),
                          icon: const Icon(Icons.payments_outlined, size: 18),
                          label: const Text('Payment'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: party.type == PartyType.buyer
                                ? AppColors.loading
                                : AppColors.primary,
                          ),
                          onPressed: () {
                            if (party.type == PartyType.buyer) {
                              showLoadingFormSheet(context, controller, preselectedPartyId: party.id);
                            } else {
                              showBuyingFormSheet(context, controller, preselectedPartyId: party.id);
                            }
                          },
                          icon: Icon(
                            party.type == PartyType.buyer ? Icons.north_east_rounded : Icons.south_west_rounded,
                            size: 18,
                          ),
                          label: Text(party.type == PartyType.buyer ? 'New Load' : 'New Buy'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const SectionHeader(title: 'Account Statement (Khata)'),
                  const SizedBox(height: 10),
                  if (entries.isEmpty)
                    const EmptyStateCard(
                      icon: Icons.menu_book_outlined,
                      title: 'No ledger entries yet',
                      message: 'Buying slips, loading challans, and payments for this party will appear here chronologically.',
                    )
                  else
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          for (var i = entries.length - 1; i >= 0; i--) ...[
                            Builder(
                              builder: (_) {
                                final e = entries[i];
                                final isDebit = e.debit > 0;
                                return ListTile(
                                  onTap: () {
                                    if (e.transaction != null) {
                                      showTransactionDetailSheet(context, controller, e.transaction!);
                                    } else if (e.payment != null) {
                                      showConfirmDialog(
                                        context,
                                        title: 'Delete payment?',
                                        message: 'Delete ${e.title} of ${AppFormat.currency(e.payment!.amount)}?',
                                        confirmLabel: 'Delete',
                                        destructive: true,
                                      ).then((ok) {
                                        if (ok) controller.deletePayment(e.payment!.id);
                                      });
                                    }
                                  },
                                  title: Text(e.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                                  subtitle: Text(
                                    '${AppFormat.date(e.date)}${e.subtitle.isNotEmpty ? " • ${e.subtitle}" : ""}',
                                    style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                                  ),
                                  trailing: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        '${isDebit ? "+" : "-"}${AppFormat.currency(isDebit ? e.debit : e.credit)}',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13.5,
                                          color: isDebit ? AppColors.loading : AppColors.primary,
                                          fontFeatures: tabularNums,
                                        ),
                                      ),
                                      Text(
                                        'Bal ${AppFormat.currency(e.runningBalance.abs())} ${e.runningBalance >= 0 ? "Dr" : "Cr"}',
                                        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, fontFeatures: tabularNums),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                            if (i != 0) const Divider(height: 1),
                          ],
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

  Widget _stat(String label, String main, String sub) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(main, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, fontFeatures: tabularNums)),
          Text(sub, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, fontFeatures: tabularNums)),
        ],
      );
}
