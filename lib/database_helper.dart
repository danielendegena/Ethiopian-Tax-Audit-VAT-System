import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('et_tax_audit_v2.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
    );
  }

  Future _createDB(Database db, int version) async {
    // 1. Company & Taxpayer Profile (Category A & B only - Category C repealed)
    await db.execute('''
      CREATE TABLE company (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        tin TEXT NOT NULL,
        vat_number TEXT,
        tax_category TEXT NOT NULL,
        entity_type TEXT NOT NULL,
        fiscal_year_start TEXT NOT NULL
      )
    ''');

    // 2. Peachtree Chart of Accounts (IFRS Mapped)
    await db.execute('''
      CREATE TABLE chart_of_accounts (
        account_code TEXT PRIMARY KEY,
        account_name TEXT NOT NULL,
        account_type TEXT NOT NULL,
        ifrs_category TEXT NOT NULL,
        normal_balance TEXT NOT NULL
      )
    ''');

    // 3. Double-Entry General Journal (Peachtree Core Engine)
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

    // 4. Sales & Purchases (3 VAT Types + 3% Withholding Tax)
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

    // 5. Employees & New Payroll (2,000+ ETB Brackets + 7% & 11% Pension)
    await db.execute('''
      CREATE TABLE payroll_runs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        pay_date TEXT NOT NULL,
        fiscal_year INTEGER NOT NULL,
        fiscal_month INTEGER NOT NULL,
        employee_name TEXT NOT NULL,
        employee_tin TEXT,
        basic_salary REAL NOT NULL,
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

    // 6. Fixed Assets & Ethiopian Tax Law Depreciation Pools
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

    await _seedDefaultChartOfAccounts(db);
  }

  Future _seedDefaultChartOfAccounts(Database db) async {
    final defaultAccounts = [
      {'code': '1010', 'name': 'Cash on Hand', 'type': 'Asset', 'ifrs': 'Current Asset', 'bal': 'Debit'},
      {'code': '1020', 'name': 'Cash at Bank (CBE / Private Banks)', 'type': 'Asset', 'ifrs': 'Current Asset', 'bal': 'Debit'},
      {'code': '1100', 'name': 'Accounts Receivable', 'type': 'Asset', 'ifrs': 'Current Asset', 'bal': 'Debit'},
      {'code': '1200', 'name': 'Inventory / Merchandise', 'type': 'Asset', 'ifrs': 'Current Asset', 'bal': 'Debit'},
      {'code': '1300', 'name': 'Input VAT Receivable', 'type': 'Asset', 'ifrs': 'Current Asset', 'bal': 'Debit'},
      {'code': '1310', 'name': 'Withholding Tax Receivable (3%)', 'type': 'Asset', 'ifrs': 'Current Asset', 'bal': 'Debit'},
      {'code': '1500', 'name': 'Property, Plant & Equipment', 'type': 'Asset', 'ifrs': 'Non-Current Asset', 'bal': 'Debit'},
      {'code': '1590', 'name': 'Accumulated Depreciation', 'type': 'Asset', 'ifrs': 'Non-Current Asset', 'bal': 'Credit'},
      {'code': '2010', 'name': 'Accounts Payable', 'type': 'Liability', 'ifrs': 'Current Liability', 'bal': 'Credit'},
      {'code': '2100', 'name': 'Output VAT Payable (15%)', 'type': 'Liability', 'ifrs': 'Current Liability', 'bal': 'Credit'},
      {'code': '2110', 'name': 'Withholding Tax Payable (3% / 30%)', 'type': 'Liability', 'ifrs': 'Current Liability', 'bal': 'Credit'},
      {'code': '2120', 'name': 'Payroll Income Tax Payable', 'type': 'Liability', 'ifrs': 'Current Liability', 'bal': 'Credit'},
      {'code': '2130', 'name': 'Pension Payable (18% Total)', 'type': 'Liability', 'ifrs': 'Current Liability', 'bal': 'Credit'},
      {'code': '2140', 'name': 'Business Profit Tax Payable', 'type': 'Liability', 'ifrs': 'Current Liability', 'bal': 'Credit'},
      {'code': '2500', 'name': 'Long-Term Bank Loans', 'type': 'Liability', 'ifrs': 'Non-Current Liability', 'bal': 'Credit'},
      {'code': '3010', 'name': 'Paid-Up Capital / Owner Equity', 'type': 'Equity', 'ifrs': 'Equity', 'bal': 'Credit'},
      {'code': '3020', 'name': 'Retained Earnings', 'type': 'Equity', 'ifrs': 'Equity', 'bal': 'Credit'},
      {'code': '4010', 'name': 'Sales Revenue - Standard VAT (15%)', 'type': 'Revenue', 'ifrs': 'Operating Revenue', 'bal': 'Credit'},
      {'code': '4020', 'name': 'Export Sales - Zero Rated (0%)', 'type': 'Revenue', 'ifrs': 'Operating Revenue', 'bal': 'Credit'},
      {'code': '4030', 'name': 'Exempt Sales Revenue', 'type': 'Revenue', 'ifrs': 'Operating Revenue', 'bal': 'Credit'},
      {'code': '5010', 'name': 'Cost of Goods Sold (COGS)', 'type': 'COGS', 'ifrs': 'Cost of Sales', 'bal': 'Debit'},
      {'code': '6010', 'name': 'Salaries and Wages Expense', 'type': 'Expense', 'ifrs': 'Operating Expense', 'bal': 'Debit'},
      {'code': '6020', 'name': 'Employer Pension Expense (11%)', 'type': 'Expense', 'ifrs': 'Operating Expense', 'bal': 'Debit'},
      {'code': '6030', 'name': 'Rent Expense', 'type': 'Expense', 'ifrs': 'Operating Expense', 'bal': 'Debit'},
      {'code': '6040', 'name': 'Depreciation Expense (Tax Law)', 'type': 'Expense', 'ifrs': 'Operating Expense', 'bal': 'Debit'},
      {'code': '6050', 'name': 'Utilities & Telecom Expense', 'type': 'Expense', 'ifrs': 'Operating Expense', 'bal': 'Debit'},
    ];

    for (var acc in defaultAccounts) {
      await db.insert('chart_of_accounts', {
        'account_code': acc['code'],
        'account_name': acc['name'],
        'account_type': acc['type'],
        'ifrs_category': acc['ifrs'],
        'normal_balance': acc['bal'],
      });
    }
  }

  // =========================================================================
  // ETHIOPIAN TAX LAW CALCULATION ENGINES (2025/2026 UPDATED RULES)
  // =========================================================================

  static double calculatePayrollTax(double taxableIncome) {
    if (taxableIncome <= 2000) return 0.0;
    if (taxableIncome <= 4000) return (taxableIncome * 0.15) - 300.0;
    if (taxableIncome <= 7000) return (taxableIncome * 0.20) - 500.0;
    if (taxableIncome <= 10000) return (taxableIncome * 0.25) - 850.0;
    if (taxableIncome <= 14000) return (taxableIncome * 0.30) - 1350.0;
    return (taxableIncome * 0.35) - 2050.0;
  }

  static double calculateWithholdingTax({
    required double baseAmount,
    required String supplyCategory,
    required bool hasValidTinAndLicense,
  }) {
    if (!hasValidTinAndLicense) {
      return baseAmount * 0.30;
    }
    if (supplyCategory == 'GOODS' && baseAmount > 20000) {
      return baseAmount * 0.03;
    }
    if (supplyCategory == 'SERVICES' && baseAmount > 10000) {
      return baseAmount * 0.03;
    }
    return 0.0;
  }

  static double calculateAnnualProfitTax({
    required String taxCategory,
    required String entityType,
    required double grossTurnover,
    required double netTaxableProfit,
  }) {
    if (taxCategory == 'Category A') {
      if (entityType == 'Body (PLC/SC)') {
        double standardTax = netTaxableProfit > 0 ? netTaxableProfit * 0.30 : 0.0;
        double minAltTax = grossTurnover * 0.025;
        return standardTax > minAltTax ? standardTax : minAltTax;
      } else {
        if (netTaxableProfit <= 24000) return 0.0;
        if (netTaxableProfit <= 48000) return (netTaxableProfit * 0.15) - 3600.0;
        if (netTaxableProfit <= 84000) return (netTaxableProfit * 0.20) - 6000.0;
        if (netTaxableProfit <= 120000) return (netTaxableProfit * 0.25) - 10200.0;
        if (netTaxableProfit <= 168000) return (netTaxableProfit * 0.30) - 16200.0;
        return (netTaxableProfit * 0.35) - 24600.0;
      }
    } else {
      if (grossTurnover <= 100000) return grossTurnover * 0.02;
      if (grossTurnover <= 500000) return grossTurnover * 0.03;
      if (grossTurnover <= 1000000) return grossTurnover * 0.05;
      if (grossTurnover <= 1500000) return grossTurnover * 0.07;
      return grossTurnover * 0.09;
    }
  }

  // =========================================================================
  // AUTOMATIC DOUBLE-ENTRY POSTING HELPERS (PEACHTREE ENGINE)
  // =========================================================================
Future insertTransactionWithJournal(Map<String, dynamic> tx) async {
final db = await instance.database;
await db.transaction((txn) async {
await txn.insert('transactions', tx);
String date = tx['tx_date'];
int year = tx['fiscal_year'];
int month = tx['fiscal_month'];
String ref = tx['invoice_no'];
String party = tx['counterparty_name'];
double base = tx['taxable_amount'];
double vat = tx['vat_amount'];
double wht = tx['wht_amount'];
double net = tx['net_total'];
String vatType = tx['vat_type'];
if (tx['tx_type'] == 'SALE') {
await txn.insert('journal_entries', {
'entry_date': date, 'fiscal_year': year, 'fiscal_month': month,
'reference_no': ref, 'description': 'Sale to $party',
'account_code': '1020', 'debit': net, 'credit': 0.0, 'source_module': 'Sales'
});
if (wht > 0) {
await txn.insert('journal_entries', {
'entry_date': date, 'fiscal_year': year, 'fiscal_month': month,
'reference_no': ref, 'description': '3% WHT Receivable - $party',
'account_code': '1310', 'debit': wht, 'credit': 0.0, 'source_module': 'Sales'
});
}
String revCode = vatType == 'STANDARD_15' ? '4010' : (vatType == 'ZERO_RATED_0' ? '4020' : '4030');
await txn.insert('journal_entries', {
'entry_date': date, 'fiscal_year': year, 'fiscal_month': month,
'reference_no': ref, 'description': 'Sales Revenue ($vatType) - $party',
'account_code': revCode, 'debit': 0.0, 'credit': base, 'source_module': 'Sales'
});
if (vat > 0) {
await txn.insert('journal_entries', {
'entry_date': date, 'fiscal_year': year, 'fiscal_month': month,
'reference_no': ref, 'description': 'Output VAT 15% - $party',
'account_code': '2100', 'debit': 0.0, 'credit': vat, 'source_module': 'Sales'
});
}
} else {
await txn.insert('journal_entries', {
'entry_date': date, 'fiscal_year': year, 'fiscal_month': month,
'reference_no': ref, 'description': 'Purchase from $party',
'account_code': '1200', 'debit': base, 'credit': 0.0, 'source_module': 'Purchase'
});
if (vat > 0 && vatType == 'STANDARD_15') {
await txn.insert('journal_entries', {
'entry_date': date, 'fiscal_year': year, 'fiscal_month': month,
'reference_no': ref, 'description': 'Input VAT 15% - $party',
'account_code': '1300', 'debit': vat, 'credit': 0.0, 'source_module': 'Purchase'
});
}
if (wht > 0) {
await txn.insert('journal_entries', {
'entry_date': date, 'fiscal_year': year, 'fiscal_month': month,
'reference_no': ref, 'description': 'Withholding Tax Payable - $party',
'account_code': '2110', 'debit': 0.0, 'credit': wht, 'source_module': 'Purchase'
});
}
await txn.insert('journal_entries', {
'entry_date': date, 'fiscal_year': year, 'fiscal_month': month,
'reference_no': ref, 'description': 'Payment to $party',
'account_code': '1020', 'debit': 0.0, 'credit': net, 'source_module': 'Purchase'
});
}
});
}
}
