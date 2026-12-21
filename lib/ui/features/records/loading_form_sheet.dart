import 'package:flutter/material.dart';

import '../../../domain/models/paddy_transaction.dart';
import '../../../domain/models/party.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../app_controller.dart';
import '../parties/party_dialogs.dart';
import '../stock/stock_dialogs.dart';

Future<void> showLoadingFormSheet(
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
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => _LoadingFormSheet(
      controller: controller,
      existing: existing,
      preselectedPartyId: preselectedPartyId,
      preselectedVarietyId: preselectedVarietyId,
    ),
  );
}

class _LoadingFormSheet extends StatefulWidget {
  const _LoadingFormSheet({
    required this.controller,
    this.existing,
    this.preselectedPartyId,
    this.preselectedVarietyId,
  });

  final AppController controller;
  final PaddyTransaction? existing;
  final int? preselectedPartyId;
  final int? preselectedVarietyId;

  @override
  State<_LoadingFormSheet> createState() => _LoadingFormSheetState();
}

class _LoadingFormSheetState extends State<_LoadingFormSheet> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _slipCtrl;
  late final TextEditingController _bagsCtrl;
  late final TextEditingController _grossCtrl;
  late final TextEditingController _tareCtrl;
  late final TextEditingController _rateCtrl;
  late final TextEditingController _freightCtrl;
  late final TextEditingController _labourCtrl;
  late final TextEditingController _otherCtrl;
  late final TextEditingController _receivedCtrl;
  late final TextEditingController _vehicleCtrl;
  late final TextEditingController _driverCtrl;
  late final TextEditingController _driverPhoneCtrl;
  late final TextEditingController _destCtrl;
  late final TextEditingController _notesCtrl;

  late DateTime _date;
  int? _partyId;
  int? _varietyId;
  String _paymentMode = 'Bank';
  bool _rateIsPerQuintal = false;
  bool _tareEditedManually = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final ctrl = widget.controller;

    _date = e?.date ?? DateTime.now();
    _partyId = e?.partyId ?? widget.preselectedPartyId;
    if (_partyId == null && ctrl.parties.isNotEmpty) {
      final buyers = ctrl.parties.where((p) => p.type != PartyType.supplier).toList();
      _partyId = (buyers.isNotEmpty ? buyers.first : ctrl.parties.first).id;
    }
    _varietyId = e?.varietyId ?? widget.preselectedVarietyId ?? (ctrl.varieties.isNotEmpty ? ctrl.varieties.first.id : null);
    _paymentMode = e?.paymentMode ?? 'Bank';
    _tareEditedManually = e != null;

    _slipCtrl = TextEditingController(text: e?.slipNumber ?? ctrl.nextSlipNumber(TransactionType.loading));
    _bagsCtrl = TextEditingController(text: e != null ? e.bags.toString() : '');
    _grossCtrl = TextEditingController(text: e != null ? _cleanNum(e.grossWeightKg) : '');
    _tareCtrl = TextEditingController(text: e != null ? _cleanNum(e.tareWeightKg) : '');
    _rateCtrl = TextEditingController(text: e != null ? _cleanNum(e.ratePerKg) : '');
    _freightCtrl = TextEditingController(text: e != null && e.freightCharge > 0 ? _cleanNum(e.freightCharge) : '');
    _labourCtrl = TextEditingController(text: e != null && e.labourCharge > 0 ? _cleanNum(e.labourCharge) : '');
    _otherCtrl = TextEditingController(text: e != null && e.otherCharge > 0 ? _cleanNum(e.otherCharge) : '');
    _receivedCtrl = TextEditingController(text: e != null && e.paidNowAmount > 0 ? _cleanNum(e.paidNowAmount) : '');
    _vehicleCtrl = TextEditingController(text: e?.vehicleNo ?? '');
    _driverCtrl = TextEditingController(text: e?.driverName ?? '');
    _driverPhoneCtrl = TextEditingController(text: e?.driverPhone ?? '');
    _destCtrl = TextEditingController(text: e?.destination ?? '');
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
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
      _tareCtrl,
      _rateCtrl,
      _freightCtrl,
      _labourCtrl,
      _otherCtrl,
      _receivedCtrl,
      _vehicleCtrl,
      _driverCtrl,
      _driverPhoneCtrl,
      _destCtrl,
      _notesCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  double get _gross => AppFormat.parseDouble(_grossCtrl.text);
  double get _tare => AppFormat.parseDouble(_tareCtrl.text);
  double get _net => (_gross - _tare).clamp(0.0, double.infinity);
  double get _rateKg {
    final raw = AppFormat.parseDouble(_rateCtrl.text);
    return _rateIsPerQuintal ? raw / 100.0 : raw;
  }

  double get _grainAmt => _net * _rateKg;
  double get _freight => AppFormat.parseDouble(_freightCtrl.text);
  double get _labour => AppFormat.parseDouble(_labourCtrl.text);
  double get _other => AppFormat.parseDouble(_otherCtrl.text);
  double get _totalAmt => _grainAmt + _freight + _labour + _other;
  double get _receivedNow => AppFormat.parseDouble(_receivedCtrl.text);
  double get _dueAmt => (_totalAmt - _receivedNow).clamp(0.0, double.infinity);

  double get _availableForVariety {
    if (_varietyId == null) return 0.0;
    final stock = widget.controller.stockForVariety(_varietyId!);
    var avail = stock?.availableKg ?? 0.0;
    final e = widget.existing;
    if (e != null && e.type == TransactionType.loading && e.varietyId == _varietyId) {
      avail += e.netWeightKg;
    }
    return avail;
  }

  double get _avgCostKg {
    if (_varietyId == null) return 0.0;
    return widget.controller.stockForVariety(_varietyId!)?.avgBuyingRatePerKg ?? 0.0;
  }

  void _onBagsChanged(String val) {
    final bags = AppFormat.parseInt(val);
    if (!_tareEditedManually && bags > 0) {
      final bardana = widget.controller.settings.defaultBardanaKgPerBag;
      _tareCtrl.text = _cleanNum(bags * bardana);
    }
    setState(() {});
  }

  void _autoFillGrossFromBags() {
    final bags = AppFormat.parseInt(_bagsCtrl.text);
    final v = _varietyId != null ? widget.controller.varietyById(_varietyId!) : null;
    if (bags <= 0 || v == null) return;
    final tare = bags * widget.controller.settings.defaultBardanaKgPerBag;
    final gross = (bags * v.defaultBagWeightKg) + tare;
    setState(() {
      _grossCtrl.text = _cleanNum(gross);
      if (!_tareEditedManually) _tareCtrl.text = _cleanNum(tare);
    });
  }

  Future<void> _save() async {
    if (_partyId == null) {
      showAppSnackBar(context, 'Please add/select a buyer or rice mill.', isError: true);
      return;
    }
    if (_varietyId == null) {
      showAppSnackBar(context, 'Please select a paddy variety.', isError: true);
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    if (_net <= 0) {
      showAppSnackBar(context, 'Net weight must be greater than 0 kg.', isError: true);
      return;
    }

    if (_net > _availableForVariety + 0.01) {
      final ok = await showConfirmDialog(
        context,
        title: 'Stock Shortage Warning',
        message:
            'You are loading ${AppFormat.kg(_net)} but available stock is only ${AppFormat.kg(_availableForVariety)}. Save anyway?',
        confirmLabel: 'Save Anyway',
      );
      if (!ok) return;
    }

    setState(() => _saving = true);
    try {
      final tx = PaddyTransaction(
        id: widget.existing?.id ?? 0,
        type: TransactionType.loading,
        slipNumber: _slipCtrl.text.trim().isEmpty
            ? widget.controller.nextSlipNumber(TransactionType.loading)
            : _slipCtrl.text.trim(),
        date: _date,
        partyId: _partyId!,
        varietyId: _varietyId!,
        bags: AppFormat.parseInt(_bagsCtrl.text),
        grossWeightKg: _gross,
        tareWeightKg: _tare,
        netWeightKg: _net,
        payableWeightKg: _net,
        ratePerKg: _rateKg,
        grainAmount: _grainAmt,
        labourCharge: _labour,
        weighingCharge: 0.0,
        freightCharge: _freight,
        otherCharge: _other,
        totalAmount: _totalAmt,
        paidNowAmount: _receivedNow,
        paymentMode: _paymentMode,
        vehicleNo: _vehicleCtrl.text.trim().toUpperCase(),
        driverName: _driverCtrl.text.trim(),
        driverPhone: _driverPhoneCtrl.text.trim(),
        destination: _destCtrl.text.trim(),
        notes: _notesCtrl.text.trim(),
        createdAt: widget.existing?.createdAt ?? DateTime.now(),
      );
      await widget.controller.saveTransaction(tx);
      if (mounted) {
        Navigator.pop(context);
        showAppSnackBar(
          context,
          '${widget.existing == null ? "Saved" : "Updated"} ${tx.slipNumber} • ${AppFormat.kg(tx.netWeightKg)} loaded',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final parties = widget.controller.parties;
    final varieties = widget.controller.varieties;
    final avail = _availableForVariety;
    final estMargin = (_avgCostKg > 0 && _rateKg > 0) ? (_rateKg - _avgCostKg) * _net : null;

    return Padding(
      padding: EdgeInsets.only(
        left: 18,
        right: 18,
        top: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 18,
      ),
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
                    decoration: BoxDecoration(
                      color: AppColors.loadingLight,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.north_east_rounded, color: AppColors.loading, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.existing == null ? 'New Loading / Dispatch' : 'Edit Loading Challan',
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
                      decoration: const InputDecoration(labelText: 'Challan No.'),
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
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: parties.any((p) => p.id == _partyId) ? _partyId : null,
                      decoration: const InputDecoration(
                        labelText: 'Buyer / Rice Mill *',
                        prefixIcon: Icon(Icons.factory_outlined),
                      ),
                      items: parties
                          .map((p) => DropdownMenuItem(value: p.id, child: Text(p.name, overflow: TextOverflow.ellipsis)))
                          .toList(),
                      onChanged: (v) => setState(() => _partyId = v),
                      validator: (v) => v == null ? 'Select buyer' : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: 'Add new buyer/mill',
                    onPressed: () async {
                      final newId = await showPartyFormDialog(
                        context,
                        widget.controller,
                        initialType: PartyType.buyer,
                      );
                      if (newId != null && mounted) {
                        setState(() => _partyId = newId);
                      }
                    },
                    icon: const Icon(Icons.person_add_alt_1_outlined),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: varieties.any((v) => v.id == _varietyId) ? _varietyId : null,
                      decoration: const InputDecoration(
                        labelText: 'Paddy Variety *',
                        prefixIcon: Icon(Icons.grass_outlined),
                      ),
                      items: varieties
                          .map((v) => DropdownMenuItem(value: v.id, child: Text(v.name)))
                          .toList(),
                      onChanged: (v) => setState(() => _varietyId = v),
                      validator: (v) => v == null ? 'Select variety' : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: 'Add new variety',
                    onPressed: () async {
                      final newId = await showVarietyFormDialog(context, widget.controller);
                      if (newId != null && mounted) setState(() => _varietyId = newId);
                    },
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              if (_varietyId != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6, left: 4),
                  child: Text(
                    'In Stock: ${AppFormat.kg(avail)} (${AppFormat.qtl(avail)})${_avgCostKg > 0 ? "  •  Avg Cost: ${AppFormat.rateKg(_avgCostKg)}" : ""}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: avail > 0 ? AppColors.loading : AppColors.negative,
                      fontFeatures: tabularNums,
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _bagsCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Bags (Bora) *'),
                      onChanged: _onBagsChanged,
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: _autoFillGrossFromBags,
                    icon: const Icon(Icons.auto_fix_high_outlined, size: 16),
                    label: const Text('Est. Wt'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _grossCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Gross Wt (kg) *', suffixText: 'kg'),
                      onChanged: (_) => setState(() {}),
                      validator: (v) => AppFormat.parseDouble(v ?? '') <= 0 ? 'Required' : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _tareCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Tare/Bardana (kg)', suffixText: 'kg'),
                      onChanged: (_) {
                        _tareEditedManually = true;
                        setState(() {});
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.loadingLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Net Dispatch Wt', style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.loading)),
                    Text(
                      '${AppFormat.kg(_net)}  (${AppFormat.qtl(_net)})',
                      style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.loading, fontFeatures: tabularNums),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _rateCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: _rateIsPerQuintal ? 'Selling Rate (₹/qtl) *' : 'Selling Rate (₹/kg) *',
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
              if (estMargin != null && _net > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 5, left: 4),
                  child: Text(
                    'Est. Margin: ${estMargin >= 0 ? "+" : ""}${AppFormat.currency(estMargin)} (${(_rateKg - _avgCostKg) >= 0 ? "+" : ""}₹${(_rateKg - _avgCostKg).toStringAsFixed(2)}/kg)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: estMargin >= 0 ? AppColors.positive : AppColors.negative,
                      fontFeatures: tabularNums,
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text(
                  'Truck, Freight & Dispatch Details',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                ),
                children: [
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _freightCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Freight / Truck', prefixText: '₹ '),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: _labourCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Loading Labour', prefixText: '₹ '),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: _otherCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Other', prefixText: '₹ '),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _vehicleCtrl,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(labelText: 'Truck No.'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _destCtrl,
                          decoration: const InputDecoration(labelText: 'Destination'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _driverCtrl,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(labelText: 'Driver Name'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _driverPhoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(labelText: 'Driver Phone'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _notesCtrl,
                    decoration: const InputDecoration(labelText: 'Notes'),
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
                        const Text('Grain Value', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                        Text(AppFormat.currency(_grainAmt, decimals: true),
                            style: const TextStyle(fontWeight: FontWeight.w600, fontFeatures: tabularNums)),
                      ],
                    ),
                    const Divider(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Total Billable', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        Text(
                          AppFormat.currency(_totalAmt, decimals: true),
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: AppColors.loading,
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
                      controller: _receivedCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Advance / Received (₹)', prefixText: '₹ '),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => setState(() => _receivedCtrl.text = _cleanNum(_totalAmt)),
                    child: const Text('Full Rcvd'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: ['Bank', 'UPI', 'Cash', 'Credit'].map((m) {
                  return ChoiceChip(
                    label: Text(m),
                    selected: _paymentMode == m,
                    onSelected: (_) {
                      setState(() {
                        _paymentMode = m;
                        if (m == 'Credit') _receivedCtrl.clear();
                      });
                    },
                  );
                }).toList(),
              ),
              if (_totalAmt > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Balance Receivable: ${AppFormat.currency(_dueAmt, decimals: true)}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _dueAmt > 0 ? AppColors.positive : AppColors.textMuted,
                      fontFeatures: tabularNums,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: AppColors.loading),
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.local_shipping_outlined),
                label: Text(_saving ? 'Saving...' : (widget.existing == null ? 'Save Loading Challan' : 'Update Loading Challan')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
