
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  DatabaseHelper._privateConstructor();

  static final DatabaseHelper instance =
      DatabaseHelper._privateConstructor();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'af_accounting.db');

    return await openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {

    await db.execute('''
      CREATE TABLE accounts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id TEXT,
        code TEXT UNIQUE,
        account_name TEXT NOT NULL,
        name TEXT,
        type TEXT,
        category TEXT,
        balance REAL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE parties (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT,
        name TEXT NOT NULL,
        tin TEXT,
        phone TEXT,
        address TEXT,
        credit_limit REAL DEFAULT 0,
        has_license INTEGER DEFAULT 1,
        balance REAL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE inventory (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        item_code TEXT,
        item_name TEXT NOT NULL,
        quantity_on_hand REAL DEFAULT 0,
        unit TEXT,
        unit_cost REAL DEFAULT 0,
        selling_price REAL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE fixed_assets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        asset_name TEXT NOT NULL,
        cost REAL DEFAULT 0,
        depreciation_rate REAL DEFAULT 20,
        purchase_date TEXT,
        accumulated_depreciation REAL DEFAULT 0,
        asset_account TEXT DEFAULT '1500',
        dep_expense_account TEXT DEFAULT '6300',
        accum_dep_account TEXT DEFAULT '1590'
      )
    ''');

    await db.execute('''
      CREATE TABLE journal_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT,
        reference TEXT,
        reference_no TEXT,
        account_id TEXT,
        account_code TEXT,
        description TEXT,
        debit REAL DEFAULT 0,
        credit REAL DEFAULT 0,
        source_type TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE depreciation_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        asset_id INTEGER NOT NULL,
        period TEXT NOT NULL,
        amount REAL NOT NULL,
        posted_date TEXT NOT NULL,
        UNIQUE(asset_id, period)
      )
    ''');

    await db.execute('''
      CREATE TABLE companies (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_name TEXT NOT NULL,
        tin TEXT,
        address TEXT,
        phone TEXT,
        fiscal_year TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE customers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        tin TEXT,
        phone TEXT,
        address TEXT,
        balance REAL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE vendors (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        tin TEXT,
        phone TEXT,
        address TEXT,
        has_license INTEGER DEFAULT 1,
        balance REAL DEFAULT 0
      )
    ''');

  }

  Future<void> closeDatabase() async {
    final db = await database;
    await db.close();
    _database = null;
  }
}
