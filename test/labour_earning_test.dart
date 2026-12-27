import 'package:dhan_manager/data/repositories/web_dhan_repository.dart';
import 'package:dhan_manager/domain/models/app_settings.dart';
import 'package:dhan_manager/domain/models/labour.dart';
import 'package:dhan_manager/domain/models/paddy_transaction.dart';
import 'package:dhan_manager/domain/models/paddy_variety.dart';
import 'package:dhan_manager/domain/models/party.dart';
import 'package:dhan_manager/ui/core/theme/app_theme.dart';
import 'package:dhan_manager/ui/features/app_controller.dart';
import 'package:dhan_manager/ui/features/labour/labour_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'web_repository_test.dart' show FakeStore;

void main() {
  late AppController c;
  late int a, b, party;
  final today = DateTime.now();

  Future<int> slip(int variety, double kg, double rate, {TransactionType type = TransactionType.buying, DateTime? on}) =>
      c.saveTransaction(
        PaddyTransaction(
          id: 0,
          type: type,
          slipNumber: 'S-$variety-$kg-$rate-${type.name}',
          date: on ?? today,
          partyId: party,
          varietyId: variety,
          bags: 10,
          grossWeightKg: kg,
          netWeightKg: kg,
          payableWeightKg: kg,
          ratePerKg: rate,
          grainAmount: kg * rate,
          labourCharge: kg * rate * 0.015,
          totalAmount: kg * rate * 0.985,
          createdAt: today,
        ),
      );

  Future<void> prepare() async {
    c = AppController(repository: WebDhanRepository(store: FakeStore()));
    await c.initialize();
    a = await c.saveVariety(const PaddyVariety(id: 0, name: 'AAA'));
    b = await c.saveVariety(const PaddyVariety(id: 0, name: 'BBB'));
    party = await c.saveParty(Party(id: 0, name: 'P', type: PartyType.both, createdAt: today));
    await slip(a, 1000, 20); // 20,000
    await slip(a, 1000, 30); // 30,000 -> AAA 50,000 -> 600
    await slip(b, 500, 40); // 20,000 -> 240
    await slip(b, 900, 50, type: TransactionType.loading); // sales never count
  }

  test('1.2% of the purchase amount, split by variety and day', () async {
    await prepare();
    await slip(a, 100, 10, on: today.subtract(const Duration(days: 1)));
    final e = c.labourEarningOn(today);
    expect(e.varieties.map((v) => v.varietyId), [a, b]);
    expect(e.varieties.map((v) => v.earned), [closeTo(600, 1e-6), closeTo(240, 1e-6)]);
    expect(e.earned, closeTo(840, 1e-6));
    expect(c.labourEarningsByDay.length, 2);

    // A deleted slip takes its labour away by itself.
    await c.deleteTransaction(c.transactions.firstWhere((t) => t.varietyId == b && t.type == TransactionType.buying).id);
    expect(c.labourEarningOn(today).earned, closeTo(600, 1e-6));
  });

  test('old saved settings with 1.5 kg per quintal start at 1.2%', () {
    expect(AppSettings.fromKeyValueMap(const {'labour_kg_per_quintal': '1.5'}).labourEarningPercent, 1.2);
    final s = AppSettings.fromKeyValueMap(const AppSettings(labourEarningPercent: 2).toKeyValueMap());
    expect(s.labourEarningPercent, 2);
    expect(s.buyingLabourPercent, 1.5);
  });

  for (final width in [390.0, 900.0]) {
    testWidgets('labour page explains each variety and saves the wage ($width wide)', (tester) async {
      await prepare();
      await c.saveLabourer(Labourer(id: 0, name: 'Ramu', createdAt: today));
      tester.view.physicalSize = Size(width, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: ListenableBuilder(listenable: c, builder: (_, _) => LabourView(controller: c)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('₹600.00'), findsNWidgets(2)); // the day and the month
      expect(find.text('₹240.00'), findsNWidgets(2));
      expect(find.textContaining('20.00 qtl × ₹2500/qtl avg = ₹50,000'), findsNWidgets(2));

      await tester.tap(find.text('Save wage for this day'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Save Daily Wage'));
      await tester.tap(find.text('Save Daily Wage'));
      await tester.pumpAndSettle();
      expect(c.labourWages.single.amount, closeTo(840, 1e-6));
      expect(c.labourWages.single.purchaseAmount, closeTo(70000, 1e-6));
      expect(c.labourPayments.single.amount, closeTo(840, 1e-6));
      expect(find.textContaining('Wage saved ₹840'), findsOneWidget);
    });
  }
}
