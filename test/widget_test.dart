import 'support/sample_data.dart';
import 'package:dhan_manager/app.dart';
import 'package:dhan_manager/data/repositories/sqlite_dhan_repository.dart';
import 'package:dhan_manager/data/services/database_service.dart';
import 'package:dhan_manager/ui/features/app_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  testWidgets('renders Dhan Manager dashboard and navigates all 6 tabs', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late Database db;
    late AppController controller;

    await tester.runAsync(() async {
      db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 1,
          onConfigure: (d) => d.execute('PRAGMA foreign_keys = ON'),
          onCreate: DatabaseService.createSchema,
        ),
      );
      final repo = SqliteDhanRepository(databaseService: DatabaseService(testDatabase: db));
      await SampleDataSeeder.seedDemoData(db);
      controller = AppController(repository: repo);
      await controller.initialize();
    });

    addTearDown(() async {
      await tester.runAsync(() async {
        await db.close();
      });
    });

    await tester.pumpWidget(DhanManagerApp(controller: controller, requireSignIn: false));
    await tester.pumpAndSettle();

    expect(find.text('Dhan Manager'), findsOneWidget);
    expect(find.text('CURRENT PADDY STOCK'), findsOneWidget);

    await tester.tap(find.text('Records'));
    await tester.pumpAndSettle();
    expect(find.text('Buying & Loading'), findsOneWidget);

    await tester.tap(find.text('Stock'));
    await tester.pumpAndSettle();
    expect(find.text('Godown Stock'), findsOneWidget);

    await tester.tap(find.text('Parties'));
    await tester.pumpAndSettle();
    expect(find.text('Parties & Khata'), findsOneWidget);

    await tester.tap(find.text('Farmer List'));
    await tester.pumpAndSettle();
    expect(find.text('Add Farmer'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Labour'));
    await tester.pumpAndSettle();
    expect(find.text('Labour & Wages'), findsOneWidget);
    expect(find.text('Labour Due'), findsOneWidget);

    await tester.tap(find.text('Reports'));
    await tester.pumpAndSettle();
    expect(find.text('Daily Averages'), findsOneWidget);
  });
}
