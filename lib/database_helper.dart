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
    _database = await _initDB('ethiopian_tax_audit_v5.db');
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
        // 1. Company Profile (Flexible columns - No NOT NULL crash)
    await db.execute('''
      CREATE TABLE company (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT,
        tin TEXT,
        vat_number TEXT,
        tax_category TEXT DEFAULT 'Category A',
        entity_type TEXT DEFAULT 'Sole Proprietorship',
        legal_form TEXT,
        business_type TEXT,
        address TEXT,
        phone TEXT,
        email TEXT,
        vat_registered INTEGER DEFAULT 1,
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

    // 3. Chart of Accounts (Supports both account_id/account_name AND code/name)
    await db.execute('''
      CREATE TABLE chart_of_accounts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id TEXT UNIQUE NOT NULL,
        account_name TEXT NOT NULL,
        code TEXT,
        name TEXT,
        type TEXT NOT NULL,
        category TEXT,
        balance REAL DEFAULT 0.0
      )
    ''');

    // 4. Journal Entries (Supports postJournalLine & General Ledger)
    await db.execute('''
      CREATE TABLE journal_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        reference TEXT,
        reference_no TEXT,
        fs_no TEXT,
        account_id TEXT,
        account_code TEXT,
        account_name TEXT,
        description TEXT,
        debit REAL DEFAULT 0.0,
        credit REAL DEFAULT 0.0,
        source_type TEXT DEFAULT 'General'
      )
    ''');

    // 5. Source Documents (10+ Years Tax Archive)
    await db.execute('''
      CREATE TABLE source_documents (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        doc_date TEXT NOT NULL,
        doc_type TEXT NOT NULL,
        fs_no TEXT,
        reference_no TEXT,
        party_name TEXT,
        party_tin TEXT,
        description TEXT,
        has_vat INTEGER DEFAULT 0,
        base_amount REAL DEFAULT 0.0,
        vat_amount REAL DEFAULT 0.0,
        wht_amount REAL DEFAULT 0.0,
        net_amount REAL DEFAULT 0.0,
        paid_amount REAL DEFAULT 0.0,
        balance_due REAL DEFAULT 0.0,
        payment_method TEXT DEFAULT 'Cash'
      )
    ''');

    // 6. Parties (Customers & Vendors with 3% / 30% WHT)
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

    // 7. Inventory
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

    // 8. Employees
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

    // 9. Fixed Assets (Ethiopian Tax Law Rates: 25%, 20%, 15%, 10%, 5%, 0%)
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

    // 10. Transactions (Sales & Purchases)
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

    // 11. Payroll Runs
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

    await db.insert('app_settings', {
      'setting_key': 'app_password',
      'setting_value': '1234',
    });

    await _seedDefaultAccounts(db);
  }
    Future<void> _seedDefaultAccounts(Database db) async {
    final defaultAccounts = [
      {'account_id': '1010', 'account_name': 'Cash on Hand (ጥሬ ገንዘብ)', 'type': 'Asset', 'category': 'Current Asset'},
      {'account_id': '1020', 'account_name': 'Cash at Bank - CBE / Commercial Banks', 'type': 'Asset', 'category': 'Current Asset'},
      {'account_id': '1100', 'account_name': 'Accounts Receivable (የሚሰበሰብ ሂሳብ)', 'type': 'Asset', 'category': 'Current Asset'},
      {'account_id': '1200', 'account_name': 'Inventory / Merchandise Stock', 'type': 'Asset', 'category': 'Current Asset'},
      {'account_id': '1300', 'account_name': 'VAT Receivable (Input VAT)', 'type': 'Asset', 'category': 'Current Asset'},
      {'account_id': '1310', 'account_name': 'Withholding Tax Receivable (3% Prepaid Tax)', 'type': 'Asset', 'category': 'Current Asset'},
      {'account_id': '1500', 'account_name': 'Property, Plant & Equipment (ቋሚ ንብረቶች)', 'type': 'Asset', 'category': 'Non-Current Asset'},
      {'account_id': '1590', 'account_name': 'Accumulated Depreciation (የተጠራቀመ እርጅና)', 'type': 'Asset', 'category': 'Non-Current Asset'},
      {'account_id': '2010', 'account_name': 'Accounts Payable (የሚከፈል ሂሳብ)', 'type': 'Liability', 'category': 'Current Liability'},
      {'account_id': '2100', 'account_name': 'VAT Payable (Output VAT)', 'type': 'Liability', 'category': 'Current Liability'},
      {'account_id': '2110', 'account_name': 'Withholding Tax Payable (3% / 30% WHT)', 'type': 'Liability', 'category': 'Current Liability'},
      {'account_id': '2200', 'account_name': 'Employee Income Tax Payable (PAYE)', 'type': 'Liability', 'category': 'Current Liability'},
      {'account_id': '2210', 'account_name': 'Pension Payable (7% + 11% = 18%)', 'type': 'Liability', 'category': 'Current Liability'},
      {'account_id': '2500', 'account_name': 'Long-Term Bank Loan (የረጅም ጊዜ ብድር)', 'type': 'Liability', 'category': 'Non-Current Liability'},
      {'account_id': '3010', 'account_name': 'Owner Capital / Share Capital (መነሻ ካፒታል)', 'type': 'Equity', 'category': 'Equity'},
      {'account_id': '3020', 'account_name': 'Retained Earnings (ያልተከፋፈለ ትርፍ)', 'type': 'Equity', 'category': 'Equity'},
      {'account_id': '4010', 'account_name': 'Sales Revenue - Standard 15% VAT', 'type': 'Revenue', 'category': 'Operating Revenue'},
      {'account_id': '4020', 'account_name': 'Sales Revenue - Zero-Rated / Export (0%)', 'type': 'Revenue', 'category': 'Operating Revenue'},
      {'account_id': '4030', 'account_name': 'Sales Revenue - VAT Exempt', 'type': 'Revenue', 'category': 'Operating Revenue'},
      {'account_id': '4040', 'account_name': 'Service Income (የአገልግሎት ገቢ)', 'type': 'Revenue', 'category': 'Operating Revenue'},
      {'account_id': '5010', 'account_name': 'Cost of Goods Sold (COGS)', 'type': 'Expense', 'category': 'Direct Cost'},
      {'account_id': '6010', 'account_name': 'Salaries & Wages Expense (የደመወዝ ወጪ)', 'type': 'Expense', 'category': 'Operating Expense'},
      {'account_id': '6020', 'account_name': 'Employer Pension Contribution (11%)', 'type': 'Expense', 'category': 'Operating Expense'},
      {'account_id': '6100', 'account_name': 'Office Rent Expense (የቢሮ ኪራይ)', 'type': 'Expense', 'category': 'Operating Expense'},
      {'account_id': '6200', 'account_name': 'Utilities, Telecom & Internet', 'type': 'Expense', 'category': 'Operating Expense'},
      {'account_id': '6300', 'account_name': 'Depreciation Expense (የእርጅና ቅናሽ ወጪ)', 'type': 'Expense', 'category': 'Operating Expense'},
    ];

    for (final acc in defaultAccounts) {
      await db.insert(
        'chart_of_accounts',
        {
          'account_id': acc['account_id'],
          'account_name': acc['account_name'],
          'code': acc['account_id'],
          'name': acc['account_name'],
          'type': acc['type'],
          'category': acc['category'],
          'balance': 0.0,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  // ===========================================================================
  // JOURNAL POSTING & 10-YEAR SOURCE DOCUMENT ARCHIVING
  // ===========================================================================

  Future<void> postJournalLine({
    required String date,
    String referenceNo = '',
    String fsNo = '',
    required String accountId,
    String accountName = '',
    required String description,
    double debit = 0.0,
    double credit = 0.0,
    String sourceType = 'General',
  }) async {
    final db = await database;
    await db.insert('journal_entries', {
      'date': date,
      'reference': referenceNo,
      'reference_no': referenceNo,
      'fs_no': fsNo,
      'account_id': accountId,
      'account_code': accountId,
      'account_name': accountName,
      'description': description,
      'debit': debit,
      'credit': credit,
      'source_type': sourceType,
    });
  }

  Future<void> saveSourceDocument({
    required String docDate,
    required String docType,
    String fsNo = '',
    String referenceNo = '',
    String partyName = '',
    String partyTin = '',
    String description = '',
    bool hasVat = false,
    double baseAmount = 0.0,
    double vatAmount = 0.0,
    double whtAmount = 0.0,
    double netAmount = 0.0,
    double paidAmount = 0.0,
    double balanceDue = 0.0,
    String paymentMethod = 'Cash',
  }) async {
    final db = await database;
    await db.insert('source_documents', {
      'doc_date': docDate,
      'doc_type': docType,
      'fs_no': fsNo,
      'reference_no': referenceNo,
      'party_name': partyName,
      'party_tin': partyTin,
      'description': description,
      'has_vat': hasVat ? 1 : 0,
      'base_amount': baseAmount,
      'vat_amount': vatAmount,
      'wht_amount': whtAmount,
      'net_amount': netAmount,
      'paid_amount': paidAmount,
      'balance_due': balanceDue,
      'payment_method': paymentMethod,
    });
  }

  // ===========================================================================
  // COMPANY PROFILE, PASSWORD & ETHIOPIAN AMENDED TAX CALCULATOR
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

  /// የኢትዮጵያ የተሻሻለው የገቢ ግብር ማስያ (Amended Proclamation No. 1395/2025 - 2,000 ETB Exempt)
  static double calculateEthiopianIncomeTax(double taxableIncome) {
    if (taxableIncome <= 2000) return 0.0;
    if (taxableIncome <= 4000) return (taxableIncome * 0.15) - 300.0;
    if (taxableIncome <= 7000) return (taxableIncome * 0.20) - 500.0;
    if (taxableIncome <= 10000) return (taxableIncome * 0.25) - 850.0;
    if (taxableIncome <= 14000) return (taxableIncome * 0.30) - 1350.0;
    return (taxableIncome * 0.35) - 2050.0;
  }
}

