import 'dart:math';

import '../../domain/models/app_settings.dart';
import '../../domain/models/labour.dart';
import '../../domain/models/paddy_transaction.dart';
import '../../domain/models/paddy_variety.dart';
import '../../domain/models/party.dart';
import '../../domain/models/payment.dart';
import '../../domain/models/stock_adjustment.dart';
import '../stores/data_store.dart';
import 'dhan_repository.dart';

/// Keeps the whole data set in memory and saves it to a [DataStore]: the
/// data file on this computer, or Supabase.
class WebDhanRepository implements DhanRepository {
  WebDhanRepository({required this.store, this.importFrom});

  final DataStore store;

  /// When [store] is still empty (first Supabase sign-in), data is copied
  /// once from here (the data file on this computer) if it has any.
  final DataStore? importFrom;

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

  /// 'save_id' of the loaded data: tells exactly which save it came from.
  Object? _storedSaveId;
  final String _deviceId = List.generate(4, (_) => Random().nextInt(1 << 30).toRadixString(36)).join();
  int _saveCount = 0;

  /// Loads and saves run one after another, never overlapping.
  Future<void> _queue = Future<void>.value();

  /// Revision of the data this device last loaded or saved.
  String _rev = '';
  bool _hydrated = false;
  String? _scope;

  /// True right after our own save: what we hold is exactly what is stored,
  /// so the screen refresh that follows does not download it all again.
  bool _justSaved = false;

  Future<T> _locked<T>(Future<T> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  bool get _ready => _hydrated && _scope == store.scope;

  /// Downloads the latest data.
  Future<void> _sync() async {
    _justSaved = false;
    if (_scope != store.scope) {
      // Different person signed in on this device: start from their data only.
      _scope = store.scope;
      _hydrated = false;
      _rev = '';
      _hydrateFromPayload(const {});
    }
    final snap = await store.read();
    if (snap != null) {
      if (_hydrated && snap.rev == _rev) return; // nothing new
      _hydrateFromPayload(snap.data);
      _rev = snap.rev;
      _hydrated = true;
      return;
    }
    if (_hydrated) return;

    // Nothing saved yet: copy over existing data (e.g. from this computer), or start fresh.
    StoreSnapshot? old;
    try {
      old = await importFrom?.read();
    } catch (_) {
      old = null;
    }
    _hydrateFromPayload(old?.data ?? const {});
    if (old == null || old.data.isEmpty) _seedDefaultVarieties();
    _rev = await store.write(_buildExportPayload(), '');
    _hydrated = true;
  }

  /// Applies one change and saves it in a single trip.
  ///
  /// [apply] works on the copy in memory. The store refuses the save when
  /// another device saved since that copy was loaded; then the latest data is
  /// downloaded and [apply] runs again on top of it, so nobody's entry is lost.
  /// When [changed] says nothing was changed, nothing is saved.
  Future<T> _change<T>(T Function() apply, {bool Function(T result)? changed}) => _locked(() async {
    var latest = false;
    if (!_ready) {
      await _sync();
      latest = true;
    }
    for (var attempt = 1; ; attempt++) {
      final T result;
      try {
        result = apply();
      } catch (_) {
        // It may have stopped halfway (e.g. a damaged backup file), so never
        // keep or save what is in memory now.
        _hydrated = false;
        if (latest) rethrow;
        // Refused on a copy that may be old: decide on the latest data.
        await _sync();
        latest = true;
        continue;
      }
      if (changed != null && !changed(result)) {
        if (latest) return result;
        await _sync();
        latest = true;
        continue;
      }

      final payload = _buildExportPayload()..['save_id'] = '$_deviceId-${++_saveCount}';
      try {
        _rev = await store.write(payload, _rev);
        _justSaved = true;
        return result;
      } catch (e) {
        // Forget the unsaved change, and look at what is really stored.
        _hydrated = false;
        try {
          await _sync();
        } catch (_) {
          throw e;
        }
        // The save did arrive and only its answer was lost.
        if (_storedSaveId == payload['save_id']) return result;
        if (e is! StoreConflict || attempt >= 4) rethrow;
        latest = true;
      }
    }
  });

  void _seedDefaultVarieties() {
    final defaults = [
      ('Basmati 1121', 40.0, 'Premium long grain'),
      ('PR-126', 50.0, 'Short duration non-basmati'),
      ('Sona Masoori', 50.0, 'Medium grain'),
      ('Sharbati', 50.0, 'Aromatic medium-long grain'),
      ('Hybrid / Common', 50.0, 'Standard mandi grade'),
    ];
    for (final d in defaults) {
      _varieties.add(PaddyVariety(id: _nextId++, name: d.$1, defaultBagWeightKg: d.$2, notes: d.$3));
    }
  }

  void _hydrateFromPayload(Map<String, Object?> payload) {
    _storedSaveId = payload['save_id'];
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
    'settings': _settings.toKeyValueMap().entries.map((e) => {'key': e.key, 'value': e.value}).toList(),
  };

  List<Map<String, Object?>> _castRowList(Object? raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map<Object?, Object?>>()
        .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
        .toList();
  }

  @override
  Future<DhanSnapshot> loadSnapshot() => _locked(() async {
    if (!(_justSaved && _ready)) await _sync();
    _justSaved = false;
    return _snapshot();
  });

  DhanSnapshot _snapshot() {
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
  Future<int> saveParty(Party party) => _change(() {
    if (party.id == 0) {
      final saved = party.copyWith(id: _nextId++);
      _parties.add(saved);
      return saved.id;
    }
    final idx = _parties.indexWhere((p) => p.id == party.id);
    if (idx >= 0) _parties[idx] = party;
    return party.id;
  });

  @override
  Future<bool> deleteParty(int partyId) => _change(() {
    if (_transactions.any((t) => t.partyId == partyId) || _payments.any((p) => p.partyId == partyId)) {
      return false;
    }
    _parties.removeWhere((p) => p.id == partyId);
    return true;
  }, changed: (ok) => ok);

  @override
  Future<int> saveVariety(PaddyVariety variety) => _change(() {
    final duplicate = _varieties.any(
      (v) => v.id != variety.id && v.name.toLowerCase() == variety.name.trim().toLowerCase(),
    );
    if (duplicate) throw StateError('Variety name already exists');

    if (variety.id == 0) {
      final saved = variety.copyWith(id: _nextId++);
      _varieties.add(saved);
      return saved.id;
    }
    final idx = _varieties.indexWhere((v) => v.id == variety.id);
    if (idx >= 0) _varieties[idx] = variety;
    return variety.id;
  });

  @override
  Future<bool> deleteVariety(int varietyId) => _change(() {
    if (_transactions.any((t) => t.varietyId == varietyId) ||
        _adjustments.any((a) => a.varietyId == varietyId)) {
      return false;
    }
    _varieties.removeWhere((v) => v.id == varietyId);
    return true;
  }, changed: (ok) => ok);

  @override
  Future<int> saveTransaction(PaddyTransaction tx) => _change(() {
    if (tx.id == 0) {
      final saved = tx.copyWith(id: _nextId++);
      _transactions.add(saved);
      return saved.id;
    }
    final idx = _transactions.indexWhere((t) => t.id == tx.id);
    if (idx >= 0) _transactions[idx] = tx;
    return tx.id;
  });

  @override
  Future<void> deleteTransaction(int id) => _change(() {
    _transactions.removeWhere((t) => t.id == id);
  });

  @override
  Future<int> savePayment(PaymentRecord payment) => _change(() {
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
      return id;
    }
    final idx = _payments.indexWhere((p) => p.id == payment.id);
    if (idx >= 0) _payments[idx] = payment;
    return payment.id;
  });

  @override
  Future<void> deletePayment(int id) => _change(() {
    _payments.removeWhere((p) => p.id == id);
  });

  @override
  Future<int> saveStockAdjustment(StockAdjustment adj) => _change(() {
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
      return id;
    }
    final idx = _adjustments.indexWhere((a) => a.id == adj.id);
    if (idx >= 0) _adjustments[idx] = adj;
    return adj.id;
  });

