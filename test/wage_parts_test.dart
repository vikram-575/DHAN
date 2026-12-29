import 'package:dhan_manager/data/repositories/web_dhan_repository.dart';
import 'package:dhan_manager/data/services/database_service.dart';
import 'package:dhan_manager/domain/models/labour.dart';
import 'package:dhan_manager/domain/models/paddy_transaction.dart';
import 'package:dhan_manager/domain/models/paddy_variety.dart';
import 'package:dhan_manager/domain/models/party.dart';
import 'package:dhan_manager/domain/models/wage_part.dart';
import 'package:dhan_manager/ui/core/theme/app_theme.dart';
import 'package:dhan_manager/ui/features/app_controller.dart';
import 'package:dhan_manager/ui/features/labour/labour_view.dart';
import 'package:dhan_manager/ui/features/labour/labourer_detail_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'web_repository_test.dart' show FakeStore;

void main() {
  late AppController c;
  late int a, b;
  final today = DateTime.now();

  Future<void> prepare() async {
    c = AppController(repository: WebDhanRepository(store: FakeStore()));
    await c.initialize();
    for (final v in c.varieties) {
      await c.deleteVariety(v.id);
    }
    a = await c.saveVariety(const PaddyVariety(id: 0, name: 'AAA'));
    b = await c.saveVariety(const PaddyVariety(id: 0, name: 'BBB'));
    await c.saveLabourer(Labourer(id: 0, name: 'Ramu', createdAt: today));
    await c.saveLabourer(Labourer(id: 0, name: 'Shyam', createdAt: today));
  }

  Future<void> slip(TransactionType type, int variety, int bags, double kg, double rate, int party) => c.saveTransaction(
    PaddyTransaction(
      id: 0,
      type: type,
      slipNumber: '$type$variety$kg',
      date: today,
      partyId: party,
      varietyId: variety,
      bags: bags,
      grossWeightKg: kg,
      netWeightKg: kg,
      payableWeightKg: kg,
      ratePerKg: rate,
      grainAmount: kg * rate,
      totalAmount: kg * rate,
      createdAt: today,
    ),
  );

  Finder box(String label, [int i = 0]) =>
      find.byWidgetPredicate((w) => w is TextField && (w.decoration?.labelText ?? '').startsWith(label)).at(i);
  String text(WidgetTester t, String label, [int i = 0]) => t.widget<TextField>(box(label, i)).controller!.text;
  Future<void> type(WidgetTester t, String label, String value, [int i = 0]) async {
    await t.ensureVisible(box(label, i));
    await t.enterText(box(label, i), value);
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> pick(WidgetTester t, int i, String name) async {
    await tap(t, find.byType(DropdownButtonFormField<int?>).at(i));
    await t.tap(find.text(name).last);
    await t.pumpAndSettle();
  }

  Future<void> open(WidgetTester t, {double width = 420}) async {
    t.view.physicalSize = Size(width, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(body: ListenableBuilder(listenable: c, builder: (_, _) => LabourView(controller: c))),
      ),
    );
    await tap(t, find.byIcon(Icons.add_task_outlined).first);
  }

  const parts = [
    WagePart(type: WagePartType.paddy, varietyId: 1, label: 'AAA', quantity: 30, kgPerQuintal: 1.3, rate: 45),
    WagePart(type: WagePartType.paddy, varietyId: 2, label: 'BBB', quantity: 44, kgPerQuintal: 1.5, rate: 18),
    WagePart(type: WagePartType.loading, quantity: 50, rate: 6),
    WagePart(type: WagePartType.other, label: 'Tea', otherAmount: 100),
  ];

  test('a share keeps the total, the parts and the quintals through saving', () {
    final w = LabourWage.share(parts: parts, among: 2, labourerId: 1, date: today, createdAt: today);
    // 1,755 + 1,188 + 300 + 100 = 3,343
    expect(w.amount, closeTo(3343 / 2, 1e-9));
    expect(w.quintals, 37);
    expect(w.quintals * w.kgPerQuintal * w.paddyRatePerKg, closeTo((1755 + 1188) / 2, 1e-9));
    final back = LabourWage.fromMap({...w.toMap(), 'id': 5});
    expect(back.parts.map((p) => p.toMap()), parts.map((p) => p.toMap()));
    expect(back.amount, w.amount);
  });

  test('wages saved before this change still load', () {
    final old = {
      'id': 220, 'labourer_id': 218, 'date': '2026-12-27T10:20:00.000', 'amount': 877.5, 'quintals': 15,
      'kg_per_quintal': 1.3, 'paddy_rate_per_kg': 45, 'notes': 'Split among 2', 'created_at': '2026-12-27T10:20:46.098',
    };
    expect(LabourWage.fromMap(old).amount, 877.5);
    expect(LabourWage.fromMap(old).parts, isEmpty);
    expect(LabourWage.fromMap({...old, 'details': 'broken'}).parts, isEmpty);
  });

  test('a version 5 phone database gets the new column', () async {
    sqfliteFfiInit();
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath, options: OpenDatabaseOptions(singleInstance: false));
    await db.execute('CREATE TABLE labour_wages (id INTEGER PRIMARY KEY)');
    await db.insert('labour_wages', {'id': 1});
    await DatabaseService.upgradeSchema(db, 5, 6);
    expect((await db.query('labour_wages')).single['details'], '');
    await db.close();
  });

  testWidgets('two varieties, loading per bori and another amount in one wage', (t) async {
    await prepare();
    await open(t);
    await pick(t, 0, 'AAA');
    await type(t, 'Quintals', '30');
    await type(t, 'Kg / qtl', '1.3');
    await type(t, 'Rate ₹/kg', '45');
    await tap(t, find.text('Add variety'));
    await pick(t, 1, 'BBB');
    expect(text(t, 'Kg / qtl', 1), '1.5');
    await type(t, 'Quintals', '44', 1);
    await type(t, 'Rate ₹/kg', '18', 1);
    await type(t, 'Bori', '50');

    // Loading without a rate is not silently dropped.
    await tap(t, find.widgetWithText(FilterChip, 'Ramu'));
    await tap(t, find.widgetWithText(FilterChip, 'Shyam'));
    await tap(t, find.text('Save Daily Wage'));
    expect(c.labourWages, isEmpty);
    expect(find.textContaining('Enter ₹ per bori'), findsOneWidget);

    await type(t, '₹ per bori', '6');
    await type(t, 'What for', 'Tea');
    await type(t, 'Amount', '100');
    expect(find.text('₹3,343.00'), findsOneWidget);
    await tap(t, find.text('Save Daily Wage'));

    expect(c.labourWages.map((w) => w.amount), everyElement(closeTo(1671.5, 1e-9)));
    expect(c.labourWages.length, 2);
    expect(c.labourPayments.map((p) => p.amount), everyElement(closeTo(1671.5, 1e-9)));
    expect(c.totalLabourDue, closeTo(0, 1e-9));

    // The labourer's khata explains it.
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: LabourerDetailView(controller: c, labourerId: c.labourers.first.id),
      ),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('AAA 30 qtl × 1.3 kg × ₹45 = ₹1,755'), findsOneWidget);
    expect(find.textContaining('Loading 50 bori × ₹6 = ₹300'), findsOneWidget);
    expect(find.textContaining('Tea ₹100'), findsOneWidget);

    // Next time the variety's own kg and the last bori rate come back.
    await open(t);
    expect(text(t, '₹ per bori'), '6');
    await pick(t, 0, 'AAA');
    expect(text(t, 'Kg / qtl'), '1.3');
    expect(find.textContaining('₹3,343 wage is already saved for this date'), findsOneWidget);
  });

  testWidgets('only loading can be saved', (t) async {
    await prepare();
    await open(t);
    await type(t, 'Bori', '80');
    await type(t, '₹ per bori', '5.5');
    await tap(t, find.widgetWithText(FilterChip, 'Ramu'));
    await tap(t, find.text('Save Daily Wage'));
    expect(c.labourWages.single.amount, closeTo(440, 1e-9));
    expect(c.labourWages.single.quintals, 0);
  });

  testWidgets('the day\'s slips fill one line per variety', (t) async {
    await prepare();
    final p = await c.saveParty(Party(id: 0, name: 'P', type: PartyType.both, createdAt: today));
    await slip(TransactionType.buying, a, 25, 1000, 20, p);
    await slip(TransactionType.buying, a, 25, 1000, 30, p);
    await slip(TransactionType.buying, b, 10, 500, 40, p);
    await slip(TransactionType.loading, b, 60, 2400, 50, p);
    await open(t, width: 900);
    expect([text(t, 'Quintals'), text(t, 'Rate ₹/kg')], ['20', '25']);
    expect([text(t, 'Quintals', 1), text(t, 'Rate ₹/kg', 1)], ['5', '40']);
    expect(text(t, 'Bori'), '60');
    expect(find.text('₹1,050.00'), findsOneWidget); // 20x1.5x25 + 5x1.5x40
  });
}
