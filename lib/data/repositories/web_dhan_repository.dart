import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../../domain/models/app_settings.dart';
import '../../domain/models/labour.dart';
import '../../domain/models/paddy_transaction.dart';
import '../../domain/models/paddy_variety.dart';
import '../../domain/models/party.dart';
import '../../domain/models/payment.dart';
import '../../domain/models/stock_adjustment.dart';
import 'dhan_repository.dart';

class WebDhanRepository implements DhanRepository {
  static const String _storageKey = 'dhan_manager_db_v1';

  final List<Party> _parties = [];
  final List<PaddyVariety> _varieties = [];
  final List<PaddyTransaction> _transactions = [];
  final List<PaymentRecord> _payments = [];
  final List<StockAdjustment> _adjustments = [];
  final List<Labourer> _labourers = [];
  final List<LabourWage> _labourWages = [];
  final List<LabourPayment> _labourPayments = [];
  AppSettings _settings = const AppSettings();
  int _nextId = 1;
  /// Data lives in a file on this computer, kept by tool/dhan_server.py.
  static const String _apiUrl = '/api/data';
  Future<void> _saving = Future<void>.value();
  Future<void>? _syncing;

  /// Revision of the data file this device last loaded or saved.
  String? _rev;
  bool _hydrated = false;

  /// Before every read or change, pick up what other devices (phone, other PC)
  /// saved, so this device always works on the latest data.
  Future<void> _ensureLoaded() => _syncing ??= _sync().whenComplete(() => _syncing = null);

  Future<void> _sync() async {
    await _saving.catchError((_) {});
    final web.Response res;
    try {
      res = await web.window.fetch(_apiUrl.toJS, web.RequestInit(cache: 'no-store')).toDart;
    } catch (_) {
      throw StateError(_serverMissing);
    }
    if (res.status == 401) throw StateError(_pinNeeded);
    if (res.status == 200) {
      final rev = res.headers.get('X-Dhan-Rev') ?? '';
      if (_hydrated && rev == _rev) return; // nothing new
      final decoded = jsonDecode((await res.text().toDart).toDart);
      if (decoded is! Map<String, Object?>) throw StateError('Data file is damaged.');
      _hydrateFromPayload(decoded);
      _rev = rev;
      _hydrated = true;
      return;
    }
    if (res.status != 404) throw StateError(_serverMissing);
    if (_hydrated) return; // file removed while running: keep what we have
    _rev = '';
    _hydrated = true;

    // No data file yet: move over anything saved earlier in this browser.
    final old = web.window.localStorage.getItem(_storageKey);
    var migrated = false;
    if (old != null && old.isNotEmpty) {
      try {
        final decoded = jsonDecode(old);
        if (decoded is Map<String, Object?>) {
          _hydrateFromPayload(decoded);
          migrated = true;
        }
      } catch (_) {}
    }
    if (!migrated) _seedDefaultVarieties();
    await _persist();
    if (migrated) web.window.localStorage.removeItem(_storageKey);
  }

  static const String _serverMissing =
      'Cannot reach the Dhan Manager data server. Start it with start_dhan.bat '
      '(or: python tool/dhan_server.py) and open http://localhost:8080';
  static const String _pinNeeded = 'PIN needed. Reload the page and enter the Dhan Manager PIN.';

  void _seedDefaultVarieties() {
    final defaults = [
      ('Basmati 1121', 40.0, 'Premium long grain'),
      ('PR-126', 50.0, 'Short duration non-basmati'),
      ('Sona Masoori', 50.0, 'Medium grain'),
      ('Sharbati', 50.0, 'Aromatic medium-long grain'),
      ('Hybrid / Common', 50.0, 'Standard mandi grade'),
    ];
    for (final d in defaults) {
      _varieties.add(
        PaddyVariety(id: _nextId++, name: d.$1, defaultBagWeightKg: d.$2, notes: d.$3),
      );
    }
  }

