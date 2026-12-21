import 'package:sqflite/sqflite.dart';

import '../../domain/models/app_settings.dart';
import '../../domain/models/labour.dart';
import '../../domain/models/paddy_transaction.dart';
import '../../domain/models/paddy_variety.dart';
import '../../domain/models/party.dart';
import '../../domain/models/payment.dart';
import '../../domain/models/stock_adjustment.dart';
import '../services/database_service.dart';
import 'dhan_repository.dart';

class SqliteDhanRepository implements DhanRepository {
  SqliteDhanRepository({required DatabaseService databaseService})
      : _databaseService = databaseService;

  final DatabaseService _databaseService;

  Future<Database> get _db => _databaseService.database;

  @override
  Future<DhanSnapshot> loadSnapshot() async {
    final db = await _db;
    final partyRows = await db.query('parties', orderBy: 'name COLLATE NOCASE ASC');
    final varietyRows = await db.query('varieties', orderBy: 'name COLLATE NOCASE ASC');
    final txRows = await db.query('transactions', orderBy: 'date DESC, id DESC');
    final payRows = await db.query('payments', orderBy: 'date DESC, id DESC');
    final adjRows = await db.query('stock_adjustments', orderBy: 'date DESC, id DESC');
    final setRows = await db.query('settings');
    final labourerRows = await db.query('labourers', orderBy: 'name COLLATE NOCASE ASC');
    final wageRows = await db.query('labour_wages', orderBy: 'date DESC, id DESC');
    final lpayRows = await db.query('labour_payments', orderBy: 'date DESC, id DESC');

    final settingsMap = <String, String>{
      for (final row in setRows) (row['key'] as String): (row['value'] as String?) ?? '',
    };

    return DhanSnapshot(
      parties: partyRows.map(Party.fromMap).toList(),
      varieties: varietyRows.map(PaddyVariety.fromMap).toList(),
      transactions: txRows.map(PaddyTransaction.fromMap).toList(),
      payments: payRows.map(PaymentRecord.fromMap).toList(),
      adjustments: adjRows.map(StockAdjustment.fromMap).toList(),
      settings: AppSettings.fromKeyValueMap(settingsMap),
      labourers: labourerRows.map(Labourer.fromMap).toList(),
      labourWages: wageRows.map(LabourWage.fromMap).toList(),
      labourPayments: lpayRows.map(LabourPayment.fromMap).toList(),
    );
  }

  @override
  Future<int> saveParty(Party party) async {
    final db = await _db;
    if (party.id == 0) {
      return db.insert('parties', party.toMap(includeId: false));
    }
    await db.update('parties', party.toMap(includeId: false), where: 'id = ?', whereArgs: [party.id]);
    return party.id;
  }

