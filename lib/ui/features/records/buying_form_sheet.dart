import 'package:flutter/material.dart';

import '../../../domain/models/paddy_transaction.dart';
import '../../../domain/models/party.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../app_controller.dart';
import '../parties/party_dialogs.dart';
import '../parties/party_search_field.dart';
import '../stock/stock_dialogs.dart';
import 'confirm_entry_dialog.dart';

Future<void> showBuyingFormSheet(
  BuildContext context,
  AppController controller, {
  PaddyTransaction? existing,
  int? preselectedPartyId,
  int? preselectedVarietyId,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => _BuyingFormSheet(
      controller: controller,
      existing: existing,
      preselectedPartyId: preselectedPartyId,
      preselectedVarietyId: preselectedVarietyId,
    ),
  );
}

class _BuyingFormSheet extends StatefulWidget {
  const _BuyingFormSheet({required this.controller, this.existing, this.preselectedPartyId, this.preselectedVarietyId});

  final AppController controller;
  final PaddyTransaction? existing;
  final int? preselectedPartyId;
  final int? preselectedVarietyId;

  @override
  State<_BuyingFormSheet> createState() => _BuyingFormSheetState();
}

class _BuyingFormSheetState extends State<_BuyingFormSheet> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _slipCtrl;
  late final TextEditingController _bagsCtrl;
  late final TextEditingController _grossCtrl;
  late final TextEditingController _looseCtrl;
  late final TextEditingController _perBagCtrl;
  late final TextEditingController _dhaltaGCtrl;
  late final TextEditingController _boriGCtrl;
  late final TextEditingController _labourGCtrl;
  late final TextEditingController _moistureCtrl;
  late final TextEditingController _cutCtrl;
  late final TextEditingController _rateCtrl;
  late final TextEditingController _labourPctCtrl;
  late final TextEditingController _weighCtrl;
  late final TextEditingController _otherCtrl;
  late final TextEditingController _paidCtrl;
  late final TextEditingController _vehicleCtrl;
  late final TextEditingController _notesCtrl;

  late DateTime _date;
  int? _partyId;
  int? _varietyId;
  String _paymentMode = 'Cash';
  bool _rateIsPerQuintal = false;
  bool _saving = false;

  /// The weight per bag came from the variety and nobody typed over it.
  bool _perBagFromVariety = false;
  DateTime? _dueDate;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final ctrl = widget.controller;

    _date = e?.date ?? DateTime.now();
    _partyId = e?.partyId ?? widget.preselectedPartyId;
    _varietyId =
        e?.varietyId ?? widget.preselectedVarietyId ?? (ctrl.varieties.isNotEmpty ? ctrl.varieties.first.id : null);
    _paymentMode = e?.paymentMode ?? 'Cash';
    final s = ctrl.settings;
    _dueDate = e != null ? e.paymentDueDate : _date.add(Duration(days: s.defaultPaymentDays));

    // Per-bag cuts in grams. Old records saved only a total tare: spread it per bag.
    double boriKg;
    if (e == null) {
      boriKg = s.defaultBardanaKgPerBag;
    } else if (e.boriKgPerBag > 0 || e.bags <= 0) {
      boriKg = e.boriKgPerBag;
    } else {
      boriKg = e.tareWeightKg / e.bags;
    }
    final dhaltaKg = e?.dhaltaKgPerBag ?? s.defaultDhaltaKgPerBag;
    final labourKg = e?.labourKgPerBag ?? s.defaultLabourKgPerBag;
    _dhaltaGCtrl = TextEditingController(text: _grams(dhaltaKg));
    _boriGCtrl = TextEditingController(text: _grams(boriKg));
    _labourGCtrl = TextEditingController(text: _grams(labourKg));

    _slipCtrl = TextEditingController(text: e?.slipNumber ?? ctrl.nextSlipNumber(TransactionType.buying));
    _bagsCtrl = TextEditingController(text: e != null ? e.bags.toString() : '');
    _grossCtrl = TextEditingController(text: e != null ? _cleanNum(e.grossWeightKg) : '');
    _looseCtrl = TextEditingController(text: e != null && e.looseWeightKg > 0 ? _cleanNum3(e.looseWeightKg) : '');
    _perBagCtrl = TextEditingController(text: e != null && e.bags > 0 ? _cleanNum3(e.grossKgPerBag) : '');
    _moistureCtrl = TextEditingController(text: e?.moisturePercent != null ? _cleanNum(e!.moisturePercent!) : '');
    _cutCtrl = TextEditingController(
      text: e != null && e.moistureCutPercent > 0 ? _cleanNum(e.moistureCutPercent) : '',
    );
    _rateCtrl = TextEditingController(text: e != null ? _cleanNum(e.ratePerKg) : '');
    // Labour % of the farmer's amount. New slips take the default from settings;
    // old slips that saved only a rupee amount get it as a %.
    final double labourPct;
    if (e == null) {
      labourPct = s.buyingLabourPercent;
    } else if (e.labourPercent > 0) {
      labourPct = e.labourPercent;
    } else if (e.labourCharge > 0 && e.grainAmount > 0) {
      labourPct = e.labourCharge / e.grainAmount * 100;
    } else {
      labourPct = 0;
    }
    _labourPctCtrl = TextEditingController(text: labourPct > 0 ? _cleanNum3(labourPct) : '');
    _weighCtrl = TextEditingController(text: e != null && e.weighingCharge > 0 ? _cleanNum(e.weighingCharge) : '');
    _otherCtrl = TextEditingController(text: e != null && e.otherCharge > 0 ? _cleanNum(e.otherCharge) : '');
    _paidCtrl = TextEditingController(text: e != null && e.paidNowAmount > 0 ? _cleanNum(e.paidNowAmount) : '');
    _vehicleCtrl = TextEditingController(text: e?.vehicleNo ?? '');
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
    if (e == null) _fillPerBagFromVariety();
  }

  void _fillPerBagFromVariety() {
    final v = _varietyId == null ? null : widget.controller.varietyById(_varietyId!);
    if (v == null) return;
    _perBagCtrl.text = AppFormat.bagWeight(v.defaultBagWeightKg);
    _perBagFromVariety = true;
  }

  /// Another variety brings its own weight per bag, unless a weight was typed.
  void _setVariety(int? id) {
    _varietyId = id;
    if (_perBagFromVariety) {
      _fillPerBagFromVariety();
      _onBagsOrPerBagChanged('');
    } else {
      setState(() {});
    }
  }

  String _grams(double kg) => (kg * 1000).round().toString();

  String _cleanNum3(double val) {
    final s = val.toStringAsFixed(3);
    return s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;
  }

  String _cleanNum(double val) {
    if (val == val.roundToDouble()) return val.toStringAsFixed(0);
    return val.toStringAsFixed(2);
  }

  @override
  void dispose() {
    for (final c in [
      _slipCtrl,
      _bagsCtrl,
      _grossCtrl,
      _looseCtrl,
      _perBagCtrl,
      _dhaltaGCtrl,
      _boriGCtrl,
      _labourGCtrl,
      _moistureCtrl,
      _cutCtrl,
      _rateCtrl,
      _labourPctCtrl,
      _weighCtrl,
      _otherCtrl,
      _paidCtrl,
      _vehicleCtrl,
      _notesCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  int get _bags => AppFormat.parseInt(_bagsCtrl.text);
  double get _gross => AppFormat.parseDouble(_grossCtrl.text);
  double get _dhaltaKg => AppFormat.parseDouble(_dhaltaGCtrl.text) / 1000.0;
  double get _boriKg => AppFormat.parseDouble(_boriGCtrl.text) / 1000.0;
  double get _labourKg => AppFormat.parseDouble(_labourGCtrl.text) / 1000.0;
  double get _loose => AppFormat.parseDouble(_looseCtrl.text);

  /// Bori count: full bags + one for the loose lot.
  int get _boriCount => _bags + (_loose > 0 ? 1 : 0);

  /// Jute bori weight for all bags (not paddy).
  double get _tare => _boriCount * _boriKg;

  /// Real paddy weight that goes into godown stock: gross minus bori.
  double get _net => (_gross - _tare).clamp(0.0, double.infinity);

  /// Weight we pay the farmer for: gross minus dhalta, bori and labour per bag,
  /// and only bori + labour for the loose lot.
  double get _afterBagCuts => PaddyTransaction.payableAfterBagCuts(
    grossKg: _gross,
    bags: _bags,
    dhaltaKgPerBag: _dhaltaKg,
    boriKgPerBag: _boriKg,
    labourKgPerBag: _labourKg,
    looseKg: _loose,
  );
  double get _cutPct => AppFormat.parseDouble(_cutCtrl.text).clamp(0.0, 50.0);
  double get _payableWt => PaddyTransaction.payableAfterBagCuts(
    grossKg: _gross,
    bags: _bags,
    dhaltaKgPerBag: _dhaltaKg,
    boriKgPerBag: _boriKg,
    labourKgPerBag: _labourKg,
    looseKg: _loose,
    extraCutPercent: _cutPct,
  );
  double get _rateKg {
    final raw = AppFormat.parseDouble(_rateCtrl.text);
    return _rateIsPerQuintal ? raw / 100.0 : raw;
  }

  double get _grainAmt => _payableWt * _rateKg;
  double get _labourPct => AppFormat.parseDouble(_labourPctCtrl.text).clamp(0.0, 20.0);

  /// Labour taken from the farmer: % of the grain amount.
  double get _labour => _grainAmt * _labourPct / 100;
  double get _weigh => AppFormat.parseDouble(_weighCtrl.text);
  double get _other => AppFormat.parseDouble(_otherCtrl.text);
  double get _totalAmt => (_grainAmt - _labour - _weigh - _other).clamp(0.0, double.infinity);
  double get _paidNow => AppFormat.parseDouble(_paidCtrl.text);
  double get _dueAmt => (_totalAmt - _paidNow).clamp(0.0, double.infinity);

  /// Bags, per-bag or loose weight changed: total gross = bags x per bag + loose.
  void _onBagsOrPerBagChanged(String _) {
    final perBag = AppFormat.parseDouble(_perBagCtrl.text);
    if (_bags > 0 && perBag > 0) {
      _grossCtrl.text = _cleanNum3(_bags * perBag + _loose);
    } else if (_bags > 0 && _perBagCtrl.text.trim().isEmpty && _gross > _loose) {
      // Total was typed before the bags: keep it and show the average.
      _perBagCtrl.text = _cleanNum3((_gross - _loose) / _bags);
    }
    setState(() {});
  }

  /// Total gross typed directly: show the average weight of a full bag.
  void _onGrossChanged(String _) {
    if (_bags > 0 && _gross > _loose) {
      _perBagCtrl.text = _cleanNum3((_gross - _loose) / _bags);
      _perBagFromVariety = false;
    } else if (_perBagFromVariety && _gross > 0) {
      // A typed total must not be replaced by bags x standard weight later.
      _perBagCtrl.clear();
      _perBagFromVariety = false;
    }
    setState(() {});
  }

  void _onDateChanged(DateTime picked) {
    setState(() {
      final shift = picked.difference(_date);
      _date = picked;
      if (_dueDate != null) _dueDate = _dueDate!.add(shift);
    });
  }

  Future<void> _addParty(String name) async {
    final id = await showPartyFormDialog(
      context,
      widget.controller,
      initialType: PartyType.supplier,
      initialName: name,
      pickExisting: true,
    );
    if (id != null && mounted) setState(() => _partyId = id);
  }

  Future<void> _save() async {
    if (_partyId == null) {
      showAppSnackBar(context, 'Please add/select a farmer or supplier.', isError: true);
      return;
    }
    if (_varietyId == null) {
      showAppSnackBar(context, 'Please add/select a paddy variety.', isError: true);
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    if (_net <= 0) {
      showAppSnackBar(context, 'Net weight must be greater than 0 kg.', isError: true);
      return;
    }

    setState(() => _saving = true);
    try {
      final moistureRaw = _moistureCtrl.text.trim();
      final tx = PaddyTransaction(
        id: widget.existing?.id ?? 0,
        type: TransactionType.buying,
        slipNumber: _slipCtrl.text.trim().isEmpty
            ? widget.controller.nextSlipNumber(TransactionType.buying)
            : _slipCtrl.text.trim(),
        date: _date,
        partyId: _partyId!,
        varietyId: _varietyId!,
        bags: AppFormat.parseInt(_bagsCtrl.text),
        grossWeightKg: _gross,
        looseWeightKg: _loose,
        tareWeightKg: _tare,
        netWeightKg: _net,
        moisturePercent: moistureRaw.isEmpty ? null : AppFormat.parseDouble(moistureRaw),
        moistureCutPercent: _cutPct,
        dhaltaKgPerBag: _dhaltaKg,
        boriKgPerBag: _boriKg,
        labourKgPerBag: _labourKg,
        payableWeightKg: _payableWt,
        ratePerKg: _rateKg,
        grainAmount: _grainAmt,
        labourCharge: _labour,
        labourPercent: _labourPct,
        weighingCharge: _weigh,
        freightCharge: 0.0,
        otherCharge: _other,
        totalAmount: _totalAmt,
        paidNowAmount: _paidNow,
        paymentMode: _paymentMode,
        vehicleNo: _vehicleCtrl.text.trim().toUpperCase(),
        notes: _notesCtrl.text.trim(),
        paymentDueDate: _dueAmt > 0 ? _dueDate : null,
        createdAt: widget.existing?.createdAt ?? DateTime.now(),
      );
      if (!mounted || !await confirmEntry(context, widget.controller, tx)) return;
      await widget.controller.saveTransaction(tx);
      if (mounted) {
        Navigator.pop(context);
        showAppSnackBar(
          context,
          '${widget.existing == null ? "Saved" : "Updated"} ${tx.slipNumber} • ${AppFormat.kg(tx.netWeightKg)}',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _dueDatePicker() {
    final due = _dueDate;
    final days = due == null
        ? null
        : DateTime(due.year, due.month, due.day).difference(DateTime(_date.year, _date.month, _date.day)).inDays;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.event_available_outlined, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              due == null
                  ? 'Pay farmer by: not set'
                  : 'Pay farmer by: ${AppFormat.date(due)}${days != null ? '  ($days days)' : ''}',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
          TextButton(
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: due ?? _date.add(Duration(days: widget.controller.settings.defaultPaymentDays)),
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
                helpText: 'Promised payment date',
              );
              if (picked != null) {
                setState(() => _dueDate = picked);
              }
            },
            child: Text(due == null ? 'Set' : 'Change'),
          ),
          if (due != null)
            IconButton(
              tooltip: 'Remove due date',
              visualDensity: VisualDensity.compact,
              onPressed: () => setState(() => _dueDate = null),
              icon: const Icon(Icons.close, size: 18),
            ),
        ],
      ),
    );
  }

  Widget _gramField(TextEditingController c, String label) => TextFormField(
    controller: c,
    keyboardType: TextInputType.number,
    decoration: InputDecoration(labelText: label, suffixText: 'g', isDense: true),
    onChanged: (_) => setState(() {}),
  );

  @override
  Widget build(BuildContext context) {
    final parties = widget.controller.parties;
    final varieties = widget.controller.varieties;

    return Padding(
      padding: EdgeInsets.only(left: 18, right: 18, top: 16, bottom: MediaQuery.viewInsetsOf(context).bottom + 18),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.south_west_rounded, color: AppColors.primary, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.existing == null ? 'New Paddy Buying' : 'Edit Buying Entry',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _slipCtrl,
                      decoration: const InputDecoration(labelText: 'Slip No.'),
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
                      if (picked != null) _onDateChanged(picked);
                    },
                    icon: const Icon(Icons.calendar_today_outlined, size: 16),
                    label: Text(AppFormat.date(_date)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: PartySearchField(
                      parties: [
                        ...parties.where((p) => p.type != PartyType.buyer),
                        ...parties.where((p) => p.type == PartyType.buyer),
                      ],
                      selectedId: _partyId,
                      label: 'Farmer / Supplier *',
                      icon: Icons.person_outline,
                      addLabel: 'Add new farmer',
                      onChanged: (id) => setState(() => _partyId = id),
                      onAddNew: _addParty,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: 'Add new farmer/supplier',
                    onPressed: () => _addParty(''),
                    icon: const Icon(Icons.person_add_alt_1_outlined),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      isExpanded: true,
                      initialValue: varieties.any((v) => v.id == _varietyId) ? _varietyId : null,
                      decoration: const InputDecoration(
                        labelText: 'Paddy Variety *',
                        prefixIcon: Icon(Icons.grass_outlined),
                      ),
                      items: varieties
                          .map(
                            (v) => DropdownMenuItem(
                              value: v.id,
                              child: Text('${v.name} (${AppFormat.bagWeight(v.defaultBagWeightKg)} kg)', overflow: TextOverflow.ellipsis),
                            ),
                          )
                          .toList(),
                      onChanged: _setVariety,
                      validator: (v) => v == null ? 'Select variety' : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: 'Add new variety',
                    onPressed: () async {
                      final newId = await showVarietyFormDialog(context, widget.controller);
                      if (newId != null && mounted) {
                        _setVariety(newId);
                      }
                    },
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _bagsCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Bags (Bora) *'),
                      onChanged: _onBagsOrPerBagChanged,
                      validator: (v) => AppFormat.parseInt(v ?? '') <= 0 ? 'Required' : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _perBagCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Wt per Bag',
                        hintText: 'e.g. 40.2',
                        suffixText: 'kg',
                      ),
                      onChanged: (v) {
                        _perBagFromVariety = false;
                        _onBagsOrPerBagChanged(v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _looseCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Loose Wt', hintText: 'e.g. 12.5', suffixText: 'kg'),
                      onChanged: _onBagsOrPerBagChanged,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      controller: _grossCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Total Gross Wt (kg) *', suffixText: 'kg'),
                      onChanged: _onGrossChanged,
                      validator: (v) {
                        final g = AppFormat.parseDouble(v ?? '');
                        if (g <= 0) return 'Required';
                        if (_loose > 0 && g <= _loose) return 'Must be more than loose';
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.only(left: 12, top: 4),
                child: Text(
                  'Total = bags × wt per bag + loose. Loose: only bori + labour cut, no dhalta.',
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Cut per Bag (grams)',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: _gramField(_dhaltaGCtrl, 'Dhalta')),
                  const SizedBox(width: 8),
                  Expanded(child: _gramField(_boriGCtrl, 'Jute Bori')),
                  const SizedBox(width: 8),
                  Expanded(child: _gramField(_labourGCtrl, 'Labour')),
                ],
              ),
              const SizedBox(height: 10),
              _WeightBreakdown(
                bags: _bags,
                gross: _gross,
                dhaltaKg: _dhaltaKg,
                boriKg: _boriKg,
                labourKg: _labourKg,
                looseKg: _loose,
                afterCuts: _afterBagCuts,
                stockKg: _net,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _moistureCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Moisture %', suffixText: '%'),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _cutCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Weight Cut %', suffixText: '%'),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _rateCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: _rateIsPerQuintal ? 'Rate (₹/qtl) *' : 'Rate (₹/kg) *',
                        prefixText: '₹ ',
                      ),
                      onChanged: (_) => setState(() {}),
                      validator: (v) => AppFormat.parseDouble(v ?? '') <= 0 ? 'Enter rate' : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('/kg')),
                      ButtonSegment(value: true, label: Text('/qtl')),
                    ],
                    selected: {_rateIsPerQuintal},
                    onSelectionChanged: (s) {
                      final prevRateKg = _rateKg;
                      setState(() {
                        _rateIsPerQuintal = s.first;
                        if (prevRateKg > 0) {
                          _rateCtrl.text = _cleanNum(_rateIsPerQuintal ? prevRateKg * 100 : prevRateKg);
                        }
                      });
                    },
                  ),
                ],
              ),
              if (_rateKg > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 5, left: 4),
                  child: Text(
                    'Equivalent: ${AppFormat.rateKg(_rateKg)}  •  ${AppFormat.rateQtl(_rateKg)}',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontFeatures: tabularNums),
                  ),
                ),
              const SizedBox(height: 12),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text(
                  'Deductions & Optional Details',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                ),
                children: [
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _weighCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Weighing/Kanta', prefixText: '₹ '),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: _otherCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Other Cut', prefixText: '₹ '),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _vehicleCtrl,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Tractor / Vehicle No.',
                      prefixIcon: Icon(Icons.local_shipping_outlined),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _notesCtrl,
                    decoration: const InputDecoration(labelText: 'Notes', prefixIcon: Icon(Icons.notes_outlined)),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Grain Amount', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                        Text(
                          AppFormat.currency(_grainAmt, decimals: true),
                          style: const TextStyle(fontWeight: FontWeight.w600, fontFeatures: tabularNums),
                        ),
                      ],
                    ),
                    if (_cutPct > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Payable Wt (${_cutPct.toStringAsFixed(1)}% cut)',
                              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                            ),
                            Text(
                              AppFormat.kg(_payableWt),
                              style: const TextStyle(fontSize: 12, fontFeatures: tabularNums),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Expanded(
                          child: Text('− Labour cut', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                        ),
                        SizedBox(
                          width: 92,
                          child: TextFormField(
                            controller: _labourPctCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            textAlign: TextAlign.end,
                            decoration: const InputDecoration(
                              isDense: true,
                              suffixText: '%',
                              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 110,
                          child: Text(
                            '− ${AppFormat.currency(_labour, decimals: true)}',
                            textAlign: TextAlign.end,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppColors.negative,
                              fontFeatures: tabularNums,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_weigh > 0 || _other > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              '− Kanta / other cuts',
                              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                            ),
                            Text(
                              '− ${AppFormat.currency(_weigh + _other, decimals: true)}',
                              style: const TextStyle(color: AppColors.negative, fontFeatures: tabularNums),
                            ),
                          ],
                        ),
                      ),
                    const Divider(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Total Payable', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        Text(
                          AppFormat.currency(_totalAmt, decimals: true),
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                            fontFeatures: tabularNums,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _paidCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Paid Now (₹)', prefixText: '₹ '),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => setState(() => _paidCtrl.text = _cleanNum(_totalAmt)),
                    child: const Text('Full Paid'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: ['Cash', 'UPI', 'Bank', 'Credit'].map((m) {
                  return ChoiceChip(
                    label: Text(m),
                    selected: _paymentMode == m,
                    onSelected: (_) {
                      setState(() {
                        _paymentMode = m;
                        if (m == 'Credit') _paidCtrl.clear();
                      });
                    },
                  );
                }).toList(),
              ),
              if (_totalAmt > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Balance Remaining (To Pay): ${AppFormat.currency(_dueAmt, decimals: true)}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _dueAmt > 0 ? AppColors.negative : AppColors.positive,
                      fontFeatures: tabularNums,
                    ),
                  ),
                ),
              if (_dueAmt > 0) ...[const SizedBox(height: 10), _dueDatePicker()],
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.check_rounded),
                label: Text(
                  _saving ? 'Saving...' : (widget.existing == null ? 'Save Buying Record' : 'Update Buying Record'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Live breakdown: gross − dhalta − bori − labour = weight paid to farmer.
class _WeightBreakdown extends StatelessWidget {
  const _WeightBreakdown({
    required this.bags,
    required this.gross,
    required this.dhaltaKg,
    required this.boriKg,
    required this.labourKg,
    required this.looseKg,
    required this.afterCuts,
    required this.stockKg,
  });

  final int bags;
  final double gross;
  final double dhaltaKg;
  final double boriKg;
  final double labourKg;
  final double looseKg;
  final double afterCuts;
  final double stockKg;

  String _g(double kg) => '${(kg * 1000).round()}g';

  @override
  Widget build(BuildContext context) {
    const muted = TextStyle(fontSize: 12.5, color: AppColors.textSecondary);
    const num = TextStyle(fontSize: 12.5, fontFeatures: tabularNums);
    Widget row(String label, String value, {TextStyle? style}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(child: Text(label, style: muted)),
          Text(value, style: style ?? num),
        ],
      ),
    );
    final hasLoose = looseKg > 0;
    final boriCount = bags + (hasLoose ? 1 : 0);
    final countText = hasLoose ? '($bags + 1 loose)' : '$bags';
    // Payable of one full bag = its gross - all three cuts.
    final bagsGross = gross - looseKg;
    final perBag = bags > 0 ? (bagsGross - bags * (dhaltaKg + boriKg + labourKg)) / bags : 0.0;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(10)),
      child: Column(
        children: [
          if (hasLoose) ...[
            row('Bags weight ($bags bags)', AppFormat.kg(bagsGross)),
            row('+ Loose weight', AppFormat.kg(looseKg)),
          ],
          row('Gross weight', AppFormat.kg(gross)),
          if (dhaltaKg > 0) row('− Dhalta (${_g(dhaltaKg)} × $bags, not on loose)', AppFormat.kg(bags * dhaltaKg)),
          if (boriKg > 0) row('− Jute bori (${_g(boriKg)} × $countText)', AppFormat.kg(boriCount * boriKg)),
          if (labourKg > 0) row('− Labour (${_g(labourKg)} × $countText)', AppFormat.kg(boriCount * labourKg)),
          const Divider(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Farmer Payable Wt',
                style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.primaryDark),
              ),
              Text(
                '${AppFormat.kg(afterCuts)}  (${AppFormat.qtl(afterCuts)})',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryDark,
                  fontFeatures: tabularNums,
                ),
              ),
            ],
          ),
          if (bags > 0) row(hasLoose ? 'Per full bag' : 'Per bag', '${perBag.toStringAsFixed(3)} kg'),
          row('Paddy into godown stock (gross − bori)', AppFormat.kg(stockKg)),
        ],
      ),
    );
  }
}
