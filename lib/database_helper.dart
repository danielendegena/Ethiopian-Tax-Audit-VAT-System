import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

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
    String path = join(await getDatabasesPath(), 'ethio_peachtree_ifrs_v2.db');
    return await openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    // 1. Activation & App Security
    await db.execute('''
      CREATE TABLE app_activation (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        request_code INTEGER,
        is_activated INTEGER DEFAULT 0,
        activated_date TEXT
      )
    ''');

    // 2. Complete Company Profile (Peachtree Standard)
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

    // 3. Peachtree Chart of Accounts (Ordered by IFRS Liquidity)
    await db.execute('''
      CREATE TABLE chart_of_accounts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id TEXT UNIQUE,
        account_name TEXT,
        account_type TEXT,
        liquidity_rank INTEGER,
        beginning_balance REAL DEFAULT 0
      )
    ''');

    // 4. Maintain Customers (Peachtree Format)
    await db.execute('''
      CREATE TABLE customers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id TEXT,
        name TEXT,
        tin_no TEXT,
        vat_no TEXT,
        address TEXT,
        phone TEXT,
        credit_limit REAL DEFAULT 0,
        beginning_balance REAL DEFAULT 0
      )
    ''');

    // 5. Maintain Vendors (Peachtree Format with TIN/License for 3% vs 30% WHT)
    await db.execute('''
      CREATE TABLE vendors (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        vendor_id TEXT,
        name TEXT,
        tin_no TEXT,
        has_valid_license INTEGER DEFAULT 1,
        address TEXT,
        phone TEXT,
        beginning_balance REAL DEFAULT 0
      )
    ''');

    // 6. Maintain Inventory Items (Peachtree Format)
    await db.execute('''
      CREATE TABLE inventory (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        item_id TEXT,
        description TEXT,
        item_class TEXT,
        unit_cost REAL DEFAULT 0,
        selling_price REAL DEFAULT 0,
        qty_on_hand REAL DEFAULT 0,
        vat_status TEXT DEFAULT 'Standard 15%'
      )
    ''');

    // 7. Maintain Fixed Assets (Tax Depreciation Pools)
    await db.execute('''
      CREATE TABLE fixed_assets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        asset_id TEXT,
        asset_name TEXT,
        pool_category TEXT,
        cost REAL DEFAULT 0,
        depreciation_rate REAL DEFAULT 0.20,
        purchase_date TEXT
      )
    ''');

    // 8. Maintain Employees (Peachtree Payroll Setup)
    await db.execute('''
      CREATE TABLE employees (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        emp_id TEXT,
        full_name TEXT,
        position TEXT,
        basic_salary REAL DEFAULT 0,
        taxable_allowance REAL DEFAULT 0,
        non_taxable_allowance REAL DEFAULT 0
      )
    ''');

    // 9. Sales Transactions
    await db.execute('''
      CREATE TABLE sales (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT,
        customer_name TEXT,
        customer_tin TEXT,
        invoice_no TEXT,
        amount REAL,
        vat_type TEXT,
        vat_amount REAL,
        wht_amount REAL,
        total_amount REAL,
        payment_method TEXT
      )
    ''');

    // 10. Purchases & Expenses Transactions
    await db.execute('''
      CREATE TABLE purchases (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT,
        vendor_name TEXT,
        vendor_tin TEXT,
        invoice_no TEXT,
        category TEXT,
        amount REAL,
        vat_type TEXT,
        vat_amount REAL,
        wht_rate REAL DEFAULT 0,
        wht_amount REAL,
        total_amount REAL,
        payment_method TEXT
      )
    ''');

    // 11. Payroll Runs
    await db.execute('''
      CREATE TABLE payroll (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT,
        employee_name TEXT,
        gross_salary REAL,
        income_tax REAL,
        employee_pension REAL,
        employer_pension REAL,
        net_pay REAL
      )
    ''');

    // Seed Default Peachtree Chart of Accounts (Less Liquid -> More Liquid)
    await _seedDefaultAccounts(db);
  }

  Future<void> _seedDefaultAccounts(Database db) async {
    final defaults = [
      {'account_id': '1100', 'account_name': 'Land & Buildings (PPE)', 'account_type': 'Non-Current Asset', 'liquidity_rank': 1},
      {'account_id': '1200', 'account_name': 'Machinery & Vehicles', 'account_type': 'Non-Current Asset', 'liquidity_rank': 2},
      {'account_id': '1300', 'account_name': 'Office Furniture & Computers', 'account_type': 'Non-Current Asset', 'liquidity_rank': 3},
      {'account_id': '1400', 'account_name': 'Merchandise Inventory', 'account_type': 'Current Asset', 'liquidity_rank': 4},
      {'account_id': '1500', 'account_name': 'Accounts & Note Receivable', 'account_type': 'Current Asset', 'liquidity_rank': 5},
      {'account_id': '1550', 'account_name': 'Withholding Tax Receivable (3%)', 'account_type': 'Current Asset', 'liquidity_rank': 6},
      {'account_id': '1600', 'account_name': 'Cash on Hand & at Bank', 'account_type': 'Current Asset', 'liquidity_rank': 7},
      {'account_id': '3100', 'account_name': 'Paid-in Capital', 'account_type': 'Capital', 'liquidity_rank': 8},
      {'account_id': '3200', 'account_name': 'Retained Earnings', 'account_type': 'Capital', 'liquidity_rank': 9},
      {'account_id': '2500', 'account_name': 'Long-Term Bank Loan', 'account_type': 'Non-Current Liability', 'liquidity_rank': 10},
      {'account_id': '2100', 'account_name': 'Accounts & Notes Payable', 'account_type': 'Current Liability', 'liquidity_rank': 11},
      {'account_id': '2200', 'account_name': 'VAT Payable (15%)', 'account_type': 'Current Liability', 'liquidity_rank': 12},
      {'account_id': '2300', 'account_name': 'WHT & Payroll Tax Payable', 'account_type': 'Current Liability', 'liquidity_rank': 13},
      {'account_id': '2400', 'account_name': 'Pension Payable (7% + 11%)', 'account_type': 'Current Liability', 'liquidity_rank': 14},
      {'account_id': '4100', 'account_name': 'Sales Revenue', 'account_type': 'Revenue', 'liquidity_rank': 15},
      {'account_id': '5100', 'account_name': 'Cost of Goods Sold', 'account_type': 'Expense', 'liquidity_rank': 16},
      {'account_id': '6100', 'account_name': 'Operating & Admin Expenses', 'account_type': 'Expense', 'liquidity_rank': 17},
    ];

    for (var acc in defaults) {
      await db.insert('chart_of_accounts', acc);
    }
  }
}
    // 12. General Journal Entries (Peachtree Accounting Tasks)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS journal_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT,
        reference_no TEXT,
        description TEXT,
        debit_account TEXT,
        credit_account TEXT,
        amount REAL
      )
    ''');
