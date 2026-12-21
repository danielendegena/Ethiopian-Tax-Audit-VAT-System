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
    await db.execute('''
      CREATE TABLE company (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        tin TEXT NOT NULL,
        vat_number TEXT,
        tax_category TEXT NOT NULL,
        entity_type TEXT NOT NULL,
        fiscal_year_start TEXT NOT NULL,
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

    await db.execute('''
      CREATE TABLE fixed_assets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        asset_name TEXT NOT NULL,
        pool_category TEXT NOT NULL,
        rate_percent REAL NOT NULL,
        acquisition_date TEXT NOT NULL,
        cost REAL NOT NULL,
        accumulated_dep REAL DEFAULT 0.0
      )
    ''');

    await db.execute('''
      CREATE TABLE bank_reconciliations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        rec_date TEXT NOT NULL,
        statement_balance REAL NOT NULL,
        book_balance REAL NOT NULL,
        deposits_in_transit REAL DEFAULT 0.0,
        outstanding_checks REAL DEFAULT 0.0,
        bank_charges REAL DEFAULT 0.0,
        adjusted_balance REAL NOT NULL
      )
    ''');

    await _seedDefaultChartOfAccounts(db);
  }
    Future _seedDefaultChartOfAccounts(Database db) async {
    final defaultAccounts = [
      {'code': '1010', 'name': 'Cash on Hand', 'type': 'Asset', 'ifrs': 'Current Asset', 'bal': 'Debit'},
      {'code': '1020', 'name': 'Cash at Bank (CBE / Private)', 'type': 'Asset', 'ifrs': 'Current Asset', 'bal': 'Debit'},
      {'code': '1100', 'name': 'Accounts / Note Receivable', 'type': 'Asset', 'ifrs': 'Current Asset', 'bal': 'Debit'},
      {'code': '1200', 'name': 'Inventory / Merchandise', 'type': 'Asset', 'ifrs': 'Current Asset', 'bal': 'Debit'},
      {'code': '1300', 'name': 'Input VAT Receivable', 'type': 'Asset', 'ifrs': 'Current Asset', 'bal': 'Debit'},
      {'code': '1310', 'name': 'Withholding Tax Receivable (3%)', 'type': 'Asset', 'ifrs': 'Current Asset', 'bal': 'Debit'},
      {'code': '1500', 'name': 'Property, Plant & Equipment', 'type': 'Asset', 'ifrs': 'Non-Current Asset', 'bal': 'Debit'},
      {'code': '1590', 'name': 'Accumulated Depreciation', 'type': 'Asset', 'ifrs': 'Non-Current Asset', 'bal': 'Credit'},
      {'code': '2010', 'name': 'Accounts Payable', 'type': 'Liability', 'ifrs': 'Current Liability', 'bal': 'Credit'},
      {'code': '2100', 'name': 'Output VAT Payable', 'type': 'Liability', 'ifrs': 'Current Liability', 'bal': 'Credit'},
      {'code': '2110', 'name': 'Withholding Tax Payable (3%/30%)', 'type': 'Liability', 'ifrs': 'Current Liability', 'bal': 'Credit'},
      {'code': '2120', 'name': 'Employment Income Tax Payable', 'type': 'Liability', 'ifrs': 'Current Liability', 'bal': 'Credit'},
      {'code': '2130', 'name': 'Pension Contribution Payable (18%)', 'type': 'Liability', 'ifrs': 'Current Liability', 'bal': 'Credit'},
      {'code': '2500', 'name': 'Long-Term Bank Loan', 'type': 'Liability', 'ifrs': 'Non-Current Liability', 'bal': 'Credit'},
      {'code': '3010', 'name': 'Owner Capital / Paid-in Capital', 'type': 'Equity', 'ifrs': 'Equity', 'bal': 'Credit'},
      {'code': '3020', 'name': 'Retained Earnings', 'type': 'Equity', 'ifrs': 'Equity', 'bal': 'Credit'},
      {'code': '4010', 'name': 'Sales Revenue', 'type': 'Revenue', 'ifrs': 'Revenue', 'bal': 'Credit'},
      {'code': '5010', 'name': 'Cost of Goods Sold / Purchases', 'type': 'Expense', 'ifrs': 'Expense', 'bal': 'Debit'},
      {'code': '5100', 'name': 'Salaries & Allowances Expense', 'type': 'Expense', 'ifrs': 'Expense', 'bal': 'Debit'},
      {'code': '5110', 'name': 'Employer Pension Expense (11%)', 'type': 'Expense', 'ifrs': 'Expense', 'bal': 'Debit'},
      {'code': '5200', 'name': 'General & Operating Expenses', 'type': 'Expense', 'ifrs': 'Expense', 'bal': 'Debit'},
      {'code': '5300', 'name': 'Depreciation Expense', 'type': 'Expense', 'ifrs': 'Expense', 'bal': 'Debit'},
      {'code': '5400', 'name': 'Bank Service Charges', 'type': 'Expense', 'ifrs': 'Expense', 'bal': 'Debit'},
    ];

    for (var acc in defaultAccounts) {
      await db.insert('chart_of_accounts', {
        'account_code': acc['code'],
        'account_name': acc['name'],
        'account_type': acc['type'],
        'ifrs_category': acc['ifrs'],
        'normal_balance': acc['bal'],
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  Future<void> postJournalLine({
    required String date,
    required String refNo,
    required String description,
    required String accountCode,
    double debit = 0.0,
    double credit = 0.0,
    required String sourceModule,
  }) async {
    final db = await database;
    final parts = date.split('-');
    int year = int.tryParse(parts[0]) ?? DateTime.now().year;
    int month = parts.length > 1 ? (int.tryParse(parts[1]) ?? DateTime.now().month) : DateTime.now().month;

    await db.insert('journal_entries', {
      'entry_date': date,
      'fiscal_year': year,
      'fiscal_month': month,
      'reference_no': refNo,
      'description': description,
      'account_code': accountCode,
      'debit': debit,
      'credit': credit,
      'source_module': sourceModule,
    });
  }
}
