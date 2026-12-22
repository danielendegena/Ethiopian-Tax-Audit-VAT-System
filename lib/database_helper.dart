import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._internal();
  factory DatabaseHelper() => instance;
  DatabaseHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'et_tax_audit_v2.db');
    return await openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE company (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT,
        tin TEXT,
        vat_number TEXT,
        address TEXT,
        category TEXT,
        entity_type TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        username TEXT UNIQUE,
        password TEXT,
        role TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE chart_of_accounts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id TEXT UNIQUE,
        description TEXT,
        account_type TEXT,
        ifrs_category TEXT,
        normal_balance TEXT,
        beginning_balance REAL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE parties (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        party_type TEXT,
        name TEXT,
        tin TEXT,
        address TEXT,
        phone TEXT,
        credit_limit REAL DEFAULT 0,
        has_valid_license INTEGER DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE inventory (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        item_code TEXT UNIQUE,
        description TEXT,
        unit_cost REAL DEFAULT 0,
        selling_price REAL DEFAULT 0,
        qty_on_hand REAL DEFAULT 0,
        on_hand_amount REAL DEFAULT 0,
        vat_type TEXT DEFAULT '15% Standard'
      )
    ''');

    await db.execute('''
      CREATE TABLE fixed_assets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        asset_account_id TEXT,
        asset_name TEXT,
        purchase_date TEXT,
        cost REAL,
        depreciation_rate REAL,
        accumulated_depreciation REAL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE employees (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        emp_id TEXT UNIQUE,
        full_name TEXT,
        position TEXT,
        basic_salary REAL,
        transport_allowance REAL DEFAULT 0,
        other_allowance REAL DEFAULT 0,
        overtime_earnings REAL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        trans_type TEXT,
        date TEXT,
        reference_no TEXT,
        party_name TEXT,
        party_tin TEXT,
        item_category TEXT,
        description TEXT,
        quantity REAL DEFAULT 1,
        unit_price REAL DEFAULT 0,
        subtotal REAL,
        vat_type TEXT,
        vat_amount REAL,
        wht_rate REAL DEFAULT 0,
        wht_amount REAL DEFAULT 0,
        total_amount REAL,
        payment_method TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE payroll_runs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        pay_period TEXT,
        emp_id TEXT,
        emp_name TEXT,
        basic_salary REAL,
        taxable_allowance REAL,
        non_taxable_allowance REAL,
        overtime REAL,
        gross_pay REAL,
        income_tax REAL,
        employee_pension REAL,
        employer_pension REAL,
        net_pay REAL
      )
    ''');

    await db.execute('''
      CREATE TABLE journal_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT,
        reference TEXT,
        account_id TEXT,
        account_name TEXT,
        description TEXT,
        debit REAL DEFAULT 0,
        credit REAL DEFAULT 0
      )
    ''');
  }
}

