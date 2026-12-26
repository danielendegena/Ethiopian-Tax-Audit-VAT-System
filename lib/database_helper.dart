import 'dart:io';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String dbPath;
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      final dir = await getApplicationDocumentsDirectory();
      dbPath = join(dir.path, 'ethio_tax_ifrs_v3.db');
    } else {
      final path = await getDatabasesPath();
      dbPath = join(path, 'ethio_tax_ifrs_v3.db');
    }

    return await openDatabase(
      dbPath,
      version: 3,
      onCreate: _onCreate,
    );
  }
    Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE app_activation (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        request_code INTEGER,
        is_activated INTEGER DEFAULT 0,
        activated_date TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE company (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT,
        tin_no TEXT,
        vat_reg_no TEXT,
        category TEXT,
        business_entity TEXT,
        business_type TEXT,
        address TEXT,
        phone_no TEXT,
        email TEXT,
        capital REAL DEFAULT 0,
        long_term_loan REAL DEFAULT 0
      )
    ''');

    // 1.1 Chart of Accounts (Empty by default - created by Accountant)
    await db.execute('''
      CREATE TABLE chart_of_accounts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id TEXT UNIQUE,
        account_name TEXT,
        account_type TEXT,
        beginning_balance REAL DEFAULT 0,
        liquidity_rank INTEGER DEFAULT 50
      )
    ''');

    // 1.2 Customers
    await db.execute('''
      CREATE TABLE customers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id TEXT UNIQUE,
        name TEXT,
        tin_no TEXT,
        vat_reg_no TEXT,
        phone TEXT,
        email TEXT,
        address TEXT,
        wht_rate REAL DEFAULT 0.0,
        beginning_balance REAL DEFAULT 0
      )
    ''');

    // 1.3 Vendors
    await db.execute('''
      CREATE TABLE vendors (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        vendor_id TEXT UNIQUE,
        name TEXT,
        tin_no TEXT,
        vat_reg_no TEXT,
        phone TEXT,
        email TEXT,
        address TEXT,
        wht_rate REAL DEFAULT 0.03,
        beginning_payable REAL DEFAULT 0
      )
    ''');

    // 1.4 Inventory Items
    await db.execute('''
      CREATE TABLE inventory (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        item_id TEXT UNIQUE,
        item_name TEXT,
        costing_method TEXT DEFAULT 'FIFO',
        measurement TEXT DEFAULT 'PCs',
        unit_cost REAL DEFAULT 0,
        selling_price REAL DEFAULT 0,
        beginning_units REAL DEFAULT 0,
        beginning_cost_balance REAL DEFAULT 0,
        qty_on_hand REAL DEFAULT 0
      )
    ''');
          // 1.5 Fixed Assets & Intangible Assets
    await db.execute('''
      CREATE TABLE fixed_assets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        asset_id TEXT,
        asset_name TEXT,
        coa_account_id TEXT,
        pool_category TEXT,
        depreciation_rate REAL,
        acquisition_date TEXT,
        cost REAL DEFAULT 0,
        accumulated_dep REAL DEFAULT 0
      )
    ''');

    // 1.6 Employees with Ethiopian Taxable & Non-Taxable Allowances
    await db.execute('''
      CREATE TABLE employees (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        emp_id TEXT UNIQUE,
        full_name TEXT,
        position TEXT,
        phone TEXT,
        email TEXT,
        hiring_date TEXT,
        emergency_name TEXT,
        emergency_address TEXT,
        emergency_phone TEXT,
        basic_salary REAL DEFAULT 0,
        transport_taxable REAL DEFAULT 0,
        transport_nontaxable REAL DEFAULT 0,
        housing_taxable REAL DEFAULT 0,
        housing_nontaxable REAL DEFAULT 0,
        position_taxable REAL DEFAULT 0,
        position_nontaxable REAL DEFAULT 0,
        hardship_taxable REAL DEFAULT 0,
        hardship_nontaxable REAL DEFAULT 0,
        overtime_taxable REAL DEFAULT 0,
        other_taxable REAL DEFAULT 0,
        other_nontaxable REAL DEFAULT 0
      )
    ''');

    // 2. Sales & Invoicing + QR Source Document Data
    await db.execute('''
      CREATE TABLE sales (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT,
        customer_id TEXT,
        customer_name TEXT,
        customer_tin TEXT,
        invoice_no TEXT,
        fs_no TEXT,
        item_name TEXT,
        amount REAL,
        vat_type TEXT,
        vat_amount REAL,
        wht_rate REAL,
        wht_amount REAL,
        total_amount REAL,
        dr_acc_1 TEXT,
        dr_amt_1 REAL DEFAULT 0,
        dr_acc_2 TEXT,
        dr_amt_2 REAL DEFAULT 0,
        dr_acc_3 TEXT,
        dr_amt_3 REAL DEFAULT 0,
        cr_acc_1 TEXT,
        cr_amt_1 REAL DEFAULT 0,
        cr_acc_2 TEXT,
        cr_amt_2 REAL DEFAULT 0,
        cr_acc_3 TEXT,
        cr_amt_3 REAL DEFAULT 0,
        cr_acc_4 TEXT,
        cr_amt_4 REAL DEFAULT 0,
        qr_payload TEXT,
        saved_until TEXT
      )
    ''');

    // 3. Purchases & Receiving Inventory + QR Source Document Data
    await db.execute('''
      CREATE TABLE purchases (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT,
        vendor_id TEXT,
        vendor_name TEXT,
        vendor_tin TEXT,
        bill_no TEXT,
        fs_no TEXT,
        item_name TEXT,
        amount REAL,
        vat_type TEXT,
        vat_amount REAL,
        wht_rate REAL,
        wht_amount REAL,
        total_amount REAL,
        dr_acc_1 TEXT,
        dr_amt_1 REAL DEFAULT 0,
        dr_acc_2 TEXT,
        dr_amt_2 REAL DEFAULT 0,
        dr_acc_3 TEXT,
        dr_amt_3 REAL DEFAULT 0,
        cr_acc_1 TEXT,
        cr_amt_1 REAL DEFAULT 0,
        cr_acc_2 TEXT,
        cr_amt_2 REAL DEFAULT 0,
        qr_payload TEXT,
        saved_until TEXT
      )
    ''');

    // 4. Payroll Registration Sheet Runs
    await db.execute('''
      CREATE TABLE payroll (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT,
        emp_id TEXT,
        employee_name TEXT,
        basic_salary REAL,
        taxable_allowance REAL,
        nontaxable_allowance REAL,
        gross_salary REAL,
        income_tax REAL,
        employee_pension REAL,
        employer_pension REAL,
        net_pay REAL
      )
    ''');

    // 5. Multi-Line General Journal Entries (Double-Entry Dr/Cr)
    await db.execute('''
      CREATE TABLE journal_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        voucher_no TEXT,
        date TEXT,
        reference_no TEXT,
        description TEXT,
        account_id TEXT,
        account_name TEXT,
        debit REAL DEFAULT 0,
        credit REAL DEFAULT 0
      )
    ''');
  }
}

      