  void _hydrateFromPayload(Map<String, Object?> payload) {
    _parties.clear();
    _varieties.clear();
    _transactions.clear();
    _payments.clear();
    _adjustments.clear();
    _labourers.clear();
    _labourWages.clear();
    _labourPayments.clear();

    var maxId = 0;
    void track(int id) {
      if (id > maxId) maxId = id;
    }

    for (final row in _castRowList(payload['varieties'])) {
      final v = PaddyVariety.fromMap(row);
      _varieties.add(v);
      track(v.id);
    }
    for (final row in _castRowList(payload['parties'])) {
      final p = Party.fromMap(row);
      _parties.add(p);
      track(p.id);
    }
    for (final row in _castRowList(payload['transactions'])) {
      final tx = PaddyTransaction.fromMap(row);
      _transactions.add(tx);
      track(tx.id);
    }
    for (final row in _castRowList(payload['payments'])) {
      final pay = PaymentRecord.fromMap(row);
      _payments.add(pay);
      track(pay.id);
    }
    for (final row in _castRowList(payload['stock_adjustments'])) {
      final adj = StockAdjustment.fromMap(row);
      _adjustments.add(adj);
      track(adj.id);
    }

    for (final row in _castRowList(payload['labourers'])) {
      final l = Labourer.fromMap(row);
      _labourers.add(l);
      track(l.id);
    }
    for (final row in _castRowList(payload['labour_wages'])) {
      final w = LabourWage.fromMap(row);
      _labourWages.add(w);
      track(w.id);
    }
    for (final row in _castRowList(payload['labour_payments'])) {
      final lp = LabourPayment.fromMap(row);
      _labourPayments.add(lp);
      track(lp.id);
    }

    final settingsMap = <String, String>{};
    for (final row in _castRowList(payload['settings'])) {
      final k = row['key']?.toString();
      if (k != null) settingsMap[k] = row['value']?.toString() ?? '';
    }
    _settings = AppSettings.fromKeyValueMap(settingsMap);
    _nextId = maxId + 1;
  }

  /// Saves the whole data set to the file on this computer. Saves run one
  /// after another so an older copy never overwrites a newer one.
  Future<void> _persist() {
    final body = jsonEncode(_buildExportPayload());
    final next = _saving.catchError((_) {}).then((_) async {
      final res = await web.window
          .fetch(
            _apiUrl.toJS,
            web.RequestInit(
              method: 'PUT',
              body: body.toJS,
              headers: {'Content-Type': 'application/json', 'X-Dhan-Rev': _rev ?? ''}.jsify()! as web.HeadersInit,
            ),
          )
          .toDart;
      if (res.status == 409) {
        // Another device saved first. Drop this change; next action reloads the latest data.
        _hydrated = false;
        throw StateError(
          'Another device saved at the same moment, so this entry was NOT saved. '
          'Please check the latest data and save it again.',
        );
      }
      if (res.status == 401) throw StateError(_pinNeeded);
      if (res.status != 200) {
        throw StateError('Could not save data to this computer (error ${res.status}).');
      }
      _rev = res.headers.get('X-Dhan-Rev') ?? _rev;
    });
    _saving = next;
    return next;
  }

  Map<String, Object?> _buildExportPayload() => {
        'app': 'Dhan Manager',
        'version': 1,
        'exported_at': DateTime.now().toIso8601String(),
        'parties': _parties.map((p) => p.toMap()).toList(),
        'varieties': _varieties.map((v) => v.toMap()).toList(),
        'transactions': _transactions.map((t) => t.toMap()).toList(),
        'payments': _payments.map((p) => p.toMap()).toList(),
        'stock_adjustments': _adjustments.map((a) => a.toMap()).toList(),
        'labourers': _labourers.map((l) => l.toMap()).toList(),
        'labour_wages': _labourWages.map((w) => w.toMap()).toList(),
        'labour_payments': _labourPayments.map((p) => p.toMap()).toList(),
        'settings': _settings
            .toKeyValueMap()
            .entries
            .map((e) => {'key': e.key, 'value': e.value})
            .toList(),
      };

  List<Map<String, Object?>> _castRowList(Object? raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map<Object?, Object?>>()
        .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
        .toList();
  }

