import 'package:dhan_manager/data/repositories/web_dhan_repository.dart';
import 'package:dhan_manager/domain/models/paddy_transaction.dart';
import 'package:dhan_manager/domain/models/paddy_variety.dart';
import 'package:dhan_manager/domain/models/party.dart';
import 'package:dhan_manager/ui/core/theme/app_theme.dart';
import 'package:dhan_manager/ui/core/utils/formatters.dart';
import 'package:dhan_manager/ui/features/app_controller.dart';
import 'package:dhan_manager/ui/features/records/buying_form_sheet.dart';
import 'package:dhan_manager/ui/features/settings/varieties_card.dart';
import 'package:dhan_manager/ui/features/stock/stock_dialogs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'web_repository_test.dart' show FakeStore;

void main() {
  late AppController controller;
  late int a;
  late int b;

  Finder box(String label) => find.byWidgetPredicate(
    (w) => w is TextField && (w.decoration?.labelText ?? '').startsWith(label),
  );
  String text(WidgetTester t, String label) => t.widget<TextField>(box(label)).controller!.text;
  Future<void> type(WidgetTester t, String label, String value) async {
    await t.ensureVisible(box(label));
    await t.enterText(box(label), value);
    await t.pumpAndSettle();
  }

  Future<void> show(WidgetTester tester, void Function(BuildContext) open) async {
    tester.view.physicalSize = const Size(900, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Column(
            children: [
              Builder(builder: (c) => TextButton(onPressed: () => open(c), child: const Text('open'))),
              Expanded(child: SingleChildScrollView(child: VarietiesCard(controller: controller))),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  /// Runs inside each test, so that saving uses the test's own clock.
  Future<void> prepare() async {
    controller = AppController(repository: WebDhanRepository(store: FakeStore()));
    await controller.initialize();
    for (final v in controller.varieties) {
      await controller.deleteVariety(v.id);
    }
    a = await controller.saveVariety(const PaddyVariety(id: 0, name: 'AAA', defaultBagWeightKg: 40.2));
    b = await controller.saveVariety(const PaddyVariety(id: 0, name: 'BBB', defaultBagWeightKg: 35.2));
  }

  test('bag weight is never rounded to whole kilos', () {
    expect([40.0, 35.2, 40.125, 100.0].map(AppFormat.bagWeight), ['40', '35.2', '40.125', '100']);
  });

  Future<void> pickVariety(WidgetTester tester, String label) async {
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  testWidgets('new slip takes the bag weight of the variety', (tester) async {
    await prepare();
    await show(tester, (c) => showBuyingFormSheet(c, controller));
    expect(text(tester, 'Wt per Bag'), '40.2');
    await type(tester, 'Bags (Bora)', '10');
    expect(text(tester, 'Total Gross'), '402');
    await pickVariety(tester, 'BBB (35.2 kg)');
    expect(text(tester, 'Wt per Bag'), '35.2');
    expect(text(tester, 'Total Gross'), '352');
    await type(tester, 'Loose Wt', '12');
    expect(text(tester, 'Total Gross'), '364');
  });

  testWidgets('a typed weight stays when the variety changes', (tester) async {
    await prepare();
    await show(tester, (c) => showBuyingFormSheet(c, controller));
    await type(tester, 'Bags (Bora)', '10');
    await type(tester, 'Wt per Bag', '39');
    await pickVariety(tester, 'BBB (35.2 kg)');
    expect(text(tester, 'Wt per Bag'), '39');
    expect(text(tester, 'Total Gross'), '390');
  });

  testWidgets('a total typed before the bags is not replaced', (tester) async {
    await prepare();
    await show(tester, (c) => showBuyingFormSheet(c, controller));
    await type(tester, 'Total Gross', '500');
    await type(tester, 'Bags (Bora)', '10');
    expect(text(tester, 'Total Gross'), '500');
    expect(text(tester, 'Wt per Bag'), '50');
  });

  testWidgets('settings change the weight for new slips and leave old slips alone', (tester) async {
    await prepare();
    final party = await controller.saveParty(
      Party(id: 0, name: 'P', type: PartyType.supplier, createdAt: DateTime(2026)),
    );
    await controller.saveTransaction(
      PaddyTransaction(
        id: 0,
        type: TransactionType.buying,
        slipNumber: 'BUY-1',
        date: DateTime(2026),
        partyId: party,
        varietyId: a,
        bags: 10,
        grossWeightKg: 402,
        tareWeightKg: 7,
        netWeightKg: 395,
        payableWeightKg: 390,
        ratePerKg: 20,
        grainAmount: 7800,
        totalAmount: 7800,
        createdAt: DateTime(2026),
      ),
    );
    final before = controller.transactions.single.toMap();

    await show(tester, (_) {});
    await tester.tap(find.text('AAA'));
    await tester.pumpAndSettle();
    expect(text(tester, 'Weight per Bag'), '40.2');
    await type(tester, 'Weight per Bag', '41.5');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('41.5 kg per bag'), findsOneWidget);
    expect(controller.varietyById(a)!.defaultBagWeightKg, 41.5);
    expect(controller.varietyById(b)!.defaultBagWeightKg, 35.2);
    expect(controller.transactions.single.toMap(), before);
  });

  testWidgets('adding a variety asks for the weight', (tester) async {
    await prepare();
    await show(tester, (c) => showVarietyFormDialog(c, controller));
    await type(tester, 'Variety Name', 'CCC');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter weight per bag'), findsOneWidget);
    await type(tester, 'Weight per Bag', '38.7');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(controller.varieties.last.defaultBagWeightKg, 38.7);
  });

  testWidgets('stock adjustment follows the bags typed, without bori', (tester) async {
    await prepare();
    await show(tester, (c) => showStockAdjustmentDialog(c, controller));
    await type(tester, 'Bags (Bora)', '5');
    await type(tester, 'Bags (Bora)', '50');
    expect(text(tester, 'Weight (kg)'), '1975'); // 50 x (40.2 - 0.7)
  });
}
