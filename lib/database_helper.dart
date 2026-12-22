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
      version: 2,
      onCreate: _createDB,
      onUpgrade: _onUpgrade,
    );
  }

  Future _onUpgrade(Database db, int oldVersion, int newVersion) async {
    await _createTables(db);
    await _seedDefaultAccounts(db);
  }

  Future _createDB(Database db, int version) async {
    await _createTables(db);
    await _seedDefaultAccounts(db);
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

  Future<void> _seedDefaultAccounts(Database db) async {
    final accounts = [
      {'account_code': '1010', 'account_name': 'Cash on Hand', 'account_type': 'Cash', 'ifrs_category': 'Current Assets', 'normal_balance': 'Debit'},
      {'account_code': '1020', 'account_name': 'Cash at Bank', 'account_type': 'Cash', 'ifrs_category': 'Current Assets', 'normal_balance': 'Debit'},
      {'account_code': '1100', 'account_name': 'Accounts Receivable', 'account_type': 'Accounts Receivable', 'ifrs_category': 'Current Assets', 'normal_balance': 'Debit'},
      {'account_code': '1200', 'account_name': 'Inventory', 'account_type': 'Inventory', 'ifrs_category': 'Current Assets', 'normal_balance': 'Debit'},
      {'account_code': '1300', 'account_name': 'VAT Receivable (Input VAT)', 'account_type': 'Other Current Assets', 'ifrs_category': 'Current Assets', 'normal_balance': 'Debit'},
      {'account_code': '1310', 'account_name': 'Withholding Tax Receivable', 'account_type': 'Other Current Assets', 'ifrs_category': 'Current Assets', 'normal_balance': 'Debit'},
      {'account_code': '1320', 'account_name': 'Prepaid Rent & Insurance', 'account_type': 'Other Current Assets', 'ifrs_category': 'Current Assets', 'normal_balance': 'Debit'},
      {'account_code': '1330', 'account_name': 'Employee Advances', 'account_type': 'Other Current Assets', 'ifrs_category': 'Current Assets', 'normal_balance': 'Debit'},
      {'account_code': '1500', 'account_name': 'Property, Plant & Equipment', 'account_type': 'Fixed Assets', 'ifrs_category': 'Non-Current Assets', 'normal_balance': 'Debit'},
      {'account_code': '1510', 'account_name': 'Vehicles & Office Equipment', 'account_type': 'Fixed Assets', 'ifrs_category': 'Non-Current Assets', 'normal_balance': 'Debit'},
      {'account_code': '1590', 'account_name': 'Accumulated Depreciation', 'account_type': 'Accumulated Depreciation', 'ifrs_category': 'Non-Current Assets', 'normal_balance': 'Credit'},
      {'account_code': '2010', 'account_name': 'Accounts Payable', 'account_type': 'Accounts Payable', 'ifrs_category': 'Current Liabilities', 'normal_balance': 'Credit'},
      {'account_code': '2100', 'account_name': 'VAT Payable (Output VAT)', 'account_type': 'Other Current Liabilities', 'ifrs_category': 'Current Liabilities', 'normal_balance': 'Credit'},
      {'account_code': '2110', 'account_name': 'Withholding Tax Payable', 'account_type': 'Other Current Liabilities', 'ifrs_category': 'Current Liabilities', 'normal_balance': 'Credit'},
      {'account_code': '2120', 'account_name': 'Employee Income Tax Payable', 'account_type': 'Other Current Liabilities', 'ifrs_category': 'Current Liabilities', 'normal_balance': 'Credit'},
      {'account_code': '2130', 'account_name': 'Pension Payable (7% + 11%)', 'account_type': 'Other Current Liabilities', 'ifrs_category': 'Current Liabilities', 'normal_balance': 'Credit'},
      {'account_code': '2200', 'account_name': 'Salaries & Wages Payable', 'account_type': 'Other Current Liabilities', 'ifrs_category': 'Current Liabilities', 'normal_balance': 'Credit'},
      {'account_code': '2210', 'account_name': 'Accrued Expenses', 'account_type': 'Other Current Liabilities', 'ifrs_category': 'Current Liabilities', 'normal_balance': 'Credit'},
      {'account_code': '2500', 'account_name': 'Long-Term Bank Loan', 'account_type': 'Long-Term Liabilities', 'ifrs_category': 'Non-Current Liabilities', 'normal_balance': 'Credit'},
      {'account_code': '3010', 'account_name': 'Owner / Share Capital', 'account_type': "Equity - Doesn't Close", 'ifrs_category': 'Equity', 'normal_balance': 'Credit'},
      {'account_code': '3020', 'account_name': 'Retained Earnings', 'account_type': 'Equity - Retained Earnings', 'ifrs_category': 'Equity', 'normal_balance': 'Credit'},
      {'account_code': '3030', 'account_name': 'Owner Drawings / Dividends', 'account_type': 'Equity - Gets Closed', 'ifrs_category': 'Equity', 'normal_balance': 'Debit'},
      {'account_code': '4010', 'account_name': 'Sales Revenue', 'account_type': 'Income', 'ifrs_category': 'Revenue', 'normal_balance': 'Credit'},
      {'account_code': '4020', 'account_name': 'Service Revenue', 'account_type': 'Income', 'ifrs_category': 'Revenue', 'normal_balance': 'Credit'},
      {'account_code': '4030', 'account_name': 'Other Income', 'account_type': 'Income', 'ifrs_category': 'Revenue', 'normal_balance': 'Credit'},
      {'account_code': '5010', 'account_name': 'Cost of Goods Sold (COGS)', 'account_type': 'Cost of Sales', 'ifrs_category': 'Cost of Sales', 'normal_balance': 'Debit'},
      {'account_code': '5020', 'account_name': 'Purchases', 'account_type': 'Cost of Sales', 'ifrs_category': 'Cost of Sales', 'normal_balance': 'Debit'},
      {'account_code': '6010', 'account_name': 'Salaries & Wages Expense', 'account_type': 'Expenses', 'ifrs_category': 'Operating Expenses', 'normal_balance': 'Debit'},
      {'account_code': '6020', 'account_name': 'Employer Pension Expense (11%)', 'account_type': 'Expenses', 'ifrs_category': 'Operating Expenses', 'normal_balance': 'Debit'},
      {'account_code': '6030', 'account_name': 'Depreciation Expense', 'account_type': 'Expenses', 'ifrs_category': 'Operating Expenses', 'normal_balance': 'Debit'},
      {'account_code': '6040', 'account_name': 'Rent & Utilities Expense', 'account_type': 'Expenses', 'ifrs_category': 'Operating Expenses', 'normal_balance': 'Debit'},
      {'account_code': '6050', 'account_name': 'General & Admin Expense', 'account_type': 'Expenses', 'ifrs_category': 'Operating Expenses', 'normal_balance': 'Debit'},
    ];

    for (final acc in accounts) {
      await db.insert('chart_of_accounts', acc, conflictAlgorithm: ConflictAlgorithm.replace);
    }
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
