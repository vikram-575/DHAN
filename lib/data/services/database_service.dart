import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class DatabaseService {
  DatabaseService({Database? testDatabase}) : _testDatabase = testDatabase;

  static const String _dbName = 'dhan_manager.db';
  static const int _dbVersion = 6;

  final Database? _testDatabase;
  Database? _database;

  Future<Database> get database async {
    if (_testDatabase != null) return _testDatabase;
    final existing = _database;
    if (existing != null && existing.isOpen) return existing;

    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, _dbName);
    _database = await openDatabase(
      fullPath,
      version: _dbVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: createSchema,
      onUpgrade: upgradeSchema,
    );
    return _database!;
  }

  static Future<void> createSchema(Database db, int version) async {
    await db.execute('''
      CREATE TABLE parties (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        phone TEXT NOT NULL DEFAULT '',
        village TEXT NOT NULL DEFAULT '',
        opening_balance REAL NOT NULL DEFAULT 0.0,
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE varieties (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        default_bag_weight_kg REAL NOT NULL DEFAULT 50.0,
        notes TEXT NOT NULL DEFAULT '',
        is_active INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL,
        slip_number TEXT NOT NULL,
        date TEXT NOT NULL,
        party_id INTEGER NOT NULL,
        variety_id INTEGER NOT NULL,
        bags INTEGER NOT NULL DEFAULT 0,
        gross_weight_kg REAL NOT NULL DEFAULT 0.0,
        tare_weight_kg REAL NOT NULL DEFAULT 0.0,
        net_weight_kg REAL NOT NULL DEFAULT 0.0,
        moisture_percent REAL,
        moisture_cut_percent REAL NOT NULL DEFAULT 0.0,
        dhalta_kg_per_bag REAL NOT NULL DEFAULT 0.0,
        bori_kg_per_bag REAL NOT NULL DEFAULT 0.0,
        labour_kg_per_bag REAL NOT NULL DEFAULT 0.0,
        loose_weight_kg REAL NOT NULL DEFAULT 0.0,
        labour_percent REAL NOT NULL DEFAULT 0.0,
        payable_weight_kg REAL NOT NULL DEFAULT 0.0,
        rate_per_kg REAL NOT NULL DEFAULT 0.0,
        grain_amount REAL NOT NULL DEFAULT 0.0,
        labour_charge REAL NOT NULL DEFAULT 0.0,
        weighing_charge REAL NOT NULL DEFAULT 0.0,
        freight_charge REAL NOT NULL DEFAULT 0.0,
        other_charge REAL NOT NULL DEFAULT 0.0,
        total_amount REAL NOT NULL DEFAULT 0.0,
        paid_now_amount REAL NOT NULL DEFAULT 0.0,
        payment_mode TEXT NOT NULL DEFAULT 'Cash',
        vehicle_no TEXT NOT NULL DEFAULT '',
        driver_name TEXT NOT NULL DEFAULT '',
        driver_phone TEXT NOT NULL DEFAULT '',
        destination TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '',
        payment_due_date TEXT,
        created_at TEXT NOT NULL,
        FOREIGN KEY (party_id) REFERENCES parties (id) ON DELETE RESTRICT,
        FOREIGN KEY (variety_id) REFERENCES varieties (id) ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        party_id INTEGER NOT NULL,
        direction TEXT NOT NULL,
        amount REAL NOT NULL,
        date TEXT NOT NULL,
        mode TEXT NOT NULL DEFAULT 'Cash',
        reference TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        FOREIGN KEY (party_id) REFERENCES parties (id) ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE stock_adjustments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        variety_id INTEGER NOT NULL,
        type TEXT NOT NULL,
        date TEXT NOT NULL,
        bags INTEGER NOT NULL DEFAULT 0,
        weight_kg REAL NOT NULL DEFAULT 0.0,
        rate_per_kg REAL NOT NULL DEFAULT 0.0,
        reason TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        FOREIGN KEY (variety_id) REFERENCES varieties (id) ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    await db.execute('CREATE INDEX idx_tx_date ON transactions (date DESC)');
    await db.execute('CREATE INDEX idx_tx_type ON transactions (type)');
    await db.execute('CREATE INDEX idx_tx_party ON transactions (party_id)');
    await db.execute('CREATE INDEX idx_tx_variety ON transactions (variety_id)');
    await db.execute('CREATE INDEX idx_pay_party ON payments (party_id)');
    await db.execute('CREATE INDEX idx_pay_date ON payments (date DESC)');
    await db.execute('CREATE INDEX idx_adj_variety ON stock_adjustments (variety_id)');
    await _createLabourTables(db);

    // Seed common paddy varieties for immediate usability.
    final defaultVarieties = <Map<String, Object?>>[
      {'name': 'Basmati 1121', 'default_bag_weight_kg': 40.0, 'notes': 'Premium long grain'},
      {'name': 'PR-126', 'default_bag_weight_kg': 50.0, 'notes': 'Short duration non-basmati'},
      {'name': 'Sona Masoori', 'default_bag_weight_kg': 50.0, 'notes': 'Medium grain'},
      {'name': 'Sharbati', 'default_bag_weight_kg': 50.0, 'notes': 'Aromatic medium-long grain'},
      {'name': 'Hybrid / Common', 'default_bag_weight_kg': 50.0, 'notes': 'Standard mandi grade'},
    ];
    for (final v in defaultVarieties) {
      await db.insert('varieties', v, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  static const _labourTables = [
    '''
      CREATE TABLE IF NOT EXISTS labourers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT NOT NULL DEFAULT '',
        village TEXT NOT NULL DEFAULT '',
        opening_due REAL NOT NULL DEFAULT 0.0,
        notes TEXT NOT NULL DEFAULT '',
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL
      )
    ''',
    '''
      CREATE TABLE IF NOT EXISTS labour_wages (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        labourer_id INTEGER NOT NULL,
        date TEXT NOT NULL,
        quintals REAL NOT NULL DEFAULT 0.0,
        kg_per_quintal REAL NOT NULL DEFAULT 0.0,
        paddy_rate_per_kg REAL NOT NULL DEFAULT 0.0,
        amount REAL NOT NULL DEFAULT 0.0,
        details TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        FOREIGN KEY (labourer_id) REFERENCES labourers (id) ON DELETE RESTRICT
      )
    ''',
    '''
      CREATE TABLE IF NOT EXISTS labour_payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        labourer_id INTEGER NOT NULL,
        date TEXT NOT NULL,
        amount REAL NOT NULL DEFAULT 0.0,
        mode TEXT NOT NULL DEFAULT 'Cash',
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        FOREIGN KEY (labourer_id) REFERENCES labourers (id) ON DELETE RESTRICT
      )
    ''',
    'CREATE INDEX IF NOT EXISTS idx_wage_labourer ON labour_wages (labourer_id)',
    'CREATE INDEX IF NOT EXISTS idx_wage_date ON labour_wages (date DESC)',
    'CREATE INDEX IF NOT EXISTS idx_lpay_labourer ON labour_payments (labourer_id)',
  ];

  static Future<void> _createLabourTables(Database db) async {
    for (final sql in _labourTables) {
      await db.execute(sql);
    }
  }

  static Future<void> upgradeSchema(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE transactions ADD COLUMN dhalta_kg_per_bag REAL NOT NULL DEFAULT 0.0');
      await db.execute('ALTER TABLE transactions ADD COLUMN bori_kg_per_bag REAL NOT NULL DEFAULT 0.0');
      await db.execute('ALTER TABLE transactions ADD COLUMN labour_kg_per_bag REAL NOT NULL DEFAULT 0.0');
      await db.execute('ALTER TABLE transactions ADD COLUMN payment_due_date TEXT');
    }
    if (oldVersion < 4) {
      await db.execute('ALTER TABLE transactions ADD COLUMN loose_weight_kg REAL NOT NULL DEFAULT 0.0');
    }
    if (oldVersion < 5) {
      await db.execute('ALTER TABLE transactions ADD COLUMN labour_percent REAL NOT NULL DEFAULT 0.0');
    }
    if (oldVersion < 3) {
      await _createLabourTables(db);
    } else if (oldVersion < 6) {
      await db.execute("ALTER TABLE labour_wages ADD COLUMN details TEXT NOT NULL DEFAULT ''");
    }
  }

  Future<void> close() async {
    if (_testDatabase != null) return;
    final db = _database;
    if (db != null && db.isOpen) {
      await db.close();
      _database = null;
    }
  }
}
