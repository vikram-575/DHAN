import 'package:flutter/foundation.dart';

import '../../data/repositories/dhan_repository.dart';
import '../../domain/models/analytics.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/labour.dart';
import '../../domain/models/labour_earning.dart';
import '../../domain/models/paddy_transaction.dart';
import '../../domain/models/paddy_variety.dart';
import '../../domain/models/party.dart';
import '../../domain/models/payment.dart';
import '../../domain/models/stock_adjustment.dart';

class AppController extends ChangeNotifier {
  AppController({required DhanRepository repository}) : _repository = repository;

  final DhanRepository _repository;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  List<Party> _parties = const [];
  List<Party> get parties => _parties;

  List<PaddyVariety> _varieties = const [];
  List<PaddyVariety> get varieties => _varieties;

  List<PaddyTransaction> _transactions = const [];
  List<PaddyTransaction> get transactions => _transactions;

  List<PaymentRecord> _payments = const [];
  List<PaymentRecord> get payments => _payments;

  List<StockAdjustment> _adjustments = const [];
  List<StockAdjustment> get adjustments => _adjustments;

  AppSettings _settings = const AppSettings();
  AppSettings get settings => _settings;

  List<Labourer> _labourers = const [];
  List<Labourer> get labourers => _labourers;

  List<LabourWage> _labourWages = const [];
  List<LabourWage> get labourWages => _labourWages;

  List<LabourPayment> _labourPayments = const [];
  List<LabourPayment> get labourPayments => _labourPayments;

  List<LabourerSummary> _labourerSummaries = const [];
  List<LabourerSummary> get labourerSummaries => _labourerSummaries;

  // Cached computed views
  List<VarietyStockSummary> _varietyStocks = const [];
  List<VarietyStockSummary> get varietyStocks => _varietyStocks;

  List<PartySummary> _partySummaries = const [];
  List<PartySummary> get partySummaries => _partySummaries;

  Map<int, String> _partyNames = const {};
  Map<int, String> get partyNames => _partyNames;

  Map<int, String> _varietyNames = const {};
  Map<int, String> get varietyNames => _varietyNames;

  Future<void> initialize() async {
    await refresh();
  }

  bool _loadedOnce = false;

