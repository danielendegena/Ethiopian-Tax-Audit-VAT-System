import 'dart:io';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('et_peachtree_erp_v3.db');
    return _database!;
  }

  Future<String> getDatabaseFilePath() async {
    final dbPath = await getDatabasesPath();
    return join(dbPath, 'et_peachtree_erp_v3.db');
  }

  Future<String> backupDatabase() async {
    final srcPath = await getDatabaseFilePath();
    final backupPath = '$srcPath.backup';
    final srcFile = File(srcPath);
    if (await srcFile.exists()) {
      await srcFile.copy(backupPath);
    }
    return backupPath;
  }

  Future<bool> restoreDatabase() async {
    final destPath = await getDatabaseFilePath();
    final backupPath = '$destPath.backup';
    final backupFile = File(backupPath);
    if (await backupFile.exists()) {
      if (_database != null) {
        await _database!.close();
        _database = null;
      }
      await backupFile.copy(destPath);
      await database;
      return true;
    }
    return false;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);
    return await openDatabase(path, version: 1, onCreate: _createDB);
  }

  Future _createDB(Database db, int version) async {
    // የተስተካከለው የ company ሠንጠረዥ (ሁሉንም የ UI ኮለምኖች ያካተተ)
    await db.execute('''
      CREATE TABLE company (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        tin TEXT NOT NULL,
        vat_number TEXT,
        address TEXT,
        tax_category TEXT DEFAULT 'Category A',
        taxpayer_category TEXT DEFAULT 'Category A',
        business_type TEXT DEFAULT 'Merchandise',
        entity_type TEXT DEFAULT 'PLC',
        is_vat_registered INTEGER DEFAULT 1,
        fiscal_year_start TEXT DEFAULT '2018-01-01',
        capital REAL DEFAULT 0.0
      )
    ''');

    await db.execute('''
      CREATE TABLE app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE chart_of_accounts (
        account_code TEXT PRIMARY KEY,
        account_name TEXT NOT NULL,
        account_type TEXT NOT NULL,
        ifrs_category TEXT NOT NULL,
        normal_balance TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE journal_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        entry_date TEXT NOT NULL,
        fiscal_year INTEGER NOT NULL,
        fiscal_month INTEGER NOT NULL,
        reference_no TEXT NOT NULL,
        description TEXT NOT NULL,
        account_code TEXT NOT NULL,
        debit REAL DEFAULT 0.0,
        credit REAL DEFAULT 0.0,
        source_module TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE parties (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        party_type TEXT NOT NULL,
        name TEXT NOT NULL,
        tin TEXT,
        phone TEXT,
        address TEXT,
        has_valid_license INTEGER DEFAULT 1,
        credit_limit REAL DEFAULT 0.0
      )
    ''');

    await db.execute('''
      CREATE TABLE inventory (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        item_code TEXT UNIQUE NOT NULL,
        item_name TEXT NOT NULL,
        unit TEXT DEFAULT 'Pcs',
        cost_price REAL DEFAULT 0.0,
        selling_price REAL DEFAULT 0.0,
        qty_on_hand REAL DEFAULT 0.0,
        reorder_level REAL DEFAULT 5.0
      )
    ''');

    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        tx_date TEXT NOT NULL,
        fiscal_year INTEGER NOT NULL,
        fiscal_month INTEGER NOT NULL,
        tx_type TEXT NOT NULL,
        supply_category TEXT NOT NULL,
        vat_type TEXT NOT NULL,
        invoice_no TEXT NOT NULL,
        counterparty_name TEXT NOT NULL,
        counterparty_tin TEXT,
        has_valid_license INTEGER DEFAULT 1,
        taxable_amount REAL NOT NULL,
        vat_amount REAL DEFAULT 0.0,
        wht_amount REAL DEFAULT 0.0,
        net_total REAL NOT NULL,
        payment_method TEXT DEFAULT 'Bank Transfer'
      )
    ''');

    await db.execute('''
      CREATE TABLE payroll_runs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        pay_date TEXT NOT NULL,
        fiscal_year INTEGER NOT NULL,
        fiscal_month INTEGER NOT NULL,
        employee_name TEXT NOT NULL,
        employee_tin TEXT,
        basic_salary REAL NOT NULL,
        transport_non_tax REAL DEFAULT 0.0,
        per_diem_non_tax REAL DEFAULT 0.0,
        medical_uniform_non_tax REAL DEFAULT 0.0,
        housing_allowance REAL DEFAULT 0.0,
        position_allowance REAL DEFAULT 0.0,
        bonus_commission REAL DEFAULT 0.0,
        taxable_allowance REAL DEFAULT 0.0,
        non_taxable_allowance REAL DEFAULT 0.0,
        overtime REAL DEFAULT 0.0,
        gross_pay REAL NOT NULL,
        income_tax REAL NOT NULL,
        employee_pension_7 REAL NOT NULL,
        employer_pension_11 REAL NOT NULL,
        net_pay REAL NOT NULL
      )
    ''');
  }
}

