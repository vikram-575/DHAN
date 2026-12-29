import 'package:flutter/material.dart';

import '../../../domain/models/labour.dart';
import '../../../domain/models/wage_part.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../app_controller.dart';

/// "Basmati 30 qtl × 1.3 kg × ₹45 = ₹1,755"
String describeWagePart(WagePart p) {
  final n = AppFormat.bagWeight;
  final total = AppFormat.currency(p.amount);
  return switch (p.type) {
    WagePartType.paddy => '${p.label} ${n(p.quantity)} qtl × ${n(p.kgPerQuintal)} kg × ₹${n(p.rate)} = $total',
    WagePartType.loading =>
      'Loading${p.label.isEmpty ? '' : ' ${p.label}'} ${n(p.quantity)} bori × ₹${n(p.rate)} = $total',
    WagePartType.other => '${p.label.isEmpty ? 'Other' : p.label} $total',
  };
}

/// Every part of a wage on its own line. Older wages have no parts and show
/// their single calculation.
String describeWage(LabourWage w) => [
  if (w.parts.isEmpty)
    '${w.quintals.toStringAsFixed(2)} qtl × ${AppFormat.bagWeight(w.kgPerQuintal)} kg × ${AppFormat.rateKg(w.paddyRatePerKg)}'
  else
    ...w.parts.map(describeWagePart),
  if (w.notes.isNotEmpty) w.notes,
].join('\n');

/// One editable line of the daily wage.
class WageRow {
  WageRow(this.type, {this.varietyId, double quantity = 0, double kg = 0, double rate = 0})
    : quantity = TextEditingController(text: _text(quantity)),
      kg = TextEditingController(text: _text(kg)),
      rate = TextEditingController(text: _text(rate)),
      label = TextEditingController();

  final WagePartType type;
  int? varietyId;

  /// Quintals, bori, or the rupees of an other amount.
  final TextEditingController quantity;
  final TextEditingController kg;
  final TextEditingController rate;
  final TextEditingController label;

  static String _text(double v) => v > 0 ? v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '') : '';
  static double _value(TextEditingController c) => AppFormat.parseDouble(c.text);

  bool get isEmpty =>
      _value(quantity) <= 0 && (type == WagePartType.other || type == WagePartType.loading || _value(rate) <= 0);

  /// What is missing on a half-filled line, or null when it can be saved.
  String? get problem {
    if (isEmpty) return null;
    if (type == WagePartType.other) return null;
    if (type == WagePartType.loading) {
      return _value(rate) > 0 ? null : 'Enter ₹ per bori for loading, or remove that line.';
    }
    if (varietyId == null) return 'Choose the paddy variety.';
    if (_value(quantity) <= 0 || _value(kg) <= 0 || _value(rate) <= 0) {
      return 'Enter quintals, kg per quintal and rate for each variety, or remove that line.';
    }
    return null;
  }

  WagePart toPart(AppController c) => WagePart(
    type: type,
    varietyId: varietyId,
    label: type == WagePartType.other ? label.text.trim() : (varietyId == null ? '' : c.varietyName(varietyId!)),
    quantity: type == WagePartType.other ? 0 : _value(quantity),
    kgPerQuintal: type == WagePartType.paddy ? _value(kg) : 0,
    rate: type == WagePartType.other ? 0 : _value(rate),
    otherAmount: type == WagePartType.other ? _value(quantity) : 0,
  );

  void dispose() {
    for (final c in [quantity, kg, rate, label]) {
      c.dispose();
    }
  }
}

/// The three groups of the daily wage form: paddy by variety, loading per
/// bori and other amounts. Every group can have several lines.
class WagePartsEditor extends StatelessWidget {
  const WagePartsEditor({
    super.key,
    required this.controller,
    required this.rows,
    required this.onChanged,
    required this.onVariety,
    required this.onAdd,
    required this.onRemove,
  });

  final AppController controller;
  final List<WageRow> rows;
  final VoidCallback onChanged;
  final void Function(WageRow row, int? varietyId) onVariety;
  final void Function(WagePartType type) onAdd;
  final void Function(WageRow row) onRemove;

  static const _groups = {
    WagePartType.paddy: ('Paddy by variety', 'Add variety', Icons.grass_outlined),
    WagePartType.loading: ('Loading per bori', 'Add loading', Icons.local_shipping_outlined),
    WagePartType.other: ('Other amount', 'Add other', Icons.add_card_outlined),
  };

  Widget _number(TextEditingController c, String label, {String? prefix, String? suffix}) => TextField(
    controller: c,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    decoration: InputDecoration(labelText: label, prefixText: prefix, suffixText: suffix, isDense: true),
    onChanged: (_) => onChanged(),
  );

  Widget _line(WageRow r) {
    final remove = IconButton(
      tooltip: 'Remove line',
      onPressed: () => onRemove(r),
      icon: const Icon(Icons.close, size: 18, color: AppColors.textMuted),
    );
    if (r.type == WagePartType.other) {
      return Row(
        children: [
          Expanded(
            flex: 3,
            child: TextField(
              controller: r.label,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'What for (e.g. tea, night work)', isDense: true),
              onChanged: (_) => onChanged(),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(flex: 2, child: _number(r.quantity, 'Amount', prefix: '₹ ')),
          remove,
        ],
      );
    }
    final paddy = r.type == WagePartType.paddy;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<int?>(
                key: ValueKey(('variety', r, r.varietyId)),
                initialValue: r.varietyId,
                isExpanded: true,
                decoration: InputDecoration(labelText: paddy ? 'Variety' : 'Variety (optional)', isDense: true),
                items: [
                  if (!paddy) const DropdownMenuItem(value: null, child: Text('Any variety')),
                  for (final v in controller.varieties)
                    DropdownMenuItem(value: v.id, child: Text(v.name, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (id) => onVariety(r, id),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              AppFormat.currency(r.toPart(controller).amount),
              style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: tabularNums),
            ),
            remove,
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _number(r.quantity, paddy ? 'Quintals' : 'Bori')),
            const SizedBox(width: 8),
            if (paddy) ...[Expanded(child: _number(r.kg, 'Kg / qtl')), const SizedBox(width: 8)],
            Expanded(child: _number(r.rate, paddy ? 'Rate ₹/kg' : '₹ per bori')),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final MapEntry(key: type, value: (title, add, icon)) in _groups.entries)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(12, 6, 4, 12),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 18, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700))),
                    TextButton.icon(
                      onPressed: () => onAdd(type),
                      icon: const Icon(Icons.add, size: 16),
                      label: Text(add),
                    ),
                  ],
                ),
                for (final r in rows.where((r) => r.type == type))
                  Padding(key: ObjectKey(r), padding: const EdgeInsets.only(top: 8), child: _line(r)),
              ],
            ),
          ),
      ],
    );
  }
}