  /// Reloads the data. The screen stays visible while this runs; the full-page
  /// spinner shows only on the first load, after an error, or when
  /// [showLoading] is set (another person signed in).
  Future<void> refresh({bool showLoading = false}) async {
    if (showLoading || !_loadedOnce || _error != null) {
      _isLoading = true;
      _error = null;
      notifyListeners();
    }

    try {
      final snap = await _repository.loadSnapshot();
      _parties = snap.parties;
      _varieties = snap.varieties;
      _transactions = snap.transactions;
      _payments = snap.payments;
      _adjustments = snap.adjustments;
      _settings = snap.settings;
      _labourers = snap.labourers;
      _labourWages = snap.labourWages;
      _labourPayments = snap.labourPayments;
      _recompute();
      _loadedOnce = true;
      _error = null;
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void _recompute() {
    _partyNames = {for (final p in _parties) p.id: p.name};
    _varietyNames = {for (final v in _varieties) v.id: v.name};
    _varietyStocks = DhanRepository.computeVarietyStocks(
      varieties: _varieties,
      transactions: _transactions,
      adjustments: _adjustments,
    );
    _partySummaries = DhanRepository.computePartySummaries(
      parties: _parties,
      transactions: _transactions,
      payments: _payments,
    );
    _labourerSummaries = DhanRepository.computeLabourerSummaries(
      labourers: _labourers,
      wages: _labourWages,
      payments: _labourPayments,
    );
    _paymentDues = DhanRepository.computePaymentDues(
      summaries: _partySummaries,
      transactions: _transactions,
    );
  }

  List<PaymentDue> _paymentDues = const [];

  /// Parties with a promised payment date on unpaid slips, earliest first.
  List<PaymentDue> get paymentDues => _paymentDues;

  /// Farmers/suppliers we have to pay, earliest due date first.
  List<PaymentDue> get farmerPaymentDues => _paymentDues.where((d) => d.isPayable).toList();

  // --- Convenience getters ---

  String partyName(int id) => _partyNames[id] ?? 'Unknown Party';
  String varietyName(int id) => _varietyNames[id] ?? 'Unknown Variety';

  Party? partyById(int id) {
    for (final p in _parties) {
      if (p.id == id) return p;
    }
    return null;
  }

  PaddyVariety? varietyById(int id) {
    for (final v in _varieties) {
      if (v.id == id) return v;
    }
    return null;
  }

  VarietyStockSummary? stockForVariety(int id) {
    for (final s in _varietyStocks) {
      if (s.variety.id == id) return s;
    }
    return null;
  }

  PartySummary? summaryForParty(int id) {
    for (final s in _partySummaries) {
      if (s.party.id == id) return s;
    }
    return null;
  }

  double get totalStockKg => _varietyStocks.fold(0.0, (sum, s) => sum + s.availableKg);
  int get totalStockBags => _varietyStocks.fold(0, (sum, s) => sum + s.availableBags);
  double get totalStockValue =>
      _varietyStocks.fold(0.0, (sum, s) => sum + s.estimatedStockValue);

  double get totalToPay {
    var sum = 0.0;
    for (final p in _partySummaries) {
      if (p.netBalance < 0) sum += p.netBalance.abs();
    }
    return sum;
  }

  double get totalToReceive {
    var sum = 0.0;
    for (final p in _partySummaries) {
      if (p.netBalance > 0) sum += p.netBalance;
    }
    return sum;
  }

  /// Daily and period weighted-average buying rate for each variety.
  ({List<VarietyBuyingRate> daily, List<VarietyBuyingRate> period}) varietyBuyingRates({
    required DateTime start,
    required DateTime end,
  }) =>
      DhanRepository.computeVarietyBuyingRates(
        transactions: _transactions,
        varietyNames: _varietyNames,
        start: start,
        end: end,
      );

  PeriodSummary periodSummary({required DateTime start, required DateTime end}) {
    return DhanRepository.computePeriodSummary(
      transactions: _transactions,
      start: start,
      end: end,
    );
  }

  PeriodSummary get todaySummary {
    final now = DateTime.now();
    return periodSummary(start: now, end: now);
  }

  PeriodSummary get last7DaysSummary {
    final now = DateTime.now();
    return periodSummary(start: now.subtract(const Duration(days: 6)), end: now);
  }

  PeriodSummary get last30DaysSummary {
    final now = DateTime.now();
    return periodSummary(start: now.subtract(const Duration(days: 29)), end: now);
  }

  PeriodSummary get allTimeSummary {
    if (_transactions.isEmpty) {
      final now = DateTime.now();
      return periodSummary(start: now, end: now);
    }
    var minDate = _transactions.first.date;
    var maxDate = _transactions.first.date;
    for (final tx in _transactions) {
      if (tx.date.isBefore(minDate)) minDate = tx.date;
      if (tx.date.isAfter(maxDate)) maxDate = tx.date;
    }
    return periodSummary(start: minDate, end: maxDate);
  }

  /// Day-wise stock register (opening, in, out, closing) for one variety.
  List<VarietyStockDay> stockRegisterForVariety(int varietyId) => DhanRepository.buildVarietyStockRegister(
        varietyId: varietyId,
        transactions: _transactions,
        adjustments: _adjustments,
        partyNames: _partyNames,
      );

  List<LedgerEntry> ledgerForParty(Party party) {
    return DhanRepository.buildPartyLedger(
      party: party,
      transactions: _transactions,
      payments: _payments,
      varietyNames: _varietyNames,
    );
  }

  String nextSlipNumber(TransactionType type) {
    final prefix = type == TransactionType.buying ? 'BUY' : 'LOD';
    var maxNum = 0;
    final regex = RegExp(r'(\d+)$');
    for (final tx in _transactions) {
      if (tx.type != type) continue;
      final m = regex.firstMatch(tx.slipNumber.trim());
      if (m != null) {
        final parsed = int.tryParse(m.group(1)!) ?? 0;
        if (parsed > maxNum) maxNum = parsed;
      }
    }
    return '$prefix-${(maxNum + 1).toString().padLeft(4, '0')}';
  }

  // --- Labour ---

  String labourerName(int id) {
    for (final l in _labourers) {
      if (l.id == id) return l.name;
    }
    return 'Unknown Labour';
  }

  LabourerSummary? summaryForLabourer(int id) {
    for (final s in _labourerSummaries) {
      if (s.labourer.id == id) return s;
    }
    return null;
  }

  /// Total wages still owed to all labourers.
  double get totalLabourDue =>
      _labourerSummaries.fold(0.0, (sum, s) => s.due > 0 ? sum + s.due : sum);

  /// Labour's % of every day's purchase, worked out from the buying slips.
  Map<DateTime, LabourEarning> get labourEarningsByDay =>
      LabourEarning.byDay(_transactions, _settings.labourEarningPercent);

  LabourEarning labourEarningOn(DateTime day) =>
      labourEarningsByDay[DateTime(day.year, day.month, day.day)] ??
      LabourEarning(percent: _settings.labourEarningPercent, varieties: const []);

  Future<int> saveLabourer(Labourer labourer) async {
    final id = await _repository.saveLabourer(labourer);
    await refresh();
    return id;
  }

  Future<bool> deleteLabourer(int id) async {
    final deleted = await _repository.deleteLabourer(id);
    if (deleted) await refresh();
    return deleted;
  }

  /// Saves several wage entries at once (e.g. one day's wage split among a gang).
  Future<void> saveLabourWages(List<LabourWage> wages) async {
    for (final w in wages) {
      await _repository.saveLabourWage(w);
    }
    await refresh();
  }

  Future<void> deleteLabourWage(int id) async {
    await _repository.deleteLabourWage(id);
    await refresh();
  }

  Future<int> saveLabourPayment(LabourPayment payment) async {
    final id = await _repository.saveLabourPayment(payment);
    await refresh();
    return id;
  }

  Future<void> deleteLabourPayment(int id) async {
    await _repository.deleteLabourPayment(id);
    await refresh();
  }

  // --- Mutations ---

  Future<int> saveParty(Party party) async {
    final id = await _repository.saveParty(party);
    await refresh();
    return id;
  }

  Future<bool> deleteParty(int partyId) async {
    final deleted = await _repository.deleteParty(partyId);
    if (deleted) await refresh();
    return deleted;
  }

  Future<int> saveVariety(PaddyVariety variety) async {
    final id = await _repository.saveVariety(variety);
    await refresh();
    return id;
  }

  Future<bool> deleteVariety(int varietyId) async {
    final deleted = await _repository.deleteVariety(varietyId);
    if (deleted) await refresh();
    return deleted;
  }

  Future<int> saveTransaction(PaddyTransaction tx) async {
    final id = await _repository.saveTransaction(tx);
    await refresh();
    return id;
  }

  Future<void> deleteTransaction(int id) async {
    await _repository.deleteTransaction(id);
    await refresh();
  }

  Future<int> savePayment(PaymentRecord payment) async {
    final id = await _repository.savePayment(payment);
    await refresh();
    return id;
  }

  Future<void> deletePayment(int id) async {
    await _repository.deletePayment(id);
    await refresh();
  }

  Future<int> saveStockAdjustment(StockAdjustment adj) async {
    final id = await _repository.saveStockAdjustment(adj);
    await refresh();
    return id;
  }

  Future<void> deleteStockAdjustment(int id) async {
    await _repository.deleteStockAdjustment(id);
    await refresh();
  }

  Future<void> saveSettings(AppSettings settings) async {
    await _repository.saveSettings(settings);
    await refresh();
  }

  Future<Map<String, Object?>> exportAllData() => _repository.exportAllData();

  Future<void> restoreAllData(Map<String, Object?> payload) async {
    await _repository.restoreAllData(payload);
    await refresh();
  }

  Future<void> clearAllData() async {
    await _repository.clearAllData();
    await refresh();
  }
}
