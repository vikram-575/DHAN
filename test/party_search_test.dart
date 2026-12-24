import 'package:dhan_manager/data/repositories/web_dhan_repository.dart';
import 'package:dhan_manager/domain/models/party.dart';
import 'package:dhan_manager/ui/core/theme/app_theme.dart';
import 'package:dhan_manager/ui/core/widgets/loading_view.dart';
import 'package:dhan_manager/ui/features/app_controller.dart';
import 'package:dhan_manager/ui/features/parties/party_search_field.dart';
import 'package:dhan_manager/ui/features/records/buying_form_sheet.dart';
import 'package:dhan_manager/ui/features/shell/app_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'web_repository_test.dart' show FakeStore;

Party person(String name, String village, {int id = 0, String phone = ''}) => Party(
  id: id,
  name: name,
  type: PartyType.supplier,
  village: village,
  phone: phone,
  createdAt: DateTime(2026),
);

void main() {
  test('search matches name, village and mobile; names first', () {
    final all = [
      person('Mohan Lal', 'Rampur', id: 1, phone: '9876543210'),
      person('Ramdas Yadav', 'Sirsa', id: 2),
      person('Ramdas Yadav', 'Rampur', id: 3),
    ];
    List<int> ids(String q) => searchParties(all, q).map((p) => p.id).toList();
    expect(ids('ram'), [2, 3, 1]);
    expect(ids('ramdas rampur'), [3]);
    expect(ids('YADAV'), [2, 3]);
    expect(ids('98765'), [1]);
    expect(ids('xyz'), isEmpty);
    expect(ids('  '), [1, 2, 3]);
  });

  late AppController controller;

  Future<void> openForm(WidgetTester tester) async {
    // The test font is about twice as wide as the real one.
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    controller = AppController(repository: WebDhanRepository(store: FakeStore()));
    await controller.initialize();
    await controller.saveParty(person('Aman', 'Kheri'));
    await controller.saveParty(person('Ramdas Yadav', 'Rampur', phone: '9876543210'));
    await controller.saveParty(person('Ramdas Yadav', 'Sirsa'));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (c) => TextButton(onPressed: () => showBuyingFormSheet(c, controller), child: const Text('open')),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Finder field() => find.descendant(of: find.byType(PartySearchField), matching: find.byType(TextFormField));
  String fieldText(WidgetTester t) => t.widget<TextFormField>(field()).controller!.text;
  int? picked(WidgetTester t) => t.widget<PartySearchField>(find.byType(PartySearchField)).selectedId;

  testWidgets('new slip starts empty; typing suggests farmers with village', (tester) async {
    await openForm(tester);
    expect(picked(tester), isNull);
    await tester.enterText(field(), 'ramd');
    await tester.pumpAndSettle();
    expect(find.text('Rampur  •  9876543210'), findsOneWidget);
    expect(find.text('Sirsa'), findsOneWidget);
    expect(find.text('Aman'), findsNothing);

    await tester.tap(find.text('Sirsa'));
    await tester.pumpAndSettle();
    expect(fieldText(tester), 'Ramdas Yadav, Sirsa');
    expect(picked(tester), controller.parties.firstWhere((p) => p.village == 'Sirsa').id);

    // Changing to another person, then changing the text, never keeps the old one.
    await tester.enterText(field(), 'aman');
    await tester.pumpAndSettle();
    expect(picked(tester), controller.parties.firstWhere((p) => p.name == 'Aman').id);
    await tester.enterText(field(), 'ramdas yadav');
    await tester.pumpAndSettle();
    expect(picked(tester), isNull, reason: 'two people have this name');
  });

  testWidgets('add new opens with the typed name, warns of same name, and picks the new farmer', (tester) async {
    await openForm(tester);
    await tester.enterText(field(), 'Ramdas');
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Add new farmer "Ramdas"'));
    await tester.pumpAndSettle();
    expect(find.text('Already in your list: tap to use'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Party / Farmer / Mill Name *'), 'Sohan');
    await tester.enterText(find.widgetWithText(TextFormField, 'Village / City'), 'Kheri');
    await tester.pumpAndSettle();
    expect(find.text('Already in your list: tap to use'), findsNothing);
    await tester.tap(find.text('Save Party'));
    await tester.pumpAndSettle();
    expect(fieldText(tester), 'Sohan, Kheri');
    expect(picked(tester), controller.parties.firstWhere((p) => p.name == 'Sohan').id);
  });

  testWidgets('tapping an existing farmer in the add form uses that farmer', (tester) async {
    await openForm(tester);
    await tester.tap(find.byTooltip('Add new farmer/supplier'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Party / Farmer / Mill Name *'), 'Ama');
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PartySuggestionTile));
    await tester.pumpAndSettle();
    expect(fieldText(tester), 'Aman, Kheri');
    expect(controller.parties.length, 3);
  });

  testWidgets('loading screen shows until the data is there', (tester) async {
    final c = AppController(repository: WebDhanRepository(store: FakeStore()));
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: AppShell(controller: c)));
    expect(find.byType(LoadingView), findsOneWidget);
    await c.initialize();
    await tester.pumpAndSettle();
    expect(find.byType(LoadingView), findsNothing);
  });
}
