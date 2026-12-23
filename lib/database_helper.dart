import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('ethiopian_tax_audit_v3.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    // 1. Company Profile Table (Category A & B, Entity Type, Address)
    await db.execute('''
      CREATE TABLE company (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        tin TEXT NOT NULL,
        vat_number TEXT,
        tax_category TEXT NOT NULL,
        entity_type TEXT NOT NULL,
        address TEXT,
        phone TEXT,
        fiscal_year_start TEXT
      )
    ''');

    // 2. App Settings & Security Password
    await db.execute('''
      CREATE TABLE app_settings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        setting_key TEXT UNIQUE NOT NULL,
        setting_value TEXT NOT NULL
      )
    ''');

    // 3. Chart of Accounts (IFRS & Ethiopian Tax Compatible)
    await db.execute('''
      CREATE TABLE chart_of_accounts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        code TEXT UNIQUE NOT NULL,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        category TEXT,
        balance REAL DEFAULT 0.0
      )
    ''');

    // 4. Journal Entries (Double-Entry General Ledger)
    await db.execute('''
      CREATE TABLE journal_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        reference TEXT,
        account_code TEXT NOT NULL,
        description TEXT,
        debit REAL DEFAULT 0.0,
        credit REAL DEFAULT 0.0
      )
    ''');

    // 5. Parties (Customers & Vendors with 3% / 30% WHT tracking)
    await db.execute('''
      CREATE TABLE parties (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL,
        name TEXT NOT NULL,
        tin TEXT,
        phone TEXT,
        address TEXT,
        credit_limit REAL DEFAULT 0.0,
        has_license INTEGER DEFAULT 1,
        balance REAL DEFAULT 0.0
      )
    ''');

    // 6. Inventory Items
    await db.execute('''
      CREATE TABLE inventory (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        item_code TEXT,
        item_name TEXT NOT NULL,
        unit TEXT DEFAULT 'Pcs',
        quantity_on_hand REAL DEFAULT 0.0,
        unit_cost REAL DEFAULT 0.0,
        selling_price REAL DEFAULT 0.0,
        vat_type TEXT DEFAULT '15% Standard'
      )
    ''');

    // 7. Employees (Ethiopian Income Tax & 7%/11% Pension)
    await db.execute('''
      CREATE TABLE employees (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        full_name TEXT NOT NULL,
        tin TEXT,
        position TEXT,
        basic_salary REAL DEFAULT 0.0,
        taxable_allowance REAL DEFAULT 0.0,
        non_taxable_allowance REAL DEFAULT 0.0,
        is_permanent INTEGER DEFAULT 1
      )
    ''');

    // 8. Fixed Assets (Ethiopian Tax Law Rates: 25%, 20%, 15%, 10%, 5%, 0%)
    await db.execute('''
      CREATE TABLE fixed_assets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        asset_name TEXT NOT NULL,
        cost REAL DEFAULT 0.0,
        depreciation_rate REAL DEFAULT 20.0,
        purchase_date TEXT,
        accumulated_depreciation REAL DEFAULT 0.0,
        asset_account TEXT DEFAULT '1500',
        dep_expense_account TEXT DEFAULT '6300',
        accum_dep_account TEXT DEFAULT '1590'
      )
    ''');
        // 9. Sales & Purchase Transactions (VAT 15%/0%/Exempt, WHT 3%/30%, Credit/Cash)
    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL,
        date TEXT NOT NULL,
        invoice_no TEXT,
        party_id INTEGER,
        party_name TEXT,
        party_tin TEXT,
        description TEXT,
        item_id INTEGER,
        quantity REAL DEFAULT 1.0,
        subtotal REAL DEFAULT 0.0,
        vat_type TEXT DEFAULT '15% Standard',
        vat_amount REAL DEFAULT 0.0,
        wht_rate REAL DEFAULT 0.0,
        wht_amount REAL DEFAULT 0.0,
        total_amount REAL DEFAULT 0.0,
        payment_method TEXT DEFAULT 'Cash',
        status TEXT DEFAULT 'Completed'
      )
    ''');

    // 10. Payroll Runs (Monthly Payroll Register, Overtime, Income Tax, 7%/11% Pension)
    await db.execute('''
      CREATE TABLE payroll_runs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        month_year TEXT NOT NULL,
        pay_date TEXT NOT NULL,
        employee_id INTEGER,
        employee_name TEXT,
        employee_tin TEXT,
        basic_salary REAL DEFAULT 0.0,
        overtime REAL DEFAULT 0.0,
        taxable_allowance REAL DEFAULT 0.0,
        non_taxable_allowance REAL DEFAULT 0.0,
        gross_pay REAL DEFAULT 0.0,
        taxable_income REAL DEFAULT 0.0,
        income_tax REAL DEFAULT 0.0,
        employee_pension REAL DEFAULT 0.0,
        employer_pension REAL DEFAULT 0.0,
        other_deductions REAL DEFAULT 0.0,
        net_pay REAL DEFAULT 0.0
      )
    ''');

    // Default Security Password (1234)
    await db.insert('app_settings', {
      'setting_key': 'app_password',
      'setting_value': '1234',
    });

    // Seed Default Ethiopian IFRS Chart of Accounts
    await _seedDefaultAccounts(db);
  }

  Future<void> _seedDefaultAccounts(Database db) async {
    final defaultAccounts = [
      // Assets (1000 - 1999)
      {'code': '1010', 'name': 'Cash on Hand (ጥሬ ገንዘብ)', 'type': 'Asset', 'category': 'Current Asset'},
      {'code': '1020', 'name': 'Cash at Bank - CBE / Commercial Banks', 'type': 'Asset', 'category': 'Current Asset'},
      {'code': '1100', 'name': 'Accounts Receivable (የሚሰበሰብ ሂሳብ)', 'type': 'Asset', 'category': 'Current Asset'},
      {'code': '1200', 'name': 'Inventory / Merchandise Stock', 'type': 'Asset', 'category': 'Current Asset'},
      {'code': '1300', 'name': 'VAT Receivable (Input VAT)', 'type': 'Asset', 'category': 'Current Asset'},
      {'code': '1310', 'name': 'Withholding Tax Receivable (3% Prepaid Tax)', 'type': 'Asset', 'category': 'Current Asset'},
      {'code': '1500', 'name': 'Property, Plant & Equipment (ቋሚ ንብረቶች)', 'type': 'Asset', 'category': 'Non-Current Asset'},
      {'code': '1590', 'name': 'Accumulated Depreciation (የተጠራቀመ እርጅና)', 'type': 'Asset', 'category': 'Non-Current Asset'},

      // Liabilities (2000 - 2999)
      {'code': '2010', 'name': 'Accounts Payable (የሚከፈል ሂሳብ)', 'type': 'Liability', 'category': 'Current Liability'},
      {'code': '2100', 'name': 'VAT Payable (Output VAT)', 'type': 'Liability', 'category': 'Current Liability'},
      {'code': '2110', 'name': 'Withholding Tax Payable (3% / 30% WHT)', 'type': 'Liability', 'category': 'Current Liability'},
      {'code': '2200', 'name': 'Employee Income Tax Payable (PAYE)', 'type': 'Liability', 'category': 'Current Liability'},
      {'code': '2210', 'name': 'Pension Payable (7% + 11% = 18%)', 'type': 'Liability', 'category': 'Current Liability'},
      {'code': '2500', 'name': 'Long-Term Bank Loan (የረጅም ጊዜ ብድር)', 'type': 'Liability', 'category': 'Non-Current Liability'},

      // Equity (3000 - 3999)
      {'code': '3010', 'name': 'Owner Capital / Share Capital (መነሻ ካፒታል)', 'type': 'Equity', 'category': 'Equity'},
      {'code': '3020', 'name': 'Retained Earnings (ያልተከፋፈለ ትርፍ)', 'type': 'Equity', 'category': 'Equity'},

      // Revenue (4000 - 4999)
      {'code': '4010', 'name': 'Sales Revenue - Standard 15% VAT', 'type': 'Revenue', 'category': 'Operating Revenue'},
      {'code': '4020', 'name': 'Sales Revenue - Zero-Rated / Export (0%)', 'type': 'Revenue', 'category': 'Operating Revenue'},
      {'code': '4030', 'name': 'Sales Revenue - VAT Exempt', 'type': 'Revenue', 'category': 'Operating Revenue'},
      {'code': '4040', 'name': 'Service Income (የአገልግሎት ገቢ)', 'type': 'Revenue', 'category': 'Operating Revenue'},

      // Expenses (5000 - 6999)
      {'code': '5010', 'name': 'Cost of Goods Sold (COGS)', 'type': 'Expense', 'category': 'Direct Cost'},
      {'code': '6010', 'name': 'Salaries & Wages Expense (የደመወዝ ወጪ)', 'type': 'Expense', 'category': 'Operating Expense'},
      {'code': '6020', 'name': 'Employer Pension Contribution (11%)', 'type': 'Expense', 'category': 'Operating Expense'},
      {'code': '6100', 'name': 'Office Rent Expense (የቢሮ ኪራይ)', 'type': 'Expense', 'category': 'Operating Expense'},
      {'code': '6200', 'name': 'Utilities, Telecom & Internet', 'type': 'Expense', 'category': 'Operating Expense'},
      {'code': '6300', 'name': 'Depreciation Expense (የእርጅና ቅናሽ ወጪ)', 'type': 'Expense', 'category': 'Operating Expense'},
    ];

    for (final acc in defaultAccounts) {
      await db.insert('chart_of_accounts', acc,
          conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }
    // ===========================================================================
  // HELPER METHODS: COMPANY, SECURITY & ETHIOPIAN AMENDED TAX CALCULATORS
  // ===========================================================================

  Future<Map<String, dynamic>?> getCompanyProfile() async {
    final db = await database;
    final res = await db.query('company', limit: 1);
    return res.isNotEmpty ? res.first : null;
  }

  Future<void> saveCompanyProfile(Map<String, dynamic> data) async {
    final db = await database;
    final existing = await getCompanyProfile();
    if (existing == null) {
      await db.insert('company', data);
    } else {
      await db.update('company', data, where: 'id = ?', whereArgs: [existing['id']]);
    }
  }

  Future<String> getAppPassword() async {
    final db = await database;
    final res = await db.query('app_settings',
        where: 'setting_key = ?', whereArgs: ['app_password']);
    if (res.isNotEmpty) {
      return res.first['setting_value'].toString();
    }
    return '1234';
  }

  Future<void> updateAppPassword(String newPassword) async {
    final db = await database;
    await db.insert(
      'app_settings',
      {'setting_key': 'app_password', 'setting_value': newPassword},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// የኢትዮጵያ የተሻሻለው የገቢ ግብር ማስያ (Amended Proclamation No. 1395/2025)
  /// 0-2,000 (0%) | 2,001-4,000 (15%) | 4,001-7,000 (20%) | 7,001-10,000 (25%) | 10,001-14,000 (30%) | >14,000 (35%)
  static double calculateEthiopianIncomeTax(double taxableIncome) {
    if (taxableIncome <= 2000) return 0.0;
    if (taxableIncome <= 4000) return (taxableIncome * 0.15) - 300.0;
    if (taxableIncome <= 7000) return (taxableIncome * 0.20) - 500.0;
    if (taxableIncome <= 10000) return (taxableIncome * 0.25) - 850.0;
    if (taxableIncome <= 14000) return (taxableIncome * 0.30) - 1350.0;
    return (taxableIncome * 0.35) - 2050.0;
  }

  /// የDouble-Entry Journal መመዝገቢያ እና የሂሳብ ሚዛን ማዘመኛ
  Future<void> postJournalPair({
    required String date,
    required String reference,
    required String debitAccount,
    required String creditAccount,
    required double amount,
    required String description,
  }) async {
    if (amount <= 0) return;
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert('journal_entries', {
        'date': date,
        'reference': reference,
        'account_code': debitAccount,
        'description': description,
        'debit': amount,
        'credit': 0.0,
      });
      await txn.insert('journal_entries', {
        'date': date,
        'reference': reference,
        'account_code': creditAccount,
        'description': description,
        'debit': 0.0,
        'credit': amount,
      });
    });
  }
}

    
