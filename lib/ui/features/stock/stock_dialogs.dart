import 'package:flutter/material.dart';

import '../../../domain/models/paddy_variety.dart';
import '../../../domain/models/stock_adjustment.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../app_controller.dart';

Future<int?> showVarietyFormDialog(BuildContext context, AppController controller, {PaddyVariety? existing}) async {
  final nameCtrl = TextEditingController(text: existing?.name ?? '');
  final bagWtCtrl = TextEditingController(
    text: existing == null ? '' : AppFormat.bagWeight(existing.defaultBagWeightKg),
  );
  final notesCtrl = TextEditingController(text: existing?.notes ?? '');
  final formKey = GlobalKey<FormState>();

  final id = await showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(
        existing == null ? 'Add Paddy Variety' : 'Edit Variety',
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      content: SingleChildScrollView(
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Variety Name *', hintText: 'e.g., Basmati 1509, PR-114'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter variety name' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: bagWtCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Weight per Bag *',
                  suffixText: 'kg',
                  hintText: 'e.g., 40.2',
                  helperText: 'Weight on the scale, bori included.\nFilled in by itself on new slips.',
                  helperMaxLines: 2),
                validator: (v) => AppFormat.parseDouble(v ?? '') <= 0 ? 'Enter weight per bag' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: notesCtrl,
                decoration: const InputDecoration(labelText: 'Notes (optional)'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(
          onPressed: () async {
            if (!formKey.currentState!.validate()) return;
            try {
              final savedId = await controller.saveVariety(
                PaddyVariety(
                  id: existing?.id ?? 0,
                  name: nameCtrl.text.trim(),
                  defaultBagWeightKg: AppFormat.parseDouble(bagWtCtrl.text),
                  notes: notesCtrl.text.trim(),
                ),
              );
              if (ctx.mounted) Navigator.pop(ctx, savedId);
            } catch (e) {
              if (ctx.mounted) {
                showAppSnackBar(ctx, e is StateError ? e.message : e.toString(), isError: true);
              }
            }
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );

  // The text boxes are still on screen while the dialog closes, so their
  // controllers are left to be cleaned up with it instead of disposed here.
  return id;
}

Future<void> showStockAdjustmentDialog(
  BuildContext context,
  AppController controller, {
  int? initialVarietyId,
  StockAdjustment? existing,
}) async {
  if (controller.varieties.isEmpty) {
    showAppSnackBar(context, 'Add a paddy variety first.', isError: true);
    return;
  }

  final e = existing;
  String num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();
  var selectedVarietyId = e?.varietyId ?? initialVarietyId ?? controller.varieties.first.id;
  var type = e?.type ?? AdjustmentType.opening;
  var selectedDate = e?.date ?? DateTime.now();
  String? autoWeight;

  final bagsCtrl = TextEditingController(text: e != null && e.bags > 0 ? '${e.bags}' : '');
  final wtCtrl = TextEditingController(text: e != null ? num(e.weightKg) : '');
  final rateCtrl = TextEditingController(text: e != null && e.ratePerKg > 0 ? num(e.ratePerKg) : '');
  final reasonCtrl = TextEditingController(text: e?.reason ?? '');
  final formKey = GlobalKey<FormState>();

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        return Padding(
          padding: EdgeInsets.only(left: 20, right: 20, top: 20, bottom: MediaQuery.viewInsetsOf(ctx).bottom + 20),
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
                          e != null ? 'Edit Stock Adjustment' : 'Stock Adjustment / Opening',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                        ),
                      ),
                      IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SegmentedButton<AdjustmentType>(
                    segments: const [
                      ButtonSegment(value: AdjustmentType.opening, label: Text('Opening')),
                      ButtonSegment(value: AdjustmentType.addition, label: Text('Excess +')),
                      ButtonSegment(value: AdjustmentType.shortage, label: Text('Loss -')),
                    ],
                    selected: {type},
                    onSelectionChanged: (s) => setState(() => type = s.first),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: selectedVarietyId,
                    decoration: const InputDecoration(labelText: 'Paddy Variety'),
                    items: controller.varieties.map((v) => DropdownMenuItem(value: v.id, child: Text(v.name))).toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => selectedVarietyId = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: bagsCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Bags (Bora)'),
                          onChanged: (val) {
                            final bags = AppFormat.parseInt(val);
                            final v = controller.varietyById(selectedVarietyId);
                            // Keep filling while typing (5, then 50), but never over a typed weight.
                            if (bags > 0 && v != null && (wtCtrl.text.trim().isEmpty || wtCtrl.text == autoWeight)) {
                              // Stock is counted without the bori.
                              final net = v.defaultBagWeightKg - controller.settings.defaultBardanaKgPerBag;
                              wtCtrl.text = autoWeight = AppFormat.bagWeight(bags * net);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: wtCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Weight (kg) *', suffixText: 'kg'),
                          validator: (v) => AppFormat.parseDouble(v ?? '') <= 0 ? 'Enter weight > 0' : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: type != AdjustmentType.shortage
                            ? TextFormField(
                                controller: rateCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: const InputDecoration(labelText: 'Est. Rate (₹/kg)', prefixText: '₹ '),
                              )
                            : const SizedBox.shrink(),
                      ),
                      if (type != AdjustmentType.shortage) const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: selectedDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2100),
                          );
                          if (picked != null) setState(() => selectedDate = picked);
                        },
                        icon: const Icon(Icons.calendar_today_outlined, size: 16),
                        label: Text(AppFormat.dayMonth(selectedDate)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: reasonCtrl,
                    decoration: InputDecoration(
                      labelText: type == AdjustmentType.shortage
                          ? 'Reason (e.g., driage, moisture loss)'
                          : 'Reason / Godown Note',
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;
                      await controller.saveStockAdjustment(
                        StockAdjustment(
                          id: e?.id ?? 0,
                          varietyId: selectedVarietyId,
                          type: type,
                          date: selectedDate,
                          bags: AppFormat.parseInt(bagsCtrl.text),
                          weightKg: AppFormat.parseDouble(wtCtrl.text),
                          ratePerKg: type == AdjustmentType.shortage ? 0.0 : AppFormat.parseDouble(rateCtrl.text),
                          reason: reasonCtrl.text.trim(),
                          createdAt: e?.createdAt ?? DateTime.now(),
                        ),
                      );
                      if (ctx.mounted) {
                        Navigator.pop(ctx);
                        showAppSnackBar(context, e != null ? 'Stock adjustment updated.' : 'Stock adjustment saved.');
                      }
                    },
                    icon: const Icon(Icons.check_rounded),
                    label: Text(e != null ? 'Update Adjustment' : 'Save Adjustment'),
                  ),
                  if (e != null) ...[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      style: TextButton.styleFrom(foregroundColor: AppColors.negative),
                      onPressed: () async {
                        final ok = await showConfirmDialog(
                          ctx,
                          title: 'Delete this adjustment?',
                          message: 'Stock of this variety will be updated immediately.',
                          confirmLabel: 'Delete',
                          destructive: true,
                        );
                        if (!ok) return;
                        await controller.deleteStockAdjustment(e.id);
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                          showAppSnackBar(context, 'Stock adjustment deleted.');
                        }
                      },
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Delete Adjustment'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    ),
  );

  bagsCtrl.dispose();
  wtCtrl.dispose();
  rateCtrl.dispose();
  reasonCtrl.dispose();
}