  @override
  Future<DhanSnapshot> loadSnapshot() async {
    await _ensureLoaded();
    final parties = List<Party>.from(_parties)
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final varieties = List<PaddyVariety>.from(_varieties)
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final txs = List<PaddyTransaction>.from(_transactions)
      ..sort((a, b) {
        final cmp = b.date.compareTo(a.date);
        return cmp != 0 ? cmp : b.id.compareTo(a.id);
      });
    final pays = List<PaymentRecord>.from(_payments)
      ..sort((a, b) {
        final cmp = b.date.compareTo(a.date);
        return cmp != 0 ? cmp : b.id.compareTo(a.id);
      });
    final adjs = List<StockAdjustment>.from(_adjustments)
      ..sort((a, b) {
        final cmp = b.date.compareTo(a.date);
        return cmp != 0 ? cmp : b.id.compareTo(a.id);
      });

    return DhanSnapshot(
      parties: parties,
      varieties: varieties,
      transactions: txs,
      payments: pays,
      adjustments: adjs,
      settings: _settings,
      labourers: List<Labourer>.from(_labourers)
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
      labourWages: List<LabourWage>.from(_labourWages)..sort((a, b) => b.date.compareTo(a.date)),
      labourPayments: List<LabourPayment>.from(_labourPayments)..sort((a, b) => b.date.compareTo(a.date)),
    );
  }

  @override
  Future<int> saveParty(Party party) async {
    await _ensureLoaded();
    if (party.id == 0) {
      final saved = party.copyWith(id: _nextId++);
      _parties.add(saved);
      await _persist();
      return saved.id;
    }
    final idx = _parties.indexWhere((p) => p.id == party.id);
    if (idx >= 0) _parties[idx] = party;
    await _persist();
    return party.id;
  }

  @override
  Future<bool> deleteParty(int partyId) async {
    await _ensureLoaded();
    if (_transactions.any((t) => t.partyId == partyId) ||
        _payments.any((p) => p.partyId == partyId)) {
      return false;
    }
    _parties.removeWhere((p) => p.id == partyId);
    await _persist();
    return true;
  }

  @override
  Future<int> saveVariety(PaddyVariety variety) async {
    await _ensureLoaded();
    final duplicate = _varieties.any(
      (v) => v.id != variety.id && v.name.toLowerCase() == variety.name.trim().toLowerCase(),
    );
    if (duplicate) throw StateError('Variety name already exists');

    if (variety.id == 0) {
      final saved = variety.copyWith(id: _nextId++);
      _varieties.add(saved);
      await _persist();
      return saved.id;
    }
    final idx = _varieties.indexWhere((v) => v.id == variety.id);
    if (idx >= 0) _varieties[idx] = variety;
    await _persist();
    return variety.id;
  }

  @override
  Future<bool> deleteVariety(int varietyId) async {
    await _ensureLoaded();
    if (_transactions.any((t) => t.varietyId == varietyId) ||
        _adjustments.any((a) => a.varietyId == varietyId)) {
      return false;
    }
    _varieties.removeWhere((v) => v.id == varietyId);
    await _persist();
    return true;
  }

  @override
  Future<int> saveTransaction(PaddyTransaction tx) async {
    await _ensureLoaded();
    if (tx.id == 0) {
      final saved = tx.copyWith(id: _nextId++);
      _transactions.add(saved);
      await _persist();
      return saved.id;
    }
    final idx = _transactions.indexWhere((t) => t.id == tx.id);
    if (idx >= 0) _transactions[idx] = tx;
    await _persist();
    return tx.id;
  }

  @override
  Future<void> deleteTransaction(int id) async {
    await _ensureLoaded();
    _transactions.removeWhere((t) => t.id == id);
    await _persist();
  }

  @override
  Future<int> savePayment(PaymentRecord payment) async {
    await _ensureLoaded();
    if (payment.id == 0) {
      final id = _nextId++;
      _payments.add(
        PaymentRecord(
          id: id,
          partyId: payment.partyId,
          direction: payment.direction,
          amount: payment.amount,
          date: payment.date,
          mode: payment.mode,
          reference: payment.reference,
          notes: payment.notes,
          createdAt: payment.createdAt,
        ),
      );
      await _persist();
      return id;
    }
    final idx = _payments.indexWhere((p) => p.id == payment.id);
    if (idx >= 0) _payments[idx] = payment;
    await _persist();
    return payment.id;
  }

