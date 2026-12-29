import 'package:dhan_manager/data/repositories/web_dhan_repository.dart';
import 'package:dhan_manager/domain/models/paddy_transaction.dart';
import 'package:dhan_manager/domain/models/party.dart';
import 'package:dhan_manager/domain/models/payment.dart';
import 'package:dhan_manager/ui/core/theme/app_theme.dart';
import 'package:dhan_manager/ui/features/app_controller.dart';
import 'package:dhan_manager/ui/features/parties/farmer_list_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'web_repository_test.dart' show FakeStore;

void main() {
  final now = DateTime(2026, 12, 27);

  testWidgets('only a farmer with no slips or payments can be deleted from the list', (t) async {
    final c = AppController(repository: WebDhanRepository(store: FakeStore()));
    await c.initialize();
    Future<int> farmer(String n) => c.saveParty(Party(id: 0, name: n, type: PartyType.supplier, createdAt: now));
    Future<void> slip(int party) => c.saveTransaction(
      PaddyTransaction(
        id: 0,
        type: TransactionType.buying,
        slipNumber: 'S$party',
        date: now,
        partyId: party,
        varietyId: c.varieties.first.id,
        bags: 10,
        grossWeightKg: 400,
        netWeightKg: 400,
        payableWeightKg: 400,
        ratePerKg: 20,
        totalAmount: 8000,
        createdAt: now,
      ),
    );
    await farmer('Aaa');
    await slip(await farmer('Bbb'));
    await c.savePayment(
      PaymentRecord(id: 0, partyId: await farmer('Ccc'), date: now, amount: 100, direction: PaymentDirection.paid, createdAt: now),
    );
    await c.saveParty(Party(id: 0, name: 'Ddd', type: PartyType.supplier, openingBalance: -500, createdAt: now));

    t.view.physicalSize = const Size(412, 1000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: AppTheme.light(), home: FarmerListView(controller: c)));
    await t.pumpAndSettle();

    // Bbb has a slip, Ccc a payment and Ddd an old balance: no delete button.
    expect(find.byTooltip('Edit farmer'), findsNWidgets(4));
    expect(find.byTooltip('Delete farmer'), findsOneWidget);
    await t.tap(find.text('No records (1)'));
    await t.pumpAndSettle();
    expect(find.text('Aaa'), findsOneWidget);
    expect(find.text('Bbb'), findsNothing);

    await t.tap(find.byTooltip('Delete farmer'));
    await t.pumpAndSettle();
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(c.parties.length, 4);

    await t.tap(find.byTooltip('Delete farmer'));
    await t.pumpAndSettle();
    await t.tap(find.text('Delete'));
    await t.pumpAndSettle();
    expect(c.parties.map((p) => p.name), ['Bbb', 'Ccc', 'Ddd']);
    expect(c.transactions.length, 1);
    expect(c.payments.length, 1);
  });
}
