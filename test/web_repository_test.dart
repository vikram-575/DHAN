import 'dart:convert';

import 'package:dhan_manager/data/repositories/web_dhan_repository.dart';
import 'package:dhan_manager/data/stores/data_store.dart';
import 'package:dhan_manager/domain/models/paddy_variety.dart';
import 'package:flutter_test/flutter_test.dart';

/// In-memory stand-in for Supabase with the same revision rule.
class FakeStore implements DataStore {
  Map<String, Object?>? data;
  int rev = 0;
  int reads = 0;
  int writes = 0;

  /// 'lost': the next save fails before arriving. 'noAnswer': it is stored,
  /// but the answer never comes back.
  String? failNext;

  @override
  String label = 'fake';
  @override
  String scope = 'user-1';

  @override
  Future<StoreSnapshot?> read() async {
    reads++;
    final d = data;
    return d == null ? null : StoreSnapshot(jsonDecode(jsonEncode(d)) as Map<String, Object?>, '$rev');
  }

  @override
  Future<String> write(Map<String, Object?> payload, String baseRev) async {
    writes++;
    final fail = failNext;
    failNext = null;
    if (fail == 'lost') throw const StoreError('no internet');
    if ((int.tryParse(baseRev) ?? 0) != rev) throw const StoreConflict();
    data = jsonDecode(jsonEncode(payload)) as Map<String, Object?>;
    rev++;
    if (fail == 'noAnswer') throw const StoreError('no answer');
    return '$rev';
  }

  List<String> get names => [for (final v in data!['varieties']! as List) (v as Map)['name'] as String];
  List<Object?> get ids => [for (final v in data!['varieties']! as List) (v as Map)['id']];
}

PaddyVariety variety(String name) => PaddyVariety(id: 0, name: name, defaultBagWeightKg: 40, notes: '');

void main() {
  late FakeStore store;
  late WebDhanRepository a;
  late WebDhanRepository b;

  setUp(() async {
    store = FakeStore();
    a = WebDhanRepository(store: store);
    b = WebDhanRepository(store: store);
    await a.loadSnapshot();
    await b.loadSnapshot();
    store
      ..reads = 0
      ..writes = 0;
  });

  test('a save and its screen refresh take one trip', () async {
    await a.saveVariety(variety('One'));
    final snap = await a.loadSnapshot();
    expect(snap.varieties.map((v) => v.name), contains('One'));
    expect((store.reads, store.writes), (0, 1));
  });

  test('a refresh that is not after a save still gets other devices\' entries', () async {
    await a.saveVariety(variety('One'));
    expect((await b.loadSnapshot()).varieties.map((v) => v.name), contains('One'));
    await a.loadSnapshot();
    await b.saveVariety(variety('Two'));
    expect((await a.loadSnapshot()).varieties.map((v) => v.name), contains('Two'));
  });

  test('two devices saving from the same copy both keep their entries', () async {
    await a.saveVariety(variety('From A'));
    await b.saveVariety(variety('From B'));
    expect(store.names, containsAll(['From A', 'From B']));
    expect(store.ids.toSet().length, store.ids.length, reason: 'ids stay unique');
  });

  test('rules are checked against the latest data', () async {
    await a.saveVariety(variety('Same'));
    await expectLater(b.saveVariety(variety('Same')), throwsStateError);
    expect(store.names.where((n) => n == 'Same').length, 1);
  });

  test('a lost save is reported and does not come back later', () async {
    store.failNext = 'lost';
    await expectLater(a.saveVariety(variety('Lost')), throwsA(isA<StoreError>()));
    await a.saveVariety(variety('Lost'));
    expect(store.names.where((n) => n == 'Lost').length, 1);
  });

  test('a save whose answer got lost is not entered twice', () async {
    store.failNext = 'noAnswer';
    await a.saveVariety(variety('Once'));
    expect(store.names.where((n) => n == 'Once').length, 1);
  });

  test('restoring a damaged backup leaves the saved data alone', () async {
    final before = store.names;
    await expectLater(
      a.restoreAllData({
        'app': 'Dhan Manager',
        'transactions': [
          {'id': 'broken'},
        ],
      }),
      throwsA(anything),
    );
    await a.saveVariety(variety('After'));
    expect(store.names, [...before, 'After']);
  });

  test('many quick saves at once are all kept', () async {
    await Future.wait([for (var i = 0; i < 10; i++) (i.isEven ? a : b).saveVariety(variety('V$i'))]);
    expect(store.names, containsAll([for (var i = 0; i < 10; i++) 'V$i']));
    expect(store.ids.toSet().length, store.ids.length);
  });

  test('another person signing in never sees or overwrites the first data', () async {
    await a.saveVariety(variety('Private'));
    final first = store.data;
    store
      ..scope = 'user-2'
      ..data = null
      ..rev = 0;
    final snap = await a.loadSnapshot();
    expect(snap.varieties.map((v) => v.name), isNot(contains('Private')));
    expect(store.names, isNot(contains('Private')));
    expect(first, isNotNull);
  });
}