  @override
  Future<void> deletePayment(int id) async {
    await _ensureLoaded();
    _payments.removeWhere((p) => p.id == id);
    await _persist();
  }

  @override
  Future<int> saveStockAdjustment(StockAdjustment adj) async {
    await _ensureLoaded();
    if (adj.id == 0) {
      final id = _nextId++;
      _adjustments.add(
        StockAdjustment(
          id: id,
          varietyId: adj.varietyId,
          type: adj.type,
          date: adj.date,
          bags: adj.bags,
          weightKg: adj.weightKg,
          ratePerKg: adj.ratePerKg,
          reason: adj.reason,
          createdAt: adj.createdAt,
        ),
      );
      await _persist();
      return id;
    }
    final idx = _adjustments.indexWhere((a) => a.id == adj.id);
    if (idx >= 0) _adjustments[idx] = adj;
    await _persist();
    return adj.id;
  }

  @override
  Future<void> deleteStockAdjustment(int id) async {
    await _ensureLoaded();
    _adjustments.removeWhere((a) => a.id == id);
    await _persist();
  }

  @override
  Future<void> saveSettings(AppSettings settings) async {
    await _ensureLoaded();
    _settings = settings;
    await _persist();
  }

  @override
  Future<int> saveLabourer(Labourer labourer) async {
    await _ensureLoaded();
    if (labourer.id == 0) {
      final saved = labourer.copyWith(id: _nextId++);
      _labourers.add(saved);
      await _persist();
      return saved.id;
    }
    final idx = _labourers.indexWhere((l) => l.id == labourer.id);
    if (idx >= 0) _labourers[idx] = labourer;
    await _persist();
    return labourer.id;
  }

  @override
  Future<bool> deleteLabourer(int labourerId) async {
    await _ensureLoaded();
    if (_labourWages.any((w) => w.labourerId == labourerId) ||
        _labourPayments.any((p) => p.labourerId == labourerId)) {
      return false;
    }
    _labourers.removeWhere((l) => l.id == labourerId);
    await _persist();
    return true;
  }

  @override
  Future<int> saveLabourWage(LabourWage wage) async {
    await _ensureLoaded();
    if (wage.id == 0) {
      final saved = wage.copyWith(id: _nextId++);
      _labourWages.add(saved);
      await _persist();
      return saved.id;
    }
    final idx = _labourWages.indexWhere((w) => w.id == wage.id);
    if (idx >= 0) _labourWages[idx] = wage;
    await _persist();
    return wage.id;
  }

  @override
  Future<void> deleteLabourWage(int id) async {
    await _ensureLoaded();
    _labourWages.removeWhere((w) => w.id == id);
    await _persist();
  }

  @override
  Future<int> saveLabourPayment(LabourPayment payment) async {
    await _ensureLoaded();
    if (payment.id == 0) {
      final saved = payment.copyWith(id: _nextId++);
      _labourPayments.add(saved);
      await _persist();
      return saved.id;
    }
    final idx = _labourPayments.indexWhere((p) => p.id == payment.id);
    if (idx >= 0) _labourPayments[idx] = payment;
    await _persist();
    return payment.id;
  }

  @override
  Future<void> deleteLabourPayment(int id) async {
    await _ensureLoaded();
    _labourPayments.removeWhere((p) => p.id == id);
    await _persist();
  }

  @override
  Future<Map<String, Object?>> exportAllData() async {
    await _ensureLoaded();
    return _buildExportPayload();
  }

  @override
  Future<void> restoreAllData(Map<String, Object?> payload) async {
    await _ensureLoaded();
    _hydrateFromPayload(payload);
    await _persist();
  }

  @override
  Future<void> clearAllData({bool keepDefaultVarieties = true}) async {
    await _ensureLoaded();
    _parties.clear();
    _transactions.clear();
    _payments.clear();
    _adjustments.clear();
    _labourers.clear();
    _labourWages.clear();
    _labourPayments.clear();
    if (!keepDefaultVarieties) {
      _varieties.clear();
    }
    await _persist();
  }

}
