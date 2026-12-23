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
      version: 3,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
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
        setting_value TEXT NOT NULL,
        `key` TEXT,
        `value` TEXT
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
    await db.execute('''
      CREATE TABLE bank_reconciliations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        bank_account_id TEXT NOT NULL, bank_name TEXT,
        statement_date TEXT NOT NULL,
        statement_balance REAL DEFAULT 0.0, book_balance REAL DEFAULT 0.0,
        deposits_in_transit REAL DEFAULT 0.0,
        outstanding_checks REAL DEFAULT 0.0, nsf_amount REAL DEFAULT 0.0,
        bank_error_increase REAL DEFAULT 0.0,
        bank_error_decrease REAL DEFAULT 0.0,
        other_bank_increase REAL DEFAULT 0.0,
        other_bank_decrease REAL DEFAULT 0.0,
        adjusted_bank_balance REAL DEFAULT 0.0,
        adjusted_book_balance REAL DEFAULT 0.0,
        difference REAL DEFAULT 0.0, notes TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    await _createExtendedTables(db);

    await db.insert('app_settings', {
      'setting_key': 'app_password', 'setting_value': '1234',
      'key': 'app_password', 'value': '1234',
    });
    await _seedDefaultAccounts(db);
  }
    // Safe schema migration: existing records are retained.
  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      final columns = await db.rawQuery('PRAGMA table_info(app_settings)');
      final names = columns.map((row) => row['name'].toString()).toSet();
      if (!names.contains('key')) await db.execute('ALTER TABLE app_settings ADD COLUMN `key` TEXT');
      if (!names.contains('value')) await db.execute('ALTER TABLE app_settings ADD COLUMN `value` TEXT');
      await db.execute('''
        UPDATE app_settings SET `key` = setting_key, `value` = setting_value
        WHERE `key` IS NULL OR `value` IS NULL
      ''');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS bank_reconciliations (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          bank_account_id TEXT NOT NULL, bank_name TEXT,
          statement_date TEXT NOT NULL,
          statement_balance REAL DEFAULT 0.0, book_balance REAL DEFAULT 0.0,
          deposits_in_transit REAL DEFAULT 0.0,
          outstanding_checks REAL DEFAULT 0.0, nsf_amount REAL DEFAULT 0.0,
          bank_error_increase REAL DEFAULT 0.0,
          bank_error_decrease REAL DEFAULT 0.0,
          other_bank_increase REAL DEFAULT 0.0,
          other_bank_decrease REAL DEFAULT 0.0,
          adjusted_bank_balance REAL DEFAULT 0.0,
          adjusted_book_balance REAL DEFAULT 0.0,
          difference REAL DEFAULT 0.0, notes TEXT,
          created_at TEXT DEFAULT CURRENT_TIMESTAMP
        )
      ''');
    }
    if (oldVersion < 3) {
      await _createExtendedTables(db);
    }
  }

  Future<void> _createExtendedTables(Database db) async {
    await db.execute('''CREATE TABLE IF NOT EXISTS tax_configurations (
      id INTEGER PRIMARY KEY AUTOINCREMENT, tax_code TEXT NOT NULL, tax_name TEXT NOT NULL,
      tax_type TEXT NOT NULL, rate REAL NOT NULL DEFAULT 0, calculation_basis TEXT DEFAULT 'exclusive',
      taxpayer_category TEXT, transaction_type TEXT, effective_from TEXT NOT NULL, effective_to TEXT,
      is_active INTEGER NOT NULL DEFAULT 1, created_by TEXT, updated_by TEXT, created_at TEXT DEFAULT CURRENT_TIMESTAMP
    )''');
    await db.execute('''CREATE INDEX IF NOT EXISTS idx_tax_config_lookup ON tax_configurations(tax_code, effective_from, effective_to)''');
    await db.execute('''CREATE TABLE IF NOT EXISTS tax_configuration_audit (
      id INTEGER PRIMARY KEY AUTOINCREMENT, tax_configuration_id INTEGER, action TEXT NOT NULL,
      old_values TEXT, new_values TEXT, changed_by TEXT, changed_at TEXT DEFAULT CURRENT_TIMESTAMP
    )''');
    await db.execute('''CREATE TABLE IF NOT EXISTS role_permissions (
      id INTEGER PRIMARY KEY AUTOINCREMENT, role_name TEXT NOT NULL, permission_code TEXT NOT NULL,
      is_allowed INTEGER NOT NULL DEFAULT 0, UNIQUE(role_name, permission_code)
    )''');
    await db.execute('''CREATE TABLE IF NOT EXISTS document_attachments (
      id INTEGER PRIMARY KEY AUTOINCREMENT, source_document_id INTEGER, transaction_id INTEGER,
      company_id INTEGER, fiscal_year TEXT, document_type TEXT NOT NULL, document_number TEXT,
      original_file_name TEXT NOT NULL, stored_file_path TEXT NOT NULL, mime_type TEXT, file_size INTEGER,
      sha256 TEXT, notes TEXT, uploaded_by TEXT, uploaded_at TEXT DEFAULT CURRENT_TIMESTAMP,
      FOREIGN KEY(source_document_id) REFERENCES source_documents(id),
      FOREIGN KEY(transaction_id) REFERENCES transactions(id)
    )''');
    await db.execute('''CREATE INDEX IF NOT EXISTS idx_docs_fiscal_date ON document_attachments(fiscal_year, uploaded_at)''');
    await db.execute('''CREATE TABLE IF NOT EXISTS report_saved_filters (
      id INTEGER PRIMARY KEY AUTOINCREMENT, report_code TEXT NOT NULL, period_type TEXT NOT NULL,
      start_date TEXT NOT NULL, end_date TEXT NOT NULL, company_id INTEGER, branch_id INTEGER,
      created_by TEXT, created_at TEXT DEFAULT CURRENT_TIMESTAMP
    )''');
    await db.execute('''CREATE TABLE IF NOT EXISTS report_archive (
      id INTEGER PRIMARY KEY AUTOINCREMENT, report_code TEXT NOT NULL, report_title TEXT NOT NULL,
      period_type TEXT NOT NULL, start_date TEXT NOT NULL, end_date TEXT NOT NULL, fiscal_year TEXT,
      file_path TEXT, created_by TEXT, created_at TEXT DEFAULT CURRENT_TIMESTAMP
    )''');
    // Seed role permissions without overwriting any existing configuration.
    for (final role in ['Admin', 'Accountant']) {
      for (final permission in ['tax.view', 'tax.create', 'tax.edit', 'tax.delete', 'tax.history']) {
        final allowed = role == 'Admin' || permission != 'tax.delete';
        await db.insert('role_permissions', {
          'role_name': role, 'permission_code': permission, 'is_allowed': allowed ? 1 : 0,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    }
  }

  Future<void> _seedDefaultAccounts(Database db) async {
    final defaultAccounts = [
      {'account_id': '1010', 'account_name': 'Cash on Hand (釋メ埇 釋堘姇釈樶墺)', 'type': 'Asset', 'category': 'Current Asset'},
      {'account_id': '1020', 'account_name': 'Cash at Bank - CBE / Commercial Banks', 'type': 'Asset', 'category': 'Current Asset'},
      {'account_id': '1100', 'account_name': 'Accounts Receivable (釈ㄡ垰釄搬墵釄搬墺 釄傖埑釅�)', 'type': 'Asset', 'category': 'Current Asset'},
      {'account_id': '1200', 'account_name': 'Inventory / Merchandise Stock', 'type': 'Asset', 'category': 'Current Asset'},
      {'account_id': '1300', 'account_name': 'VAT Receivable (Input VAT)', 'type': 'Asset', 'category': 'Current Asset'},
      {'account_id': '1310', 'account_name': 'Withholding Tax Receivable (3% Prepaid Tax)', 'type': 'Asset', 'category': 'Current Asset'},
      {'account_id': '1500', 'account_name': 'Property, Plant & Equipment (釅嬦垰 釆曖墺釄ㄡ壎釅�)', 'type': 'Asset', 'category': 'Non-Current Asset'},
      {'account_id': '1590', 'account_name': 'Accumulated Depreciation (釈ㄡ壈釋犪埆釅€釄� 釆メ埈釋呩姄)', 'type': 'Asset', 'category': 'Non-Current Asset'},
      {'account_id': '2010', 'account_name': 'Accounts Payable (釈ㄡ垰釆ㄡ崍釄� 釄傖埑釅�)', 'type': 'Liability', 'category': 'Current Liability'},
      {'account_id': '2100', 'account_name': 'VAT Payable (Output VAT)', 'type': 'Liability', 'category': 'Current Liability'},
      {'account_id': '2110', 'account_name': 'Withholding Tax Payable (3% / 30% WHT)', 'type': 'Liability', 'category': 'Current Liability'},
      {'account_id': '2200', 'account_name': 'Employee Income Tax Payable (PAYE)', 'type': 'Liability', 'category': 'Current Liability'},
      {'account_id': '2210', 'account_name': 'Pension Payable (7% + 11% = 18%)', 'type': 'Liability', 'category': 'Current Liability'},
      {'account_id': '2500', 'account_name': 'Long-Term Bank Loan (釈ㄡ埁釋呩垵 釋娽嫓 釅メ嫷釄�)', 'type': 'Liability', 'category': 'Non-Current Liability'},
      {'account_id': '3010', 'account_name': 'Owner Capital / Share Capital (釄樶姁釄� 釆崚釅翅垗)', 'type': 'Equity', 'category': 'Equity'},
      {'account_id': '3020', 'account_name': 'Retained Earnings (釈垗釅搬姩釐嬦崍釄� 釅滇埈釐�)', 'type': 'Equity', 'category': 'Equity'},
      {'account_id': '4010', 'account_name': 'Sales Revenue - Standard 15% VAT', 'type': 'Revenue', 'category': 'Operating Revenue'},
      {'account_id': '4020', 'account_name': 'Sales Revenue - Zero-Rated / Export (0%)', 'type': 'Revenue', 'category': 'Operating Revenue'},
      {'account_id': '4030', 'account_name': 'Sales Revenue - VAT Exempt', 'type': 'Revenue', 'category': 'Operating Revenue'},
      {'account_id': '4040', 'account_name': 'Service Income (釈ㄡ姞釋堘垗釋嶀垘釅� 釋堘墷)', 'type': 'Revenue', 'category': 'Operating Revenue'},
      {'account_id': '5010', 'account_name': 'Cost of Goods Sold (COGS)', 'type': 'Expense', 'category': 'Direct Cost'},
      {'account_id': '6010', 'account_name': 'Salaries & Wages Expense (釈ㄡ嫲釄樶媹釈� 釈堘尓)', 'type': 'Expense', 'category': 'Operating Expense'},
      {'account_id': '6020', 'account_name': 'Employer Pension Contribution (11%)', 'type': 'Expense', 'category': 'Operating Expense'},
      {'account_id': '6100', 'account_name': 'Office Rent Expense (釈ㄡ墷釄� 釆埆釈�)', 'type': 'Expense', 'category': 'Operating Expense'},
      {'account_id': '6200', 'account_name': 'Utilities, Telecom & Internet', 'type': 'Expense', 'category': 'Operating Expense'},
      {'account_id': '6300', 'account_name': 'Depreciation Expense (釈ㄡ姤釄寘釆� 釅呩姄釄� 釈堘尓)', 'type': 'Expense', 'category': 'Operating Expense'},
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
        where: 'setting_key = ? OR `key` = ?',
        whereArgs: ['app_password', 'app_password'], limit: 1);
    if (res.isNotEmpty) {
      final value = res.first['setting_value'] ?? res.first['value'];
      return value?.toString() ?? '1234';
    }
    return '1234';
  }

  Future<void> updateAppPassword(String newPassword) async {
    final db = await database;
    await setAppSetting('app_password', newPassword);
  }

  Future<void> setAppSetting(String key, String value) async {
    final db = await database;
    final rows = await db.query('app_settings',
        where: 'setting_key = ? OR `key` = ?', whereArgs: [key, key], limit: 1);
    final data = {'setting_key': key, 'setting_value': value, 'key': key, 'value': value};
    if (rows.isEmpty) {
      await db.insert('app_settings', data);
    } else {
      await db.update('app_settings', data, where: 'id = ?', whereArgs: [rows.first['id']]);
    }
  }

  Future<String?> getAppSetting(String key) async {
    final db = await database;
    final rows = await db.query('app_settings',
        where: 'setting_key = ? OR `key` = ?', whereArgs: [key, key], limit: 1);
    if (rows.isEmpty) return null;
    return (rows.first['setting_value'] ?? rows.first['value'])?.toString();
  }
  Future<int> saveBankReconciliation({
    required String bankAccountId,
    required String statementDate,
    required double statementBalance,
    required double bookBalance,
    String bankName = '',
    double depositsInTransit = 0.0,
    double outstandingChecks = 0.0,
    double nsfAmount = 0.0,
    double bankErrorIncrease = 0.0,
    double bankErrorDecrease = 0.0,
    double otherBankIncrease = 0.0,
    double otherBankDecrease = 0.0,
    String notes = '',
  }) async {
    final db = await database;
    final adjustedBank = statementBalance + depositsInTransit - outstandingChecks
        + bankErrorIncrease - bankErrorDecrease;
    final adjustedBook = bookBalance - nsfAmount + otherBankIncrease - otherBankDecrease;
    return db.insert('bank_reconciliations', {
      'bank_account_id': bankAccountId, 'bank_name': bankName,
      'statement_date': statementDate, 'statement_balance': statementBalance,
      'book_balance': bookBalance, 'deposits_in_transit': depositsInTransit,
      'outstanding_checks': outstandingChecks, 'nsf_amount': nsfAmount,
      'bank_error_increase': bankErrorIncrease, 'bank_error_decrease': bankErrorDecrease,
      'other_bank_increase': otherBankIncrease, 'other_bank_decrease': otherBankDecrease,
      'adjusted_bank_balance': adjustedBank, 'adjusted_book_balance': adjustedBook,
      'difference': adjustedBank - adjustedBook, 'notes': notes,
    });
  }

  Future<List<Map<String, dynamic>>> getBankReconciliations({
    String? bankAccountId, String? fromDate, String? toDate,
  }) async {
    final db = await database;
    final where = <String>[];
    final args = <Object?>[];
    if (bankAccountId != null && bankAccountId.isNotEmpty) { where.add('bank_account_id = ?'); args.add(bankAccountId); }
    if (fromDate != null && fromDate.isNotEmpty) { where.add('statement_date >= ?'); args.add(fromDate); }
    if (toDate != null && toDate.isNotEmpty) { where.add('statement_date <= ?'); args.add(toDate); }
    return db.query('bank_reconciliations', where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args, orderBy: 'statement_date DESC, id DESC');
  }

  Future<int> deleteBankReconciliation(int id) async {
    final db = await database;
    return db.delete('bank_reconciliations', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> saveTaxConfiguration({
    required String taxCode, required String taxName, required String taxType,
    required double rate, required String effectiveFrom,
    String? effectiveTo, String calculationBasis = 'exclusive',
    String? taxpayerCategory, String? transactionType, required String changedBy,
  }) async {
    final db = await database;
    return db.transaction((txn) async {
      final id = await txn.insert('tax_configurations', {
        'tax_code': taxCode, 'tax_name': taxName, 'tax_type': taxType,
        'rate': rate, 'effective_from': effectiveFrom, 'effective_to': effectiveTo,
        'calculation_basis': calculationBasis, 'taxpayer_category': taxpayerCategory,
        'transaction_type': transactionType, 'created_by': changedBy, 'updated_by': changedBy,
      });
      await txn.insert('tax_configuration_audit', {
        'tax_configuration_id': id, 'action': 'CREATE', 'new_values':
            'code=$taxCode; type=$taxType; rate=$rate; effective_from=$effectiveFrom',
        'changed_by': changedBy,
      });
      return id;
    });
  }

  Future<List<Map<String, dynamic>>> getTaxConfigurations({String? taxType}) async {
    final db = await database;
    return db.query('tax_configurations',
      where: taxType == null ? null : 'tax_type = ?',
      whereArgs: taxType == null ? null : [taxType],
      orderBy: 'tax_code ASC, effective_from DESC');
  }

  Future<List<Map<String, dynamic>>> getJournalReportRows({
    required String startDate, required String endDate,
  }) async {
    final db = await database;
    return db.query('journal_entries', where: 'date >= ? AND date <= ?',
      whereArgs: [startDate, endDate], orderBy: 'date ASC, id ASC');
  }

  Future<int> saveDocumentAttachment({
    int? sourceDocumentId, int? transactionId, int? companyId,
    String? fiscalYear, required String documentType, String? documentNumber,
    required String originalFileName, required String storedFilePath,
    String? mimeType, int? fileSize, String? sha256, String? notes, String? uploadedBy,
  }) async {
    final db = await database;
    return db.insert('document_attachments', {
      'source_document_id': sourceDocumentId, 'transaction_id': transactionId,
      'company_id': companyId, 'fiscal_year': fiscalYear, 'document_type': documentType,
      'document_number': documentNumber, 'original_file_name': originalFileName,
      'stored_file_path': storedFilePath, 'mime_type': mimeType, 'file_size': fileSize,
      'sha256': sha256, 'notes': notes, 'uploaded_by': uploadedBy,
    });
  }

  /// 釈ㄡ姠釅滇嫯釋滇嫬 釈ㄡ壈釄会埢釄堘媿 釈ㄡ寛釅� 釋嶀墺釄� 釄涐埖釈� (Amended Proclamation No. 1395/2025 - 2,000 ETB Exempt)
  static double calculateEthiopianIncomeTax(double taxableIncome) {
    if (taxableIncome <= 2000) return 0.0;
    if (taxableIncome <= 4000) return (taxableIncome * 0.15) - 300.0;
    if (taxableIncome <= 7000) return (taxableIncome * 0.20) - 500.0;
    if (taxableIncome <= 10000) return (taxableIncome * 0.25) - 850.0;
    if (taxableIncome <= 14000) return (taxableIncome * 0.30) - 1350.0;
    return (taxableIncome * 0.35) - 2050.0;
  }
}