  @override
  Future<void> deleteStockAdjustment(int id) => _change(() {
    _adjustments.removeWhere((a) => a.id == id);
  });

  @override
  Future<void> saveSettings(AppSettings settings) => _change(() {
    _settings = settings;
  });

  @override
  Future<int> saveLabourer(Labourer labourer) => _change(() {
    if (labourer.id == 0) {
      final saved = labourer.copyWith(id: _nextId++);
      _labourers.add(saved);
      return saved.id;
    }
    final idx = _labourers.indexWhere((l) => l.id == labourer.id);
    if (idx >= 0) _labourers[idx] = labourer;
    return labourer.id;
  });

  @override
  Future<bool> deleteLabourer(int labourerId) => _change(() {
    if (_labourWages.any((w) => w.labourerId == labourerId) ||
        _labourPayments.any((p) => p.labourerId == labourerId)) {
      return false;
    }
    _labourers.removeWhere((l) => l.id == labourerId);
    return true;
  }, changed: (ok) => ok);

  @override
  Future<int> saveLabourWage(LabourWage wage) => _change(() {
    if (wage.id == 0) {
      final saved = wage.copyWith(id: _nextId++);
      _labourWages.add(saved);
      return saved.id;
    }
    final idx = _labourWages.indexWhere((w) => w.id == wage.id);
    if (idx >= 0) _labourWages[idx] = wage;
    return wage.id;
  });

  @override
  Future<void> deleteLabourWage(int id) => _change(() {
    _labourWages.removeWhere((w) => w.id == id);
  });

  @override
  Future<int> saveLabourPayment(LabourPayment payment) => _change(() {
    if (payment.id == 0) {
      final saved = payment.copyWith(id: _nextId++);
      _labourPayments.add(saved);
      return saved.id;
    }
    final idx = _labourPayments.indexWhere((p) => p.id == payment.id);
    if (idx >= 0) _labourPayments[idx] = payment;
    return payment.id;
  });

  @override
  Future<void> deleteLabourPayment(int id) => _change(() {
    _labourPayments.removeWhere((p) => p.id == id);
  });

  @override
  Future<Map<String, Object?>> exportAllData() => _locked(() async {
    await _sync();
    return _buildExportPayload();
  });

  @override
  Future<void> restoreAllData(Map<String, Object?> payload) => _change(() {
    _hydrateFromPayload(payload);
  });

  @override
  Future<void> clearAllData({bool keepDefaultVarieties = true}) => _change(() {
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
  });
}
