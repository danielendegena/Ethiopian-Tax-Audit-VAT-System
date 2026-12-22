import 'dart:io';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('et_peachtree_erp_v4.db');
    return _database!;
  }

  Future<String> getDatabaseFilePath() async {
    final dbPath = await getDatabasesPath();
    return join(dbPath, 'et_peachtree_erp_v4.db');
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
    return await openDatabase(
      path,
      version: 3,
      onCreate: _createDB,
      onUpgrade: _onUpgrade,
    );
  }

  Future _onUpgrade(Database db, int oldVersion, int newVersion) async {
    await _createTables(db);
  }

  Future _createDB(Database db, int version) async {
    await _createTables(db);
  }

  Future _createTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS company (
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
      CREATE TABLE IF NOT EXISTS app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS chart_of_accounts (
        account_code TEXT PRIMARY KEY,
        account_name TEXT NOT NULL,
        account_type TEXT NOT NULL,
        ifrs_category TEXT NOT NULL,
        normal_balance TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS journal_entries (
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
      CREATE TABLE IF NOT EXISTS parties (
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
      CREATE TABLE IF NOT EXISTS employees (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        emp_code TEXT UNIQUE NOT NULL,
        full_name TEXT NOT NULL,
        tin TEXT,
        position TEXT,
        basic_salary REAL NOT NULL,
        transport_non_tax REAL DEFAULT 0.0,
        housing_allowance REAL DEFAULT 0.0,
        position_allowance REAL DEFAULT 0.0,
        other_taxable_allowance REAL DEFAULT 0.0,
        is_active INTEGER DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS inventory (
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
      CREATE TABLE IF NOT EXISTS transactions (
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
      CREATE TABLE IF NOT EXISTS payroll_runs (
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

    await db.execute('''
      CREATE TABLE IF NOT EXISTS fixed_assets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        asset_code TEXT UNIQUE NOT NULL,
        asset_name TEXT NOT NULL,
        asset_category TEXT NOT NULL,
        purchase_date TEXT NOT NULL,
        cost REAL NOT NULL,
        depreciation_rate REAL NOT NULL,
        accumulated_depreciation REAL DEFAULT 0.0
      )
    ''');
  }
    static const List<String> peachtreeAccountTypes = [
    'Cash',
    'Accounts Receivable',
    'Inventory',
    'Other Current Assets',
    'Fixed Assets',
    'Accumulated Depreciation',
    'Accounts Payable',
    'Other Current Liabilities',
    'Long-Term Liabilities',
    "Equity - Doesn't Close",
    'Equity - Retained Earnings',
    'Equity - Gets Closed',
    'Income',
    'Cost of Sales',
    'Expenses',
  ];

  Future<int> insertCustomAccount({
    required String accountCode,
    required String accountName,
    required String accountType,
  }) async {
    final db = await database;

    String ifrsCategory = 'Current Assets';
    String normalBalance = 'Debit';

    switch (accountType) {
      case 'Cash':
      case 'Accounts Receivable':
      case 'Inventory':
      case 'Other Current Assets':
        ifrsCategory = 'Current Assets';
        normalBalance = 'Debit';
        break;
      case 'Fixed Assets':
        ifrsCategory = 'Non-Current Assets';
        normalBalance = 'Debit';
        break;
      case 'Accumulated Depreciation':
        ifrsCategory = 'Non-Current Assets';
        normalBalance = 'Credit';
        break;
      case 'Accounts Payable':
      case 'Other Current Liabilities':
        ifrsCategory = 'Current Liabilities';
        normalBalance = 'Credit';
        break;
      case 'Long-Term Liabilities':
        ifrsCategory = 'Non-Current Liabilities';
        normalBalance = 'Credit';
        break;
      case "Equity - Doesn't Close":
      case 'Equity - Retained Earnings':
        ifrsCategory = 'Equity';
        normalBalance = 'Credit';
        break;
      case 'Equity - Gets Closed':
        ifrsCategory = 'Equity';
        normalBalance = 'Debit';
        break;
      case 'Income':
        ifrsCategory = 'Revenue';
        normalBalance = 'Credit';
        break;
      case 'Cost of Sales':
        ifrsCategory = 'Cost of Sales';
        normalBalance = 'Debit';
        break;
      case 'Expenses':
        ifrsCategory = 'Operating Expenses';
        normalBalance = 'Debit';
        break;
    }

    return await db.insert(
      'chart_of_accounts',
      {
        'account_code': accountCode.trim(),
        'account_name': accountName.trim(),
        'account_type': accountType,
        'ifrs_category': ifrsCategory,
        'normal_balance': normalBalance,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
    Future<int> postJournalLine({
    String? date,
    String? entryDate,
    int? fiscalYear,
    int? fiscalMonth,
    String? referenceNo,
    String? refNo,
    required String description,
    required String accountCode,
    double debit = 0.0,
    double credit = 0.0,
    String sourceModule = 'General',
  }) async {
    final db = await database;
    final finalDate = date ?? entryDate ?? DateTime.now().toIso8601String().split('T')[0];
    final parsedDate = DateTime.tryParse(finalDate) ?? DateTime.now();

    return await db.insert('journal_entries', {
      'entry_date': finalDate,
      'fiscal_year': fiscalYear ?? parsedDate.year,
      'fiscal_month': fiscalMonth ?? parsedDate.month,
      'reference_no': referenceNo ?? refNo ?? 'REF-${DateTime.now().millisecondsSinceEpoch}',
      'description': description,
      'account_code': accountCode,
      'debit': debit,
      'credit': credit,
      'source_module': sourceModule,
    });
  }
}