  @override
  Future<bool> deleteParty(int partyId) async {
    final db = await _db;
    final txCount = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM transactions WHERE party_id = ?', [partyId]),
        ) ??
        0;
    final payCount = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM payments WHERE party_id = ?', [partyId]),
        ) ??
        0;
    if (txCount > 0 || payCount > 0) return false;
    await db.delete('parties', where: 'id = ?', whereArgs: [partyId]);
    return true;
  }

  @override
  Future<int> saveVariety(PaddyVariety variety) async {
    final db = await _db;
    if (variety.id == 0) {
      return db.insert('varieties', variety.toMap(includeId: false));
    }
    await db.update('varieties', variety.toMap(includeId: false), where: 'id = ?', whereArgs: [variety.id]);
    return variety.id;
  }

  @override
  Future<bool> deleteVariety(int varietyId) async {
    final db = await _db;
    final txCount = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM transactions WHERE variety_id = ?', [varietyId]),
        ) ??
        0;
    final adjCount = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM stock_adjustments WHERE variety_id = ?', [varietyId]),
        ) ??
        0;
    if (txCount > 0 || adjCount > 0) return false;
    await db.delete('varieties', where: 'id = ?', whereArgs: [varietyId]);
    return true;
  }

  @override
  Future<int> saveTransaction(PaddyTransaction tx) async {
    final db = await _db;
    if (tx.id == 0) {
      return db.insert('transactions', tx.toMap(includeId: false));
    }
    await db.update('transactions', tx.toMap(includeId: false), where: 'id = ?', whereArgs: [tx.id]);
    return tx.id;
  }

  @override
  Future<void> deleteTransaction(int id) async {
    final db = await _db;
    await db.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<int> savePayment(PaymentRecord payment) async {
    final db = await _db;
    if (payment.id == 0) {
      return db.insert('payments', payment.toMap(includeId: false));
    }
    await db.update('payments', payment.toMap(includeId: false), where: 'id = ?', whereArgs: [payment.id]);
    return payment.id;
  }

  @override
  Future<void> deletePayment(int id) async {
    final db = await _db;
    await db.delete('payments', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<int> saveStockAdjustment(StockAdjustment adj) async {
    final db = await _db;
    if (adj.id == 0) {
      return db.insert('stock_adjustments', adj.toMap(includeId: false));
    }
    await db.update('stock_adjustments', adj.toMap(includeId: false), where: 'id = ?', whereArgs: [adj.id]);
    return adj.id;
  }

  @override
  Future<void> deleteStockAdjustment(int id) async {
    final db = await _db;
    await db.delete('stock_adjustments', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<void> saveSettings(AppSettings settings) async {
    final db = await _db;
    final map = settings.toKeyValueMap();
    await db.transaction((txn) async {
      for (final entry in map.entries) {
        await txn.insert(
          'settings',
          {'key': entry.key, 'value': entry.value},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  @override
  Future<int> saveLabourer(Labourer labourer) async {
    final db = await _db;
    if (labourer.id == 0) return db.insert('labourers', labourer.toMap(includeId: false));
    await db.update('labourers', labourer.toMap(includeId: false), where: 'id = ?', whereArgs: [labourer.id]);
    return labourer.id;
  }

  @override
  Future<bool> deleteLabourer(int labourerId) async {
    final db = await _db;
    final used = (Sqflite.firstIntValue(
              await db.rawQuery('SELECT COUNT(*) FROM labour_wages WHERE labourer_id = ?', [labourerId]),
            ) ??
            0) +
        (Sqflite.firstIntValue(
              await db.rawQuery('SELECT COUNT(*) FROM labour_payments WHERE labourer_id = ?', [labourerId]),
            ) ??
            0);
    if (used > 0) return false;
    await db.delete('labourers', where: 'id = ?', whereArgs: [labourerId]);
    return true;
  }

  @override
  Future<int> saveLabourWage(LabourWage wage) async {
    final db = await _db;
    if (wage.id == 0) return db.insert('labour_wages', wage.toMap(includeId: false));
    await db.update('labour_wages', wage.toMap(includeId: false), where: 'id = ?', whereArgs: [wage.id]);
    return wage.id;
  }

  @override
  Future<void> deleteLabourWage(int id) async {
    final db = await _db;
    await db.delete('labour_wages', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<int> saveLabourPayment(LabourPayment payment) async {
    final db = await _db;
    if (payment.id == 0) return db.insert('labour_payments', payment.toMap(includeId: false));
    await db.update('labour_payments', payment.toMap(includeId: false), where: 'id = ?', whereArgs: [payment.id]);
    return payment.id;
  }

  @override
  Future<void> deleteLabourPayment(int id) async {
    final db = await _db;
    await db.delete('labour_payments', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<Map<String, Object?>> exportAllData() async {
    final db = await _db;
    return {
      'app': 'Dhan Manager',
      'version': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'parties': await db.query('parties', orderBy: 'id ASC'),
      'varieties': await db.query('varieties', orderBy: 'id ASC'),
      'transactions': await db.query('transactions', orderBy: 'id ASC'),
      'payments': await db.query('payments', orderBy: 'id ASC'),
      'stock_adjustments': await db.query('stock_adjustments', orderBy: 'id ASC'),
      'settings': await db.query('settings', orderBy: 'key ASC'),
      'labourers': await db.query('labourers', orderBy: 'id ASC'),
      'labour_wages': await db.query('labour_wages', orderBy: 'id ASC'),
      'labour_payments': await db.query('labour_payments', orderBy: 'id ASC'),
    };
  }

  @override
  Future<void> restoreAllData(Map<String, Object?> payload) async {
    final parties = _castRowList(payload['parties']);
    final varieties = _castRowList(payload['varieties']);
    final transactions = _castRowList(payload['transactions']);
    final payments = _castRowList(payload['payments']);
    final adjustments = _castRowList(payload['stock_adjustments']);
    final settings = _castRowList(payload['settings']);
    final labourers = _castRowList(payload['labourers']);
    final labourWages = _castRowList(payload['labour_wages']);
    final labourPayments = _castRowList(payload['labour_payments']);

    final db = await _db;
    await db.transaction((txn) async {
      await txn.execute('PRAGMA foreign_keys = OFF');
      try {
        await txn.delete('labour_payments');
        await txn.delete('labour_wages');
        await txn.delete('labourers');
        await txn.delete('payments');
        await txn.delete('transactions');
        await txn.delete('stock_adjustments');
        await txn.delete('parties');
        await txn.delete('varieties');
        await txn.delete('settings');

        for (final row in varieties) {
          await txn.insert('varieties', row);
        }
        for (final row in parties) {
          await txn.insert('parties', row);
        }
        for (final row in transactions) {
          await txn.insert('transactions', row);
        }
        for (final row in payments) {
          await txn.insert('payments', row);
        }
        for (final row in adjustments) {
          await txn.insert('stock_adjustments', row);
        }
        for (final row in settings) {
          await txn.insert('settings', row, conflictAlgorithm: ConflictAlgorithm.replace);
        }
        for (final row in labourers) {
          await txn.insert('labourers', row);
        }
        for (final row in labourWages) {
          await txn.insert('labour_wages', row);
        }
        for (final row in labourPayments) {
          await txn.insert('labour_payments', row);
        }
      } finally {
        await txn.execute('PRAGMA foreign_keys = ON');
      }
    });
  }

  List<Map<String, Object?>> _castRowList(Object? raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map<Object?, Object?>>()
        .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
        .toList();
  }

  @override
  Future<void> clearAllData({bool keepDefaultVarieties = true}) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.delete('labour_payments');
      await txn.delete('labour_wages');
      await txn.delete('labourers');
      await txn.delete('payments');
      await txn.delete('transactions');
      await txn.delete('stock_adjustments');
      await txn.delete('parties');
      if (!keepDefaultVarieties) {
        await txn.delete('varieties');
      }
    });
  }
}
