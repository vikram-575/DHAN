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

Future<void> showTransactionDetailSheet(BuildContext context, AppController controller, PaddyTransaction tx) async {
  final isBuy = tx.type == TransactionType.buying;
  final accent = isBuy ? AppColors.primary : AppColors.loading;
  final tint = isBuy ? AppColors.primaryLight : AppColors.loadingLight;
  final party = controller.partyById(tx.partyId);
  final varietyName = controller.varietyName(tx.varietyId);

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            Row(
              children: [
                StatusPill(
                  label: isBuy ? 'BUYING SLIP' : 'LOADING CHALLAN',
                  color: accent,
                  backgroundColor: tint,
                  icon: isBuy ? Icons.south_west_rounded : Icons.north_east_rounded,
                ),
                const Spacer(),
                Text(
                  tx.slipNumber,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, fontFeatures: tabularNums),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              party?.name ?? 'Unknown Party',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
            ),
            Text(
              '$varietyName • ${AppFormat.date(tx.date)}${tx.vehicleNo.isNotEmpty ? " • ${tx.vehicleNo}" : ""}',
              style: const TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  _detailRow('Bags (Bora)', AppFormat.bags(tx.bags)),
                  if (tx.hasLoose)
                    _detailRow('Loose Weight', '+ ${AppFormat.kg(tx.looseWeightKg)} (1 extra bori, no dhalta)'),
                  _detailRow(
                    'Gross Weight',
                    tx.bags > 0
                        ? '${AppFormat.kg(tx.grossWeightKg)} (${tx.grossKgPerBag.toStringAsFixed(3)} kg/bag)'
                        : AppFormat.kg(tx.grossWeightKg),
                  ),
                  if (isBuy && tx.hasBagCuts) ...[
                    if (tx.dhaltaKgPerBag > 0)
                      _detailRow('Dhalta (${_g(tx.dhaltaKgPerBag)}/bag)', '- ${AppFormat.kg(tx.dhaltaCutKg)}'),
                    if (tx.boriKgPerBag > 0)
                      _detailRow(
                        'Jute Bori (${_g(tx.boriKgPerBag)} × ${tx.boriCount})',
                        '- ${AppFormat.kg(tx.tareWeightKg)}',
                      ),
                    if (tx.labourKgPerBag > 0)
                      _detailRow(
                        'Labour (${_g(tx.labourKgPerBag)} × ${tx.boriCount})',
                        '- ${AppFormat.kg(tx.labourCutKg)}',
                      ),
                    if (tx.moisturePercent != null)
                      _detailRow('Moisture', '${tx.moisturePercent!.toStringAsFixed(1)}%'),
                    if (tx.moistureCutPercent > 0)
                      _detailRow('Extra Weight Cut', '${tx.moistureCutPercent.toStringAsFixed(1)}%'),
                    const Divider(height: 16),
                    _detailRow(
                      'Farmer Payable Wt',
                      '${AppFormat.kg(tx.payableWeightKg)} (${tx.payableKgPerBag.toStringAsFixed(3)} kg/bag)',
                      bold: true,
                    ),
                    _detailRow('Paddy into Stock', AppFormat.kg(tx.netWeightKg)),
                  ] else ...[
                    if (tx.tareWeightKg > 0) _detailRow('Tare / Bardana', '- ${AppFormat.kg(tx.tareWeightKg)}'),
                    const Divider(height: 16),
                    _detailRow(
                      'Net Weight',
                      '${AppFormat.kg(tx.netWeightKg)} (${AppFormat.qtl(tx.netWeightKg)})',
                      bold: true,
                    ),
                    if (tx.moisturePercent != null)
                      _detailRow('Moisture', '${tx.moisturePercent!.toStringAsFixed(1)}%'),
                    if (tx.moistureCutPercent > 0)
                      _detailRow(
                        'Payable Wt (${tx.moistureCutPercent.toStringAsFixed(1)}% cut)',
                        AppFormat.kg(tx.payableWeightKg),
                      ),
                  ],
                  _detailRow('Rate', '${AppFormat.rateKg(tx.ratePerKg)} (${AppFormat.rateQtl(tx.ratePerKg)})'),
                  const Divider(height: 16),
                  _detailRow('Grain Amount', AppFormat.currency(tx.grainAmount, decimals: true)),
                  if (tx.labourCharge > 0)
                    _detailRow(
                      isBuy
                          ? (tx.labourPercent > 0
                                ? 'Labour ${_pct(tx.labourPercent)}% (Less)'
                                : 'Labour / Hamali (Less)')
                          : 'Loading Labour (Add)',
                      '${isBuy ? "-" : "+"} ${AppFormat.currency(tx.labourCharge, decimals: true)}',
                    ),
                  if (tx.weighingCharge > 0)
                    _detailRow(
                      isBuy ? 'Weighing / Kanta (Less)' : 'Weighing (Add)',
                      '${isBuy ? "-" : "+"} ${AppFormat.currency(tx.weighingCharge, decimals: true)}',
                    ),
                  if (tx.freightCharge > 0)
                    _detailRow('Freight / Truck Rent', '+ ${AppFormat.currency(tx.freightCharge, decimals: true)}'),
                  if (tx.otherCharge > 0)
                    _detailRow(
                      'Other Charges',
                      '${isBuy ? "-" : "+"} ${AppFormat.currency(tx.otherCharge, decimals: true)}',
                    ),
                  const Divider(height: 16),
                  _detailRow(
                    'Total Amount',
                    AppFormat.currency(tx.totalAmount, decimals: true),
                    bold: true,
                    valueColor: accent,
                  ),
                  _detailRow(
                    '${isBuy ? "Paid Now" : "Received Now"} (${tx.paymentMode})',
                    AppFormat.currency(tx.paidNowAmount, decimals: true),
                  ),
                  _detailRow(
                    'Balance on Slip',
                    AppFormat.currency(tx.balanceOnSlip, decimals: true),
                    bold: true,
                    valueColor: tx.balanceOnSlip > 0 ? AppColors.negative : AppColors.positive,
                  ),
                  if (tx.paymentDueDate != null && tx.balanceOnSlip > 0)
                    _detailRow(
                      isBuy ? 'Pay Farmer By' : 'Payment Expected By',
                      AppFormat.date(tx.paymentDueDate!),
                      bold: true,
                    ),
                ],
              ),
            ),
            if (tx.destination.isNotEmpty || tx.driverName.isNotEmpty || tx.notes.isNotEmpty) ...[
              const SizedBox(height: 12),
              if (tx.destination.isNotEmpty)
                Text(
                  'Destination: ${tx.destination}',
                  style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
              if (tx.driverName.isNotEmpty || tx.driverPhone.isNotEmpty)
                Text(
                  'Driver: ${tx.driverName} ${tx.driverPhone.isNotEmpty ? "(${tx.driverPhone})" : ""}',
                  style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
              if (tx.notes.isNotEmpty)
                Text('Notes: ${tx.notes}', style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      if (party == null) return;
                      try {
                        await ExportService.shareTransactionSlipPdf(
                          tx: tx,
                          party: party,
                          varietyName: varietyName,
                          settings: controller.settings,
                        );
                      } catch (e) {
                        if (ctx.mounted) {
                          showAppSnackBar(ctx, 'Could not share PDF: $e', isError: true);
                        }
                      }
                    },
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                    label: const Text('Share PDF'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      if (isBuy) {
                        showBuyingFormSheet(context, controller, existing: tx);
                      } else {
                        showLoadingFormSheet(context, controller, existing: tx);
                      }
                    },
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Edit'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  onPressed: () async {
                    final ok = await showConfirmDialog(
                      ctx,
                      title: 'Delete ${tx.slipNumber}?',
                      message: 'This will remove the record and automatically recalculate stock and party balance.',
                      confirmLabel: 'Delete',
                      destructive: true,
                    );
                    if (ok) {
                      await controller.deleteTransaction(tx.id);
                      if (ctx.mounted) {
                        Navigator.pop(ctx);
                        showAppSnackBar(context, '${tx.slipNumber} deleted.');
                      }
                    }
                  },
                  icon: const Icon(Icons.delete_outline, color: AppColors.negative),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

String _g(double kg) => '${(kg * 1000).round()}g';

Widget _detailRow(String label, String value, {bool bold = false, Color? valueColor}) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 3.5),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              color: bold ? AppColors.textPrimary : AppColors.textSecondary,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13.5,
            color: valueColor ?? AppColors.textPrimary,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            fontFeatures: tabularNums,
          ),
        ),
      ],
    ),
  );
}

String _pct(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');
