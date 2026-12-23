import 'dart:io';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('et_tax_audit_v3.db');
    return _database!;
  }

  Future<Database> _initDB(String fileName) async {
    Directory docsDir = await getApplicationDocumentsDirectory();
    String dbPath = join(docsDir.path, 'ET_Tax_Accounting_Data');
    await Directory(dbPath).create(recursive: true);
    String path = join(dbPath, fileName);

    return await openDatabase(
      path,
      version: 4,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    await _createDB(db, newVersion);
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_settings (
        key TEXT PRIMARY KEY,
        value TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS company (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        tin TEXT NOT NULL,
        vat_number TEXT,
        category TEXT,
        entity_type TEXT,
        business_type TEXT,
        address TEXT,
        phone TEXT,
        email TEXT,
        is_vat_registered INTEGER DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS chart_of_accounts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id TEXT UNIQUE NOT NULL,
        account_name TEXT NOT NULL,
        account_type TEXT NOT NULL
      )
    ''');
        await db.execute('''
      CREATE TABLE IF NOT EXISTS parties (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        party_type TEXT NOT NULL,
        name TEXT NOT NULL,
        tin TEXT,
        address TEXT,
        phone TEXT,
        email TEXT,
        credit_limit REAL DEFAULT 0.0,
        has_valid_license INTEGER DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS inventory (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        item_code TEXT,
        description TEXT NOT NULL,
        category TEXT DEFAULT 'General',
        account_id TEXT DEFAULT '4000',
        unit_price REAL DEFAULT 0.0,
        cost_price REAL DEFAULT 0.0,
        quantity REAL DEFAULT 0.0
      )
    ''');

    // Fixed Assets Table (Ethiopian Tax Depreciation Rates)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS fixed_assets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        asset_code TEXT,
        asset_name TEXT NOT NULL,
        tax_category TEXT NOT NULL,
        depreciation_rate REAL DEFAULT 20.0,
        acquisition_date TEXT NOT NULL,
        cost REAL DEFAULT 0.0,
        accumulated_dep REAL DEFAULT 0.0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        trans_type TEXT NOT NULL,
        date TEXT NOT NULL,
        reference_no TEXT,
        fs_no TEXT,
        party_id INTEGER,
        party_name TEXT,
        party_tin TEXT,
        inventory_id INTEGER,
        account_id TEXT,
        category_name TEXT,
        description TEXT,
        quantity REAL DEFAULT 1.0,
        vat_type TEXT DEFAULT 'Standard 15%',
        base_amount REAL DEFAULT 0.0,
        vat_amount REAL DEFAULT 0.0,
        wht_amount REAL DEFAULT 0.0,
        total_amount REAL DEFAULT 0.0,
        paid_amount REAL DEFAULT 0.0,
        balance_due REAL DEFAULT 0.0,
        payment_method TEXT DEFAULT 'Cash'
      )
    ''');
        await db.execute('''
      CREATE TABLE IF NOT EXISTS journal_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        reference_no TEXT,
        fs_no TEXT,
        account_id TEXT NOT NULL,
        account_name TEXT NOT NULL,
        description TEXT,
        debit REAL DEFAULT 0.0,
        credit REAL DEFAULT 0.0,
        source_type TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS source_documents (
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
        payment_method TEXT,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS employees (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        emp_id TEXT,
        full_name TEXT NOT NULL,
        tin TEXT,
        position TEXT,
        basic_salary REAL DEFAULT 0.0,
        taxable_allowance_type TEXT DEFAULT 'None',
        taxable_allowance REAL DEFAULT 0.0,
        non_taxable_allowance_type TEXT DEFAULT 'None',
        non_taxable_allowance REAL DEFAULT 0.0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS payroll_runs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        pay_date TEXT NOT NULL,
        period_label TEXT,
        emp_name TEXT NOT NULL,
        emp_tin TEXT,
        basic_salary REAL DEFAULT 0.0,
        taxable_allowance_type TEXT,
        taxable_allowance REAL DEFAULT 0.0,
        non_taxable_allowance_type TEXT,
        non_taxable_allowance REAL DEFAULT 0.0,
        overtime REAL DEFAULT 0.0,
        taxable_gross_pay REAL DEFAULT 0.0,
        total_gross_pay REAL DEFAULT 0.0,
        income_tax REAL DEFAULT 0.0,
        emp_pension_7 REAL DEFAULT 0.0,
        comp_pension_11 REAL DEFAULT 0.0,
        other_deductions REAL DEFAULT 0.0,
        net_pay REAL DEFAULT 0.0
      )
    ''');

    await _seedDefaultData(db);
  }
    Future<void> _seedDefaultData(Database db) async {
    final accCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM chart_of_accounts'),
    );
    if ((accCount ?? 0) == 0) {
      final defaults = [
        {'account_id': '1000', 'account_name': 'Cash on Hand', 'account_type': 'Asset'},
        {'account_id': '1010', 'account_name': 'Cash at Bank', 'account_type': 'Asset'},
        {'account_id': '1100', 'account_name': 'Accounts Receivable', 'account_type': 'Asset'},
        {'account_id': '1200', 'account_name': 'Withholding Tax Receivable (3%)', 'account_type': 'Asset'},
        {'account_id': '1300', 'account_name': 'Inventory / Merchandise Stock', 'account_type': 'Asset'},
        {'account_id': '1400', 'account_name': 'VAT Receivable (Input VAT)', 'account_type': 'Asset'},
        {'account_id': '1500', 'account_name': 'Property, Plant & Equipment', 'account_type': 'Asset'},
        {'account_id': '1510', 'account_name': 'Accumulated Depreciation', 'account_type': 'Asset'},
        {'account_id': '2000', 'account_name': 'Accounts Payable', 'account_type': 'Liability'},
        {'account_id': '2100', 'account_name': 'VAT Payable (Output VAT)', 'account_type': 'Liability'},
        {'account_id': '2200', 'account_name': 'Withholding Tax Payable', 'account_type': 'Liability'},
        {'account_id': '2300', 'account_name': 'Payroll Income Tax Payable', 'account_type': 'Liability'},
        {'account_id': '2400', 'account_name': 'Pension Payable (7% + 11%)', 'account_type': 'Liability'},
        {'account_id': '3000', 'account_name': 'Owner / Paid-in Capital', 'account_type': 'Equity'},
        {'account_id': '3100', 'account_name': 'Retained Earnings', 'account_type': 'Equity'},
        {'account_id': '4000', 'account_name': 'Sales & Service Revenue', 'account_type': 'Revenue'},
        {'account_id': '5000', 'account_name': 'Cost of Goods Sold', 'account_type': 'Expense'},
        {'account_id': '5100', 'account_name': 'Salaries & Allowances Expense', 'account_type': 'Expense'},
        {'account_id': '5200', 'account_name': 'Employer Pension Expense (11%)', 'account_type': 'Expense'},
        {'account_id': '5300', 'account_name': 'General & Admin Expense', 'account_type': 'Expense'},
        {'account_id': '5400', 'account_name': 'Tax Depreciation Expense', 'account_type': 'Expense'},
      ];
      for (var acc in defaults) {
        await db.insert('chart_of_accounts', acc);
      }
    }

    final partyCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM parties'),
    );
    if ((partyCount ?? 0) == 0) {
      await db.insert('parties', {
        'party_type': 'Customer',
        'name': 'Walk-in / Default Customer',
        'tin': '0000000000',
        'address': 'Addis Ababa',
        'phone': '+251900000000',
        'email': 'customer@example.com',
        'credit_limit': 100000.0,
        'has_valid_license': 1,
      });
      await db.insert('parties', {
        'party_type': 'Vendor',
        'name': 'General / Default Supplier',
        'tin': '0000000001',
        'address': 'Addis Ababa',
        'phone': '+251900000001',
        'email': 'vendor@example.com',
        'credit_limit': 0.0,
        'has_valid_license': 1,
      });
    }

    final invCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM inventory'),
    );
    if ((invCount ?? 0) == 0) {
      await db.insert('inventory', {
        'item_code': 'ITEM-001',
        'description': 'Default Merchandise / Service Item',
        'category': 'General',
        'account_id': '4000',
        'unit_price': 1000.0,
        'cost_price': 700.0,
        'quantity': 100.0,
      });
    }
  }

  Future<void> saveSourceDocument({
    required String docDate,
    required String docType,
    required String fsNo,
    required String referenceNo,
    required String partyName,
    required String partyTin,
    required String description,
    required bool hasVat,
    required double baseAmount,
    required double vatAmount,
    required double whtAmount,
    required double netAmount,
    required double paidAmount,
    required double balanceDue,
    required String paymentMethod,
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
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> postJournalLine({
    required String date,
    required String referenceNo,
    required String fsNo,
    required String accountId,
    required String accountName,
    required String description,
    required double debit,
    required double credit,
    required String sourceType,
  }) async {
    final db = await database;
    await db.insert('journal_entries', {
      'date': date,
      'reference_no': referenceNo,
      'fs_no': fsNo,
      'account_id': accountId,
      'account_name': accountName,
      'description': description,
      'debit': debit,
      'credit': credit,
      'source_type': sourceType,
    });
  }
}

