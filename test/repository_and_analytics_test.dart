import 'support/sample_data.dart';
import 'package:dhan_manager/data/repositories/dhan_repository.dart';
import 'package:dhan_manager/data/repositories/sqlite_dhan_repository.dart';
import 'package:dhan_manager/data/services/database_service.dart';
import 'package:dhan_manager/domain/models/analytics.dart';
import 'package:dhan_manager/domain/models/app_settings.dart';
import 'package:dhan_manager/domain/models/labour.dart';
import 'package:dhan_manager/domain/models/paddy_transaction.dart';
import 'package:dhan_manager/domain/models/paddy_variety.dart';
import 'package:dhan_manager/domain/models/party.dart';
import 'package:dhan_manager/domain/models/payment.dart';
import 'package:dhan_manager/domain/models/stock_adjustment.dart';
import 'package:dhan_manager/ui/core/utils/formatters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  final factory = databaseFactoryFfi;

  late Database db;
  late DhanRepository repo;

  setUp(() async {
    db = await factory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onConfigure: (d) => d.execute('PRAGMA foreign_keys = ON'),
        onCreate: DatabaseService.createSchema,
      ),
    );
    repo = SqliteDhanRepository(databaseService: DatabaseService(testDatabase: db));
  });

  tearDown(() async {
    await db.close();
  });

  test('seeds default paddy varieties on schema creation', () async {
    final snap = await repo.loadSnapshot();
    expect(snap.varieties.length, greaterThanOrEqualTo(5));
    expect(snap.varieties.any((v) => v.name == 'Basmati 1121'), isTrue);
    expect(snap.varieties.any((v) => v.name == 'PR-126'), isTrue);
  });

  test('computes accurate stock, party khata running balance, and daily averages', () async {
    final now = DateTime(2026, 12, 20, 10, 0);
    final prevDay = DateTime(2026, 12, 19, 10, 0);

    final varietyId = await repo.saveVariety(
      const PaddyVariety(id: 0, name: 'Test 1509', defaultBagWeightKg: 50),
    );
    final farmerId = await repo.saveParty(
      Party(
        id: 0,
        name: 'Kisan Singh',
        type: PartyType.supplier,
        openingBalance: -1000.0,
        createdAt: prevDay,
      ),
    );
    final millId = await repo.saveParty(
      Party(
        id: 0,
        name: 'Bharat Rice Mill',
        type: PartyType.buyer,
        createdAt: prevDay,
      ),
    );

    // Opening stock 500 kg @ Rs 30/kg
    await repo.saveStockAdjustment(
      StockAdjustment(
        id: 0,
        varietyId: varietyId,
        type: AdjustmentType.opening,
        date: prevDay,
        bags: 10,
        weightKg: 500,
        ratePerKg: 30,
        reason: 'Opening',
        createdAt: prevDay,
      ),
    );

    // Buy 1000 kg @ Rs 32/kg on prevDay (grain = 32000, labour = 500 -> total = 31500, paidNow = 10000)
    await repo.saveTransaction(
      PaddyTransaction(
        id: 0,
        type: TransactionType.buying,
        slipNumber: 'BUY-0001',
        date: prevDay,
        partyId: farmerId,
        varietyId: varietyId,
        bags: 20,
        grossWeightKg: 1010,
        tareWeightKg: 10,
        netWeightKg: 1000,
        moisturePercent: 15.0,
        payableWeightKg: 1000,
        ratePerKg: 32.0,
        grainAmount: 32000.0,
        labourCharge: 500.0,
        totalAmount: 31500.0,
        paidNowAmount: 10000.0,
        createdAt: prevDay,
      ),
    );

    // Load 600 kg @ Rs 36/kg on now (grain = 21600, freight = 1400 -> total = 23000, received = 5000)
    await repo.saveTransaction(
      PaddyTransaction(
        id: 0,
        type: TransactionType.loading,
        slipNumber: 'LOD-0001',
        date: now,
        partyId: millId,
        varietyId: varietyId,
        bags: 12,
        grossWeightKg: 606,
        tareWeightKg: 6,
        netWeightKg: 600,
        payableWeightKg: 600,
        ratePerKg: 36.0,
        grainAmount: 21600.0,
        freightCharge: 1400.0,
        totalAmount: 23000.0,
        paidNowAmount: 5000.0,
        createdAt: now,
      ),
    );

    // Shortage loss 20 kg
    await repo.saveStockAdjustment(
      StockAdjustment(
        id: 0,
        varietyId: varietyId,
        type: AdjustmentType.shortage,
        date: now,
        bags: 0,
        weightKg: 20,
        reason: 'Driage',
        createdAt: now,
      ),
    );

    // Pay farmer Rs 5,000 more
    await repo.savePayment(
      PaymentRecord(
        id: 0,
        partyId: farmerId,
        direction: PaymentDirection.paid,
        amount: 5000.0,
        date: now,
        mode: 'UPI',
        createdAt: now,
      ),
    );

    final snap = await repo.loadSnapshot();

    // Stock check: 500 opening + 1000 bought - 600 loaded - 20 shortage = 880 kg
    final stocks = DhanRepository.computeVarietyStocks(
      varieties: snap.varieties,
      transactions: snap.transactions,
      adjustments: snap.adjustments,
    );
    final s = stocks.firstWhere((v) => v.variety.id == varietyId);
    expect(s.availableKg, closeTo(880.0, 0.01));
    expect(s.availableBags, equals(18)); // 10 + 20 - 12

    // Weighted avg buying rate: (500*30 + 1000*32) / 1500 = 47000/1500 = 31.333...
    expect(s.avgBuyingRatePerKg, closeTo(31.3333, 0.01));

    // Party balance check:
    final summaries = DhanRepository.computePartySummaries(
      parties: snap.parties,
      transactions: snap.transactions,
      payments: snap.payments,
    );
    final farmerSummary = summaries.firstWhere((p) => p.party.id == farmerId);
    // Opening -1000 - buying 31500 + paidNow 10000 + payment 5000 = -17500 (To Pay 17500)
    expect(farmerSummary.netBalance, closeTo(-17500.0, 0.01));

    final millSummary = summaries.firstWhere((p) => p.party.id == millId);
    // Loading 23000 - received 5000 = +18000 (To Receive 18000)
    expect(millSummary.netBalance, closeTo(18000.0, 0.01));

    // Ledger running balance matches party summary
    final farmerLedger = DhanRepository.buildPartyLedger(
      party: farmerSummary.party,
      transactions: snap.transactions,
      payments: snap.payments,
      varietyNames: {for (final v in snap.varieties) v.id: v.name},
    );
    expect(farmerLedger.last.runningBalance, closeTo(-17500.0, 0.01));

    // Daily averages across the 2 active days
    final period = DhanRepository.computePeriodSummary(
      transactions: snap.transactions,
      start: prevDay,
      end: now,
    );
    expect(period.activeDays, equals(2));
    expect(period.avgDailyBuyingKg, closeTo(500.0, 0.01));
    expect(period.avgDailyLoadingKg, closeTo(300.0, 0.01));
    expect(period.avgBuyingRatePerKg, closeTo(32.0, 0.01));
    expect(period.avgLoadingRatePerKg, closeTo(36.0, 0.01));
    expect(period.avgMoisturePercent, closeTo(15.0, 0.01));
    expect(period.avgMarginPerKg, closeTo(4.0, 0.01));

    // Prevent deleting parties or varieties that have records
    expect(await repo.deleteParty(farmerId), isFalse);
    expect(await repo.deleteVariety(varietyId), isFalse);
  });

  test('sample seeding and JSON backup/restore roundtrip', () async {
    await repo.saveSettings(
      const AppSettings(
        businessName: 'Sharma Mandi Traders',
        ownerName: 'Vinod Sharma',
        phone: '9999900000',
        defaultBagWeightKg: 40,
        defaultBardanaKgPerBag: 0.6,
      ),
    );
    await SampleDataSeeder.seedDemoData(db);
    final before = await repo.loadSnapshot();
    expect(before.parties.length, greaterThanOrEqualTo(5));
    expect(before.transactions.length, greaterThanOrEqualTo(9));

    final backup = await repo.exportAllData();
    await repo.clearAllData();
    final emptySnap = await repo.loadSnapshot();
    expect(emptySnap.parties, isEmpty);
    expect(emptySnap.transactions, isEmpty);

    await repo.restoreAllData(backup);
    final restored = await repo.loadSnapshot();
    expect(restored.parties.length, equals(before.parties.length));
    expect(restored.transactions.length, equals(before.transactions.length));
    expect(restored.payments.length, equals(before.payments.length));
    expect(restored.settings.businessName, equals('Sharma Mandi Traders'));
    expect(restored.settings.defaultBagWeightKg, equals(40.0));
  });

  test('per-bag cuts: 50 bags x 40.2 kg with 200g dhalta, 700g bori, 300g labour pays 39 kg/bag', () {
    final payable = PaddyTransaction.payableAfterBagCuts(
      grossKg: 50 * 40.2,
      bags: 50,
      dhaltaKgPerBag: 0.2,
      boriKgPerBag: 0.7,
      labourKgPerBag: 0.3,
    );
    expect(payable, closeTo(1950.0, 0.001));
    expect(payable / 50, closeTo(39.0, 0.001));
    // An extra % cut applies after the per-bag cuts.
    expect(
      PaddyTransaction.payableAfterBagCuts(grossKg: 2010, bags: 50, boriKgPerBag: 0.7, extraCutPercent: 1),
      closeTo((2010 - 35) * 0.99, 0.001),
    );
  });

  test('saves per-bag cuts and payment due date, and finds the next farmer payment date', () async {
    final day1 = DateTime(2026, 12, 1, 10);
    final day2 = DateTime(2026, 12, 5, 10);
    final varietyId = await repo.saveVariety(const PaddyVariety(id: 0, name: 'Cut Test', defaultBagWeightKg: 40));
    final farmerId = await repo.saveParty(
      Party(id: 0, name: 'Ram Lal', type: PartyType.supplier, createdAt: day1),
    );

    PaddyTransaction buy(String slip, DateTime date, DateTime due) {
      const bags = 50;
      const gross = 2010.0;
      final payable = PaddyTransaction.payableAfterBagCuts(
        grossKg: gross,
        bags: bags,
        dhaltaKgPerBag: 0.2,
        boriKgPerBag: 0.7,
        labourKgPerBag: 0.3,
      );
      return PaddyTransaction(
        id: 0,
        type: TransactionType.buying,
        slipNumber: slip,
        date: date,
        partyId: farmerId,
        varietyId: varietyId,
        bags: bags,
        grossWeightKg: gross,
        tareWeightKg: bags * 0.7,
        netWeightKg: gross - bags * 0.7,
        dhaltaKgPerBag: 0.2,
        boriKgPerBag: 0.7,
        labourKgPerBag: 0.3,
        payableWeightKg: payable,
        ratePerKg: 20,
        grainAmount: payable * 20,
        totalAmount: payable * 20, // 39,000 per slip
        paymentMode: 'Credit',
        paymentDueDate: due,
        createdAt: date,
      );
    }

    await repo.saveTransaction(buy('B-1', day1, DateTime(2026, 12, 15)));
    await repo.saveTransaction(buy('B-2', day2, DateTime(2026, 12, 20)));

    var snap = await repo.loadSnapshot();
    final saved = snap.transactions.firstWhere((t) => t.slipNumber == 'B-1');
    expect(saved.dhaltaKgPerBag, closeTo(0.2, 1e-9));
    expect(saved.boriKgPerBag, closeTo(0.7, 1e-9));
    expect(saved.labourKgPerBag, closeTo(0.3, 1e-9));
    expect(saved.payableWeightKg, closeTo(1950, 1e-6));
    expect(saved.netWeightKg, closeTo(1975, 1e-6)); // stock = gross - bori
    expect(saved.paymentDueDate, DateTime(2026, 12, 15));

    List<PaymentDue> dues() {
      final summaries = DhanRepository.computePartySummaries(
        parties: snap.parties,
        transactions: snap.transactions,
        payments: snap.payments,
      );
      return DhanRepository.computePaymentDues(summaries: summaries, transactions: snap.transactions);
    }

    var d = dues().single;
    expect(d.isPayable, isTrue);
    expect(d.amountDue, closeTo(78000, 0.01));
    expect(d.dueDate, DateTime(2026, 12, 15));
    expect(d.unpaidSlipCount, 2);

    // Paying off the older slip moves the next due date to the newer slip.
    await repo.savePayment(PaymentRecord(
      id: 0,
      partyId: farmerId,
      direction: PaymentDirection.paid,
      amount: 39000,
      date: DateTime(2026, 12, 14),
      createdAt: DateTime(2026, 12, 14),
    ));
    snap = await repo.loadSnapshot();
    d = dues().single;
    expect(d.amountDue, closeTo(39000, 0.01));
    expect(d.dueDate, DateTime(2026, 12, 20));
    expect(d.unpaidSlipCount, 1);

    // Fully paid: no dues left.
    await repo.savePayment(PaymentRecord(
      id: 0,
      partyId: farmerId,
      direction: PaymentDirection.paid,
      amount: 39000,
      date: DateTime(2026, 12, 19),
      createdAt: DateTime(2026, 12, 19),
    ));
    snap = await repo.loadSnapshot();
    expect(dues(), isEmpty);
  });

  test('upgrades a version 1 database by adding the new columns', () async {
    final old = await factory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    await old.execute('CREATE TABLE transactions (id INTEGER PRIMARY KEY, notes TEXT)');
    await DatabaseService.upgradeSchema(old, 1, 2);
    final cols = (await old.rawQuery('PRAGMA table_info(transactions)')).map((r) => r['name']).toSet();
    expect(cols, containsAll(['dhalta_kg_per_bag', 'bori_kg_per_bag', 'labour_kg_per_bag', 'payment_due_date']));
    await old.close();
  });

  test('default settings use 200g dhalta, 700g bori, 300g labour and 15 payment days', () {
    const s = AppSettings();
    expect(s.defaultDhaltaKgPerBag, 0.2);
    expect(s.defaultBardanaKgPerBag, 0.7);
    expect(s.defaultLabourKgPerBag, 0.3);
    expect(s.defaultPaymentDays, 15);
    final round = AppSettings.fromKeyValueMap(s.copyWith(defaultPaymentDays: 30).toKeyValueMap());
    expect(round.defaultPaymentDays, 30);
    expect(round.defaultLabourKgPerBag, 0.3);
  });

  test('labour wage: 100 qtl weighed x 1.5 kg x Rs 22/kg = Rs 3,300', () {
    expect(
      LabourWage.calculate(quintals: 100, kgPerQuintal: 1.5, paddyRatePerKg: 22),
      closeTo(3300, 1e-9),
    );
    expect(LabourWage.calculate(quintals: 0, kgPerQuintal: 1.5, paddyRatePerKg: 22), 0);
  });

  test('daily weighing, labour wages, payments and dues are stored and summed', () async {
    final day = DateTime(2026, 12, 21, 11);
    final varietyId = await repo.saveVariety(const PaddyVariety(id: 0, name: 'Labour Test', defaultBagWeightKg: 40));
    final farmerId = await repo.saveParty(Party(id: 0, name: 'Kisan', type: PartyType.supplier, createdAt: day));
    // Two buying slips that day: 2,010 kg @ Rs 22 and 990 kg @ Rs 25.
    for (final (slip, gross, rate) in [('B-1', 2010.0, 22.0), ('B-2', 990.0, 25.0)]) {
      await repo.saveTransaction(PaddyTransaction(
        id: 0,
        type: TransactionType.buying,
        slipNumber: slip,
        date: day,
        partyId: farmerId,
        varietyId: varietyId,
        bags: 10,
        grossWeightKg: gross,
        netWeightKg: gross,
        payableWeightKg: gross,
        ratePerKg: rate,
        totalAmount: gross * rate,
        createdAt: day,
      ));
    }
    var snap = await repo.loadSnapshot();
    final weigh = DhanRepository.computeDailyWeighing(day: DateTime(2026, 12, 21), transactions: snap.transactions);
    expect(weigh.buyingQuintals, closeTo(30, 1e-9));
    expect(weigh.avgBuyingRatePerKg, closeTo((2010 * 22 + 990 * 25) / 3000, 1e-9));
    expect(DhanRepository.computeDailyWeighing(day: DateTime(2026, 12, 20), transactions: snap.transactions).slipCount, 0);

    final ramu = await repo.saveLabourer(Labourer(id: 0, name: 'Ramu', phone: '9876543210', village: 'Rampur', createdAt: day));
    final shyam = await repo.saveLabourer(
      Labourer(id: 0, name: 'Shyam', village: 'Rampur', openingDue: 500, createdAt: day),
    );
    final wage = LabourWage.calculate(quintals: 30, kgPerQuintal: 1.5, paddyRatePerKg: 23);
    expect(wage, closeTo(1035, 1e-9));
    // Split equally between two labourers; Ramu paid the same day, Shyam not.
    for (final id in [ramu, shyam]) {
      await repo.saveLabourWage(LabourWage(
        id: 0,
        labourerId: id,
        date: day,
        quintals: 15,
        kgPerQuintal: 1.5,
        paddyRatePerKg: 23,
        amount: wage / 2,
        createdAt: day,
      ));
    }
    await repo.saveLabourPayment(LabourPayment(id: 0, labourerId: ramu, date: day, amount: wage / 2, createdAt: day));

    snap = await repo.loadSnapshot();
    expect(snap.labourers.length, 2);
    expect(snap.labourWages.length, 2);
    expect(snap.labourPayments.length, 1);
    expect(snap.labourers.firstWhere((l) => l.id == ramu).phone, '9876543210');

    final sums = DhanRepository.computeLabourerSummaries(
      labourers: snap.labourers,
      wages: snap.labourWages,
      payments: snap.labourPayments,
    );
    final r = sums.firstWhere((x) => x.labourer.id == ramu);
    final sh = sums.firstWhere((x) => x.labourer.id == shyam);
    expect(r.due, closeTo(0, 1e-9));
    expect(r.workDays, 1);
    expect(sh.due, closeTo(500 + 517.5, 1e-9));
    expect(sh.totalQuintals, closeTo(15, 1e-9));

    // A labourer with entries cannot be deleted; backup/restore keeps labour data.
    expect(await repo.deleteLabourer(ramu), isFalse);
    final backup = await repo.exportAllData();
    await repo.clearAllData();
    expect((await repo.loadSnapshot()).labourers, isEmpty);
    await repo.restoreAllData(backup);
    final restored = await repo.loadSnapshot();
    expect(restored.labourers.length, 2);
    expect(restored.labourWages.length, 2);
    expect(restored.labourPayments.length, 1);
  });

  test('mobile number check accepts 10-digit Indian numbers', () {
    expect(AppFormat.mobileError(''), isNull);
    expect(AppFormat.mobileError('98765 43210'), isNull);
    expect(AppFormat.mobileError('+919876543210'), isNull);
    expect(AppFormat.mobileError('12345'), isNotNull);
    expect(AppFormat.mobileError('1234567890'), isNotNull);
  });

  test('variety-wise daily average buying rate is weighted by payable weight', () {
    final d1 = DateTime(2026, 12, 20, 9);
    final d2 = DateTime(2026, 12, 21, 9);
    var nextId = 1;
    PaddyTransaction buy(DateTime date, int variety, double kg, double rate, {int bags = 10}) => PaddyTransaction(
          id: nextId++,
          type: TransactionType.buying,
          slipNumber: 'S$nextId',
          date: date,
          partyId: 1,
          varietyId: variety,
          bags: bags,
          grossWeightKg: kg,
          netWeightKg: kg,
          payableWeightKg: kg,
          ratePerKg: rate,
          grainAmount: kg * rate,
          totalAmount: kg * rate,
          createdAt: date,
        );
    final txs = [
      // Day 1, variety 1 (1121): 1,000 kg @ 38 and 3,000 kg @ 40 -> 39.50
      buy(d1, 1, 1000, 38),
      buy(d1, 1, 3000, 40),
      // Day 1, variety 2 (PR-126): 2,000 kg @ 22
      buy(d1, 2, 2000, 22),
      // Day 2, variety 1: 1,000 kg @ 41
      buy(d2, 1, 1000, 41),
      // A loading slip must be ignored.
      buy(d2, 1, 5000, 50).copyWith(type: TransactionType.loading),
    ];
    final r = DhanRepository.computeVarietyBuyingRates(
      transactions: txs,
      varietyNames: {1: '1121', 2: 'PR-126'},
      start: DateTime(2026, 12, 20),
      end: DateTime(2026, 12, 21),
    );

    expect(r.daily.length, 3);
    // Newest day first.
    expect(r.daily.first.day, DateTime(2026, 12, 21));
    final d1v1 = r.daily.firstWhere((x) => x.day == DateTime(2026, 12, 20) && x.varietyId == 1);
    expect(d1v1.avgRatePerKg, closeTo(39.5, 1e-9));
    expect(d1v1.avgRatePerQuintal, closeTo(3950, 1e-9));
    expect(d1v1.minRatePerKg, 38);
    expect(d1v1.maxRatePerKg, 40);
    expect(d1v1.slips, 2);
    expect(d1v1.quintals, closeTo(40, 1e-9));
    final d1v2 = r.daily.firstWhere((x) => x.day == DateTime(2026, 12, 20) && x.varietyId == 2);
    expect(d1v2.avgRatePerKg, closeTo(22, 1e-9));
    expect(d1v2.hasRateSpread, isFalse);

    // Period: variety 1 = (38,000 + 120,000 + 41,000) / 5,000 kg = 39.80
    final p1 = r.period.firstWhere((x) => x.varietyId == 1);
    expect(p1.avgRatePerKg, closeTo(39.8, 1e-9));
    expect(p1.slips, 3);
    expect(r.period.first.varietyId, 1); // most quantity first

    // Date range filters slips.
    final onlyDay2 = DhanRepository.computeVarietyBuyingRates(
      transactions: txs,
      varietyNames: {1: '1121', 2: 'PR-126'},
      start: DateTime(2026, 12, 21),
      end: DateTime(2026, 12, 21),
    );
    expect(onlyDay2.period.single.avgRatePerKg, closeTo(41, 1e-9));
  });

  test('variety stock average = purchase amount / purchase quintals', () {
    final d = DateTime(2026, 12, 20);
    PaddyTransaction tx(int id, TransactionType type, double net, double payable, double rate, int bags) =>
        PaddyTransaction(
          id: id,
          type: type,
          slipNumber: 'S$id',
          date: d,
          partyId: 1,
          varietyId: 1,
          bags: bags,
          grossWeightKg: net,
          netWeightKg: net,
          payableWeightKg: payable,
          ratePerKg: rate,
          grainAmount: payable * rate,
          totalAmount: payable * rate,
          createdAt: d,
        );
    final stocks = DhanRepository.computeVarietyStocks(
      varieties: const [PaddyVariety(id: 1, name: 'PR-126', defaultBagWeightKg: 40)],
      transactions: [
        // 50 bags: stock 1,975 kg, paid on 1,950 kg @ 22 = 42,900
        tx(1, TransactionType.buying, 1975, 1950, 22, 50),
        // 1,050 kg paid @ 24 = 25,200
        tx(2, TransactionType.buying, 1060, 1050, 24, 27),
        tx(3, TransactionType.loading, 1000, 1000, 26, 25),
      ],
      adjustments: const [],
    );
    final s = stocks.single;
    expect(s.purchaseQuintals, closeTo(30, 1e-9));
    expect(s.purchaseAmount, closeTo(68100, 1e-9));
    expect(s.avgPurchaseRatePerQuintal, closeTo(2270, 1e-9)); // 68,100 / 30 qtl
    expect(s.availableKg, closeTo(2035, 1e-9)); // 1975 + 1060 - 1000
    expect(s.availableBags, 52);
    expect(s.loadedQuintals, closeTo(10, 1e-9));
  });

  test('variety stock register carries closing stock into next day', () {
    final d1 = DateTime(2026, 12, 19, 10);
    final d2 = DateTime(2026, 12, 20, 11);
    PaddyTransaction tx(int id, DateTime date, TransactionType type, int variety, double kg, int bags, double rate) =>
        PaddyTransaction(
          id: id,
          type: type,
          slipNumber: 'S$id',
          date: date,
          partyId: 7,
          varietyId: variety,
          bags: bags,
          grossWeightKg: kg,
          netWeightKg: kg,
          payableWeightKg: kg - bags,
          ratePerKg: rate,
          grainAmount: (kg - bags) * rate,
          totalAmount: (kg - bags) * rate,
          createdAt: date,
        );
    final days = DhanRepository.buildVarietyStockRegister(
      varietyId: 1,
      transactions: [
        tx(1, d1, TransactionType.buying, 1, 2000, 50, 22),
        tx(2, d1, TransactionType.buying, 2, 9999, 99, 30), // other variety: ignored
        tx(3, d2, TransactionType.loading, 1, 1500, 37, 25),
        tx(4, d2, TransactionType.buying, 1, 1000, 25, 23),
      ],
      adjustments: [
        StockAdjustment(
          id: 1,
          varietyId: 1,
          type: AdjustmentType.shortage,
          date: d2,
          bags: 0,
          weightKg: 20,
          reason: 'driage',
          createdAt: d2,
        ),
      ],
      partyNames: {7: 'Ram Lal'},
    );
    expect(days.length, 2);
    final first = days.last; // oldest
    expect(first.openingKg, 0);
    expect(first.inKg, 2000);
    expect(first.closingKg, 2000);
    expect(first.closingBags, 50);
    expect(first.avgPurchasePerQuintal, closeTo(2200, 1e-9));
    final second = days.first;
    expect(second.openingKg, 2000);
    expect(second.inKg, 1000);
    expect(second.outKg, 1500);
    expect(second.adjustKg, -20);
    expect(second.closingKg, 1480);
    expect(second.closingBags, 38);
    expect(second.entries.length, 3);
    expect(second.entries.any((e) => e.label == 'Ram Lal' && e.isLoading), isTrue);
  });

  test('loose weight: only bori + labour cut once, no dhalta', () {
    // 25 bags x 35.2 kg = 880 kg + 12 kg loose = 892 kg gross.
    final payable = PaddyTransaction.payableAfterBagCuts(
      grossKg: 892,
      bags: 25,
      dhaltaKgPerBag: 0.2,
      boriKgPerBag: 0.7,
      labourKgPerBag: 0.3,
      looseKg: 12,
    );
    // Bags: 880 - 25 x 1.2 = 850. Loose: 12 - 0.7 - 0.3 = 11. Total 861.
    expect(payable, closeTo(861, 1e-9));
    // No loose: unchanged rule.
    expect(
      PaddyTransaction.payableAfterBagCuts(grossKg: 2010, bags: 50, dhaltaKgPerBag: 0.2, boriKgPerBag: 0.7, labourKgPerBag: 0.3),
      closeTo(1950, 1e-9),
    );
    final tx = PaddyTransaction(
      id: 1,
      type: TransactionType.buying,
      slipNumber: 'B1',
      date: DateTime(2026, 12, 21),
      partyId: 1,
      varietyId: 1,
      bags: 25,
      grossWeightKg: 892,
      looseWeightKg: 12,
      tareWeightKg: 26 * 0.7,
      netWeightKg: 892 - 26 * 0.7,
      boriKgPerBag: 0.7,
      labourKgPerBag: 0.3,
      dhaltaKgPerBag: 0.2,
      payableWeightKg: payable,
      ratePerKg: 24,
      totalAmount: payable * 24,
      createdAt: DateTime(2026, 12, 21),
    );
    expect(tx.boriCount, 26);
    expect(tx.grossKgPerBag, closeTo(35.2, 1e-9));
    expect(tx.labourCutKg, closeTo(7.8, 1e-9));
    final back = PaddyTransaction.fromMap(tx.toMap());
    expect(back.looseWeightKg, 12);
  });

  test('labour 1.5% of farmer amount: default, saved and restored', () {
    expect(const AppSettings().buyingLabourPercent, 1.5);
    final back = AppSettings.fromKeyValueMap(
      const AppSettings(buyingLabourPercent: 2).toKeyValueMap(),
    );
    expect(back.buyingLabourPercent, 2);

    // Ramdas Yadav: 1,803 kg x Rs 45 = 81,135; labour 1.5% = 1,217.03.
    const grain = 1803 * 45.0;
    final labour = grain * 1.5 / 100;
    expect(labour, closeTo(1217.025, 1e-9));
    final tx = PaddyTransaction(
      id: 2,
      type: TransactionType.buying,
      slipNumber: 'BUY-0002',
      date: DateTime(2026, 12, 21),
      partyId: 1,
      varietyId: 1,
      bags: 46,
      grossWeightKg: 1859.2,
      netWeightKg: 1826.3,
      payableWeightKg: 1803,
      ratePerKg: 45,
      grainAmount: grain,
      labourCharge: labour,
      labourPercent: 1.5,
      totalAmount: grain - labour,
      createdAt: DateTime(2026, 12, 21),
    );
    final r = PaddyTransaction.fromMap(tx.toMap());
    expect(r.labourPercent, 1.5);
    expect(r.totalAmount, closeTo(79917.975, 1e-6));
  });
}
