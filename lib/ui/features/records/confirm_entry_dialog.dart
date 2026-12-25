import 'package:flutter/material.dart';

import '../../../domain/models/paddy_transaction.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../app_controller.dart';
import '../parties/party_search_field.dart';

/// Last check before a slip is saved: date, paddy variety, rate and bill are
/// shown large. True only when "Confirm & Save" is tapped; otherwise the form
/// stays open with everything still filled in.
Future<bool> confirmEntry(BuildContext context, AppController controller, PaddyTransaction tx) async {
  final buying = tx.type == TransactionType.buying;
  final party = controller.partyById(tx.partyId);
  final now = DateTime.now();
  final isToday = tx.date.year == now.year && tx.date.month == now.month && tx.date.day == now.day;
  final sameSlip = controller.transactions.any(
    (t) => t.id != tx.id && t.type == tx.type && t.slipNumber.toLowerCase() == tx.slipNumber.toLowerCase(),
  );
  final warnings = [
    if (!isToday) 'The date is not today.',
    // Far outside any paddy price: usually a quintal rate typed as per kg, or the reverse.
    if (tx.ratePerKg > 200 || tx.ratePerKg < 5) 'The rate looks wrong. Check /kg or /qtl.',
    if (tx.paidNowAmount > tx.totalAmount + 0.5) '${buying ? 'Paid' : 'Received'} amount is more than the bill.',
    if (sameSlip) 'Slip number ${tx.slipNumber} is already used.',
  ];

  Widget main(IconData icon, String label, String value, {String? detail}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: 10),
        SizedBox(width: 64, child: Text(label, style: const TextStyle(color: AppColors.textSecondary))),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value,
                textAlign: TextAlign.end,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
              ),
              if (detail != null)
                Text(
                  detail,
                  textAlign: TextAlign.end,
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget small(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      title: Text(
        tx.id == 0 ? 'Check before saving' : 'Check before updating',
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
      ),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            main(Icons.calendar_today_outlined, 'Date', AppFormat.date(tx.date)),
            main(Icons.grass_outlined, 'Variety', controller.varietyName(tx.varietyId)),
            main(
              Icons.currency_rupee,
              'Rate',
              AppFormat.rateQtl(tx.ratePerKg),
              detail: AppFormat.rateKg(tx.ratePerKg),
            ),
            main(
              Icons.receipt_long_outlined,
              'Bill',
              AppFormat.currency(tx.totalAmount, decimals: true),
              detail: buying && tx.labourPercent > 0 ? 'after labour and other cuts' : null,
            ),
            const Divider(height: 18),
            small(buying ? 'Farmer' : 'Buyer', party == null ? controller.partyName(tx.partyId) : partyLabel(party)),
            small('Slip No.', tx.slipNumber),
            small(
              buying ? 'Payable weight' : 'Weight',
              '${AppFormat.kg(tx.payableWeightKg)}  •  ${AppFormat.bags(tx.bags)}',
            ),
            if (tx.bags > 0) small('Weight per bag', '${AppFormat.bagWeight(tx.grossKgPerBag)} kg'),
            small(
              buying ? 'Paid now' : 'Received now',
              AppFormat.currency(tx.paidNowAmount, decimals: true),
            ),
            small(
              buying ? 'Balance to pay' : 'Balance to receive',
              AppFormat.currency(tx.balanceOnSlip, decimals: true),
            ),
            if (warnings.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: AppColors.amberLight, borderRadius: BorderRadius.circular(10)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final w in warnings)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.warning_amber_rounded, size: 17, color: AppColors.amber),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(w, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Go Back & Edit')),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(tx.id == 0 ? 'Confirm & Save' : 'Confirm & Update'),
        ),
      ],
    ),
  );
  return ok ?? false;
}
