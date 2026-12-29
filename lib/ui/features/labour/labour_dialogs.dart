import 'package:flutter/material.dart';

import '../../../domain/models/labour.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../../domain/models/wage_part.dart';
import '../app_controller.dart';
import 'wage_parts_editor.dart';

String _clean(double v, {int digits = 2}) {
  if (v == v.roundToDouble()) return v.toStringAsFixed(0);
  return v.toStringAsFixed(digits).replaceFirst(RegExp(r'0+$'), '');
}

Future<void> _sheet(BuildContext context, Widget child) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => child,
    );

Widget _sheetHeader(BuildContext context, IconData icon, String title) => Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: AppColors.amberLight, borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: AppColors.amber, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
        IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
      ],
    );

// ---------------------------------------------------------------------------
// Add / edit labourer
// ---------------------------------------------------------------------------

Future<void> showLabourerFormSheet(BuildContext context, AppController controller, {Labourer? existing}) =>
    _sheet(context, _LabourerForm(controller: controller, existing: existing));

class _LabourerForm extends StatefulWidget {
  const _LabourerForm({required this.controller, this.existing});
  final AppController controller;
  final Labourer? existing;

  @override
  State<_LabourerForm> createState() => _LabourerFormState();
}

class _LabourerFormState extends State<_LabourerForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _phone = TextEditingController(text: widget.existing?.phone ?? '');
  late final _village = TextEditingController(text: widget.existing?.village ?? '');
  late final _opening = TextEditingController(
    text: (widget.existing?.openingDue ?? 0) != 0 ? _clean(widget.existing!.openingDue) : '',
  );
  late final _notes = TextEditingController(text: widget.existing?.notes ?? '');

  @override
  void dispose() {
    for (final c in [_name, _phone, _village, _opening, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final e = widget.existing;
    final l = Labourer(
      id: e?.id ?? 0,
      name: _name.text.trim(),
      phone: _phone.text.trim(),
      village: _village.text.trim(),
      openingDue: AppFormat.parseDouble(_opening.text),
      notes: _notes.text.trim(),
      isActive: e?.isActive ?? true,
      createdAt: e?.createdAt ?? DateTime.now(),
    );
    await widget.controller.saveLabourer(l);
    if (mounted) {
      Navigator.pop(context);
      showAppSnackBar(context, '${e == null ? 'Added' : 'Updated'} ${l.name}');
    }
  }

  Future<void> _delete() async {
    final e = widget.existing!;
    final ok = await showConfirmDialog(
      context,
      title: 'Delete ${e.name}?',
      message: 'Only labourers with no wage or payment entries can be deleted.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok) return;
    final deleted = await widget.controller.deleteLabourer(e.id);
    if (!mounted) return;
    if (deleted) {
      Navigator.pop(context);
      showAppSnackBar(context, 'Deleted ${e.name}');
    } else {
      showAppSnackBar(context, '${e.name} has wage/payment entries and cannot be deleted.', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 16, 18, MediaQuery.viewInsetsOf(context).bottom + 18),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _sheetHeader(context, Icons.engineering_outlined,
                  widget.existing == null ? 'Add Labourer' : 'Edit Labourer'),
              const SizedBox(height: 12),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Name (person or labour gang) *',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Enter a name' : null,
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(labelText: 'Mobile No.', prefixIcon: Icon(Icons.phone_outlined)),
                      validator: AppFormat.mobileError,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _village,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Village', prefixIcon: Icon(Icons.location_on_outlined)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _opening,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Old wages still to pay (opening)',
                  prefixText: '₹ ',
                  helperText: 'Leave empty if nothing is pending',
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _notes,
                decoration: const InputDecoration(labelText: 'Notes', prefixIcon: Icon(Icons.notes_outlined)),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  if (widget.existing != null) ...[
                    OutlinedButton.icon(
                      onPressed: _delete,
                      icon: const Icon(Icons.delete_outline, color: AppColors.negative),
                      label: const Text('Delete', style: TextStyle(color: AppColors.negative)),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _save,
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('Save Labourer'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Daily wage: paddy by variety + loading per bori + other amounts
// ---------------------------------------------------------------------------

Future<void> showDailyWageSheet(
  BuildContext context,
  AppController controller, {
  DateTime? date,
  int? preselectedLabourerId,
}) =>
    _sheet(
      context,
      _DailyWageForm(controller: controller, initialDate: date, preselectedLabourerId: preselectedLabourerId),
    );

class _DailyWageForm extends StatefulWidget {
  const _DailyWageForm({required this.controller, this.initialDate, this.preselectedLabourerId});
  final AppController controller;
  final DateTime? initialDate;
  final int? preselectedLabourerId;

  @override
  State<_DailyWageForm> createState() => _DailyWageFormState();
}

class _DailyWageFormState extends State<_DailyWageForm> {
  final List<WageRow> _rows = [];

  /// Lines taken off the form; their boxes are cleaned up with it.
  final List<WageRow> _removed = [];

  /// Something was typed, so a new date must not replace it.
  bool _touched = false;
  final _notes = TextEditingController();
  late DateTime _date;
  final Set<int> _selected = {};
  bool _paidNow = true;
  String _mode = 'Cash';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _date = widget.initialDate ?? DateTime(now.year, now.month, now.day);
    final active = widget.controller.labourers.where((l) => l.isActive).toList();
    if (widget.preselectedLabourerId != null) {
      _selected.add(widget.preselectedLabourerId!);
    } else if (active.length == 1) {
      _selected.add(active.first.id);
    }
    _fillFromDay();
  }

  @override
  void dispose() {
    for (final r in [..._rows, ..._removed]) {
      r.dispose();
    }
    _notes.dispose();
    super.dispose();
  }

  List<WagePart> get _parts =>
      _rows.map((r) => r.toPart(widget.controller)).where((p) => p.amount > 0).toList();
  double get _total => _parts.fold(0, (sum, p) => sum + p.amount);

  /// Wages already saved for this date, so a day is not entered twice.
  double get _alreadySaved => widget.controller.labourWages
      .where((w) => DateUtils.isSameDay(w.date, _date))
      .fold(0, (sum, w) => sum + w.amount);

  /// The last saved line of this kind for the variety (newest wage first).
  WagePart? _last(WagePartType type, int? varietyId) {
    for (final w in widget.controller.labourWages) {
      for (final p in w.parts) {
        if (p.type == type && p.varietyId == varietyId) return p;
      }
    }
    return null;
  }

  double _kgFor(int? varietyId) =>
      _last(WagePartType.paddy, varietyId)?.kgPerQuintal ?? widget.controller.settings.labourKgPerQuintal;

  double _boriRateFor(int? varietyId) => _last(WagePartType.loading, varietyId)?.rate ?? 0;

  WageRow _newRow(WagePartType type, [WagePart? slip]) => WageRow(
    type,
    varietyId: slip?.varietyId,
    quantity: slip?.quantity ?? 0,
    kg: type == WagePartType.paddy ? _kgFor(slip?.varietyId) : 0,
    rate: type == WagePartType.loading ? _boriRateFor(slip?.varietyId) : slip?.rate ?? 0,
  );

  /// Lines from that day's slips, and one empty line for each missing kind.
  void _fillFromDay() {
    if (_touched) return;
    _removed.addAll(_rows);
    _rows.clear();
    final slips = WagePart.fromSlips(_date, widget.controller.transactions);
    for (final type in WagePartType.values) {
      final found = slips.where((p) => p.type == type);
      _rows.addAll(found.isEmpty ? [_newRow(type)] : found.map((p) => _newRow(type, p)));
    }
  }

  void _setVariety(WageRow r, int? id) => setState(() {
    _touched = true;
    final sameKg = AppFormat.parseDouble(r.kg.text) == _kgFor(r.varietyId);
    r.varietyId = id;
    if (r.type == WagePartType.paddy && sameKg) r.kg.text = AppFormat.bagWeight(_kgFor(id));
    if (r.type == WagePartType.loading && r.rate.text.trim().isEmpty && _boriRateFor(id) > 0) {
      r.rate.text = AppFormat.bagWeight(_boriRateFor(id));
    }
  });

  Future<void> _save() async {
    if (_selected.isEmpty) {
      showAppSnackBar(context, 'Select at least one labourer.', isError: true);
      return;
    }
    for (final r in _rows) {
      if (r.problem != null) {
        showAppSnackBar(context, r.problem!, isError: true);
        return;
      }
    }
    final parts = _parts;
    final total = _total;
    if (total <= 0) {
      showAppSnackBar(context, 'Enter paddy, loading or another amount.', isError: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final n = _selected.length;
      final now = DateTime.now();
      final when = DateTime(_date.year, _date.month, _date.day, now.hour, now.minute);
      final note = [
        _notes.text.trim(),
        if (n > 1) 'Split among $n',
      ].where((s) => s.isNotEmpty).join(' • ');
      final wages = [
        for (final id in _selected)
          LabourWage.share(
            parts: parts,
            among: n,
            labourerId: id,
            date: when,
            notes: note,
            createdAt: now,
          ),
      ];
      await widget.controller.saveLabourWages(wages);
      if (_paidNow) {
        for (final id in _selected) {
          await widget.controller.saveLabourPayment(LabourPayment(
            id: 0,
            labourerId: id,
            date: when,
            amount: total / n,
            mode: _mode,
            notes: 'Daily wage paid',
            createdAt: now,
          ));
        }
      }
      if (mounted) {
        Navigator.pop(context);
        showAppSnackBar(
          context,
          'Wage ${AppFormat.currency(total)} saved for ${AppFormat.date(_date)}${_paidNow ? ' (paid)' : ''}',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final labourers = widget.controller.labourers.where((l) => l.isActive || _selected.contains(l.id)).toList();
    final hasSlips = WagePart.fromSlips(_date, widget.controller.transactions).isNotEmpty;
    final parts = _parts;
    final n = _selected.length;
    const muted = TextStyle(fontSize: 12.5, color: AppColors.textSecondary);

    return Padding(
      padding: EdgeInsets.fromLTRB(18, 16, 18, MediaQuery.viewInsetsOf(context).bottom + 18),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            _sheetHeader(context, Icons.payments_outlined, 'Daily Labour Wage'),
            const SizedBox(height: 10),
            Row(
              children: [
                const Text('Work date', style: TextStyle(fontWeight: FontWeight.w600)),
                const Spacer(),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) {
                      setState(() {
                        _date = picked;
                        _fillFromDay();
                      });
                    }
                  },
                  icon: const Icon(Icons.calendar_today_outlined, size: 16),
                  label: Text(AppFormat.date(_date)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              hasSlips
                  ? 'Filled from this day\'s slips. You can change anything.'
                  : 'No slips on this date. Fill only the lines you need.',
              style: muted,
            ),
            if (_alreadySaved > 0)
              Text(
                '${AppFormat.currency(_alreadySaved)} wage is already saved for this date. This one is added to it.',
                style: const TextStyle(fontSize: 12.5, color: AppColors.negative, fontWeight: FontWeight.w600),
              ),
            const SizedBox(height: 10),
            WagePartsEditor(
              controller: widget.controller,
              rows: _rows,
              onChanged: () => setState(() => _touched = true),
              onVariety: _setVariety,
              onAdd: (type) => setState(() {
                _touched = true;
                _rows.add(_newRow(type));
              }),
              onRemove: (r) => setState(() {
                _touched = true;
                _rows.remove(r);
                _removed.add(r);
              }),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Text('Labourers', style: TextStyle(fontWeight: FontWeight.w700)),
                const Spacer(),
                TextButton.icon(
                  onPressed: () async {
                    await showLabourerFormSheet(context, widget.controller);
                    if (mounted) setState(() {});
                  },
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('New'),
                ),
              ],
            ),
            if (labourers.isEmpty)
              const Text('Add a labourer first (a person or a labour gang).', style: muted)
            else
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final l in labourers)
                    FilterChip(
                      label: Text(l.name),
                      selected: _selected.contains(l.id),
                      onSelected: (v) => setState(() => v ? _selected.add(l.id) : _selected.remove(l.id)),
                    ),
                ],
              ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.amberLight, borderRadius: BorderRadius.circular(12)),
              child: Column(
                children: [
                  for (final p in parts)
                    Align(alignment: Alignment.centerLeft, child: Text(describeWagePart(p), style: muted)),
                  if (parts.isNotEmpty) const Divider(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text('Total Labour Wage', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      ),
                      Text(
                        AppFormat.currency(_total, decimals: true),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 19,
                          color: AppColors.amber,
                          fontFeatures: tabularNums,
                        ),
                      ),
                    ],
                  ),
                  if (n > 1)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(child: Text('Each of $n labourers', style: muted)),
                          Text(AppFormat.currency(_total / n, decimals: true),
                              style: const TextStyle(fontWeight: FontWeight.w700, fontFeatures: tabularNums)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _paidNow,
              onChanged: (v) => setState(() => _paidNow = v),
              title: const Text('Paid today', style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(_paidNow ? 'Wage and payment are both recorded' : 'Wage is added to the labour due'),
            ),
            if (_paidNow)
              Wrap(
                spacing: 8,
                children: [
                  for (final m in const ['Cash', 'UPI', 'Bank'])
                    ChoiceChip(label: Text(m), selected: _mode == m, onSelected: (_) => setState(() => _mode = m)),
                ],
              ),
            const SizedBox(height: 8),
            TextField(
              controller: _notes,
              decoration: const InputDecoration(labelText: 'Notes', prefixIcon: Icon(Icons.notes_outlined)),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.check_rounded),
              label: Text(_saving ? 'Saving...' : 'Save Daily Wage'),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Pay labour (settle pending wages or give advance)
// ---------------------------------------------------------------------------

Future<void> showLabourPaymentSheet(BuildContext context, AppController controller, {int? labourerId}) =>
    _sheet(context, _LabourPaymentForm(controller: controller, labourerId: labourerId));

class _LabourPaymentForm extends StatefulWidget {
  const _LabourPaymentForm({required this.controller, this.labourerId});
  final AppController controller;
  final int? labourerId;

  @override
  State<_LabourPaymentForm> createState() => _LabourPaymentFormState();
}

class _LabourPaymentFormState extends State<_LabourPaymentForm> {
  final _amount = TextEditingController();
  final _notes = TextEditingController();
  int? _labourerId;
  DateTime _date = DateTime.now();
  String _mode = 'Cash';

  @override
  void initState() {
    super.initState();
    _labourerId = widget.labourerId ??
        (widget.controller.labourers.isNotEmpty ? widget.controller.labourers.first.id : null);
    _fillDue();
  }

  void _fillDue() {
    final due = _labourerId == null ? 0.0 : (widget.controller.summaryForLabourer(_labourerId!)?.due ?? 0.0);
    _amount.text = due > 0 ? due.toStringAsFixed(0) : '';
  }

  @override
  void dispose() {
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amt = AppFormat.parseDouble(_amount.text);
    if (_labourerId == null || amt <= 0) {
      showAppSnackBar(context, 'Select a labourer and enter an amount.', isError: true);
      return;
    }
    await widget.controller.saveLabourPayment(LabourPayment(
      id: 0,
      labourerId: _labourerId!,
      date: _date,
      amount: amt,
      mode: _mode,
      notes: _notes.text.trim(),
      createdAt: DateTime.now(),
    ));
    if (mounted) {
      Navigator.pop(context);
      showAppSnackBar(context, 'Paid ${AppFormat.currency(amt)} to ${widget.controller.labourerName(_labourerId!)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final labourers = widget.controller.labourers;
    final due = _labourerId == null ? 0.0 : (widget.controller.summaryForLabourer(_labourerId!)?.due ?? 0.0);
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 16, 18, MediaQuery.viewInsetsOf(context).bottom + 18),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            _sheetHeader(context, Icons.currency_rupee, 'Pay Labour'),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _labourerId,
              decoration: const InputDecoration(labelText: 'Labourer', prefixIcon: Icon(Icons.engineering_outlined)),
              items: [for (final l in labourers) DropdownMenuItem(value: l.id, child: Text(l.name))],
              onChanged: (v) => setState(() {
                _labourerId = v;
                _fillDue();
              }),
            ),
            const SizedBox(height: 6),
            Text(
              due > 0.5
                  ? 'Pending wages: ${AppFormat.currency(due)}'
                  : due < -0.5
                      ? 'Advance already given: ${AppFormat.currency(due.abs())}'
                      : 'No pending wages',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: due > 0.5 ? AppColors.negative : AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Amount', prefixText: '₹ '),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) setState(() => _date = picked);
                  },
                  icon: const Icon(Icons.calendar_today_outlined, size: 16),
                  label: Text(AppFormat.date(_date)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                for (final m in const ['Cash', 'UPI', 'Bank'])
                  ChoiceChip(label: Text(m), selected: _mode == m, onSelected: (_) => setState(() => _mode = m)),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _notes,
              decoration: const InputDecoration(labelText: 'Notes (e.g. advance)', prefixIcon: Icon(Icons.notes_outlined)),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.check_rounded),
              label: const Text('Save Payment'),
            ),
          ],
        ),
      ),
    );
  }
}
