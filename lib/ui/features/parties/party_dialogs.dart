import 'package:flutter/material.dart';

import '../../../domain/models/party.dart';
import '../../../domain/models/payment.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../app_controller.dart';
import 'party_search_field.dart';

/// Adds or edits a farmer, buyer or mill. While a new name is typed, people
/// already in the list are shown with their village, to avoid adding someone
/// twice. With [pickExisting], tapping one returns that person instead.
Future<int?> showPartyFormDialog(
  BuildContext context,
  AppController controller, {
  Party? existing,
  PartyType initialType = PartyType.supplier,
  String initialName = '',
  bool pickExisting = false,
}) async {
  final nameCtrl = TextEditingController(text: existing?.name ?? initialName);
  final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
  final villageCtrl = TextEditingController(text: existing?.village ?? '');
  final openingCtrl = TextEditingController(
    text: existing != null && existing.openingBalance != 0
        ? existing.openingBalance.abs().toStringAsFixed(0)
        : '',
  );
  final notesCtrl = TextEditingController(text: existing?.notes ?? '');
  var selectedType = existing?.type ?? initialType;
  var openingIsReceivable = (existing?.openingBalance ?? (initialType == PartyType.buyer ? 1 : -1)) >= 0;
  final formKey = GlobalKey<FormState>();

  final savedId = await showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final typedName = nameCtrl.text.trim();
        final alreadyThere = existing != null || typedName.length < 2
            ? const <Party>[]
            : searchParties(controller.parties, typedName);
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.viewInsetsOf(ctx).bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          existing == null ? 'Add Party / Customer' : 'Edit Party',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<PartyType>(
                    segments: const [
                      ButtonSegment(value: PartyType.supplier, label: Text('Supplier')),
                      ButtonSegment(value: PartyType.buyer, label: Text('Buyer/Mill')),
                      ButtonSegment(value: PartyType.both, label: Text('Both')),
                    ],
                    selected: {selectedType},
                    onSelectionChanged: (set) {
                      setState(() {
                        selectedType = set.first;
                        if (existing == null) {
                          openingIsReceivable = selectedType == PartyType.buyer;
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Party / Farmer / Mill Name *',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                    onChanged: existing == null ? (_) => setState(() {}) : null,
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter name' : null,
                  ),
                  if (alreadyThere.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Material(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(12),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                            child: Text(
                              pickExisting ? 'Already in your list: tap to use' : 'Already in your list',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary),
                            ),
                          ),
                          for (final p in alreadyThere.take(4))
                            PartySuggestionTile(
                              party: p,
                              onTap: pickExisting ? () => Navigator.pop(ctx, p.id) : null,
                            ),
                          if (alreadyThere.length > 4)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                              child: Text(
                                '+ ${alreadyThere.length - 4} more',
                                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: phoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Mobile No.',
                            prefixIcon: Icon(Icons.phone_outlined),
                          ),
                          validator: AppFormat.mobileError,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: villageCtrl,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Village / City',
                            prefixIcon: Icon(Icons.location_on_outlined),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: openingCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Opening Balance (₹)',
                            prefixText: '₹ ',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: false, label: Text('To Pay')),
                          ButtonSegment(value: true, label: Text('To Get')),
                        ],
                        selected: {openingIsReceivable},
                        onSelectionChanged: (s) => setState(() => openingIsReceivable = s.first),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Notes (optional)',
                      prefixIcon: Icon(Icons.notes_outlined),
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;
                      final rawBal = AppFormat.parseDouble(openingCtrl.text);
                      final signedOpening = rawBal == 0
                          ? 0.0
                          : (openingIsReceivable ? rawBal : -rawBal);
                      final party = Party(
                        id: existing?.id ?? 0,
                        name: nameCtrl.text.trim(),
                        type: selectedType,
                        phone: phoneCtrl.text.trim(),
                        village: villageCtrl.text.trim(),
                        openingBalance: signedOpening,
                        notes: notesCtrl.text.trim(),
                        createdAt: existing?.createdAt ?? DateTime.now(),
                      );
                      final id = await controller.saveParty(party);
                      if (ctx.mounted) Navigator.pop(ctx, id);
                    },
                    icon: const Icon(Icons.check_rounded),
                    label: Text(existing == null ? 'Save Party' : 'Update Party'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );

  // The text boxes are still on screen while the sheet slides shut, so their
  // controllers are left to be cleaned up with it instead of disposed here.
  return savedId;
}

Future<void> showPaymentFormDialog(
  BuildContext context,
  AppController controller, {
  Party? preselectedParty,
  PaymentDirection? initialDirection,
}) async {
  if (controller.parties.isEmpty) {
    showAppSnackBar(context, 'Add a customer/party first before recording payment.', isError: true);
    return;
  }

  var selectedParty = preselectedParty ?? controller.parties.first;
  var direction = initialDirection ??
      (selectedParty.type == PartyType.buyer
          ? PaymentDirection.received
          : PaymentDirection.paid);
  var mode = 'Cash';
  var selectedDate = DateTime.now();

  final amountCtrl = TextEditingController();
  final refCtrl = TextEditingController();
  final notesCtrl = TextEditingController();
  final formKey = GlobalKey<FormState>();

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final summary = controller.summaryForParty(selectedParty.id);
        final bal = summary?.netBalance ?? 0.0;
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.viewInsetsOf(ctx).bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Record Payment', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      ),
                      IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SegmentedButton<PaymentDirection>(
                    segments: const [
                      ButtonSegment(
                        value: PaymentDirection.paid,
                        label: Text('Paid Out'),
                        icon: Icon(Icons.arrow_upward_rounded, size: 16),
                      ),
                      ButtonSegment(
                        value: PaymentDirection.received,
                        label: Text('Received In'),
                        icon: Icon(Icons.arrow_downward_rounded, size: 16),
                      ),
                    ],
                    selected: {direction},
                    onSelectionChanged: (s) => setState(() => direction = s.first),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<int>(
                    initialValue: selectedParty.id,
                    decoration: const InputDecoration(
                      labelText: 'Party / Customer',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                    items: controller.parties
                        .map((p) => DropdownMenuItem(value: p.id, child: Text(p.name)))
                        .toList(),
                    onChanged: preselectedParty != null
                        ? null
                        : (id) {
                            final found = controller.partyById(id ?? -1);
                            if (found != null) {
                              setState(() => selectedParty = found);
                            }
                          },
                  ),
                  const SizedBox(height: 6),
                  Text(
                    bal == 0
                        ? 'Current Balance: Settled'
                        : bal > 0
                            ? 'Current Balance: To Receive ${AppFormat.currency(bal)}'
                            : 'Current Balance: To Pay ${AppFormat.currency(bal.abs())}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: bal > 0
                          ? AppColors.positive
                          : bal < 0
                              ? AppColors.negative
                              : AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: amountCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Amount (₹) *',
                            prefixText: '₹ ',
                          ),
                          validator: (v) {
                            final val = AppFormat.parseDouble(v ?? '');
                            return val <= 0 ? 'Enter amount > 0' : null;
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: selectedDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2100),
                          );
                          if (picked != null) {
                            setState(() => selectedDate = picked);
                          }
                        },
                        icon: const Icon(Icons.calendar_today_outlined, size: 16),
                        label: Text(AppFormat.dayMonth(selectedDate)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: ['Cash', 'UPI', 'Bank', 'Cheque'].map((m) {
                      return ChoiceChip(
                        label: Text(m),
                        selected: mode == m,
                        onSelected: (_) => setState(() => mode = m),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: refCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Reference / UTR / Cheque No.',
                      prefixIcon: Icon(Icons.tag_outlined),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Notes (optional)',
                      prefixIcon: Icon(Icons.notes_outlined),
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;
                      final rec = PaymentRecord(
                        id: 0,
                        partyId: selectedParty.id,
                        direction: direction,
                        amount: AppFormat.parseDouble(amountCtrl.text),
                        date: selectedDate,
                        mode: mode,
                        reference: refCtrl.text.trim(),
                        notes: notesCtrl.text.trim(),
                        createdAt: DateTime.now(),
                      );
                      await controller.savePayment(rec);
                      if (ctx.mounted) {
                        Navigator.pop(ctx);
                        showAppSnackBar(
                          context,
                          '${direction == PaymentDirection.paid ? "Paid" : "Received"} ${AppFormat.currency(rec.amount)} saved.',
                        );
                      }
                    },
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Save Payment'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );

  amountCtrl.dispose();
  refCtrl.dispose();
  notesCtrl.dispose();
}
