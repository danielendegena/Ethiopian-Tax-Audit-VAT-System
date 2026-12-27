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
    _database = await _initDB('et_peachtree_mor_ifrs_v6.db');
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
    await db.execute('''
      CREATE TABLE company (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT,
        tin TEXT,
        vat_number TEXT,
        tax_category TEXT DEFAULT 'Category A',
        entity_type TEXT DEFAULT 'PLC',
        business_type TEXT DEFAULT 'Merchandise',
        address TEXT,
        phone TEXT,
        email TEXT,
        vat_registered INTEGER DEFAULT 1,
        fiscal_year_start TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE app_settings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        setting_key TEXT UNIQUE NOT NULL,
        setting_value TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE chart_of_accounts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER DEFAULT 1,
        account_id TEXT NOT NULL,
        account_name TEXT NOT NULL,
        type TEXT NOT NULL,
        liquidity_order INTEGER DEFAULT 50,
        balance REAL DEFAULT 0.0
      )
    ''');

    await db.execute('''
      CREATE TABLE journal_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER DEFAULT 1,
        date TEXT NOT NULL,
        reference_no TEXT,
        fs_no TEXT,
        account_id TEXT NOT NULL,
        account_name TEXT,
        description TEXT,
        debit REAL DEFAULT 0.0,
        credit REAL DEFAULT 0.0,
        source_type TEXT DEFAULT 'General'
      )
    ''');

    await db.execute('''
      CREATE TABLE source_documents (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER DEFAULT 1,
        doc_date TEXT NOT NULL,
        doc_type TEXT NOT NULL,
        fs_no TEXT,
        reference_no TEXT,
        party_name TEXT,
        party_tin TEXT,
        description TEXT,
        supply_category TEXT DEFAULT '15% Standard',
        has_vat INTEGER DEFAULT 0,
        base_amount REAL DEFAULT 0.0,
        vat_amount REAL DEFAULT 0.0,
        wht_rate REAL DEFAULT 0.0,
        wht_amount REAL DEFAULT 0.0,
        net_amount REAL DEFAULT 0.0,
        paid_amount REAL DEFAULT 0.0,
        balance_due REAL DEFAULT 0.0,
        payment_method TEXT DEFAULT 'Cash',
        qr_payload TEXT
      )
    ''');
      await db.execute('''
      CREATE TABLE parties (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER DEFAULT 1,
        type TEXT NOT NULL,
        party_code TEXT,
        name TEXT NOT NULL,
        tin TEXT,
        phone TEXT,
        email TEXT,
        address TEXT,
        credit_limit REAL DEFAULT 0.0,
        has_license INTEGER DEFAULT 1,
        balance REAL DEFAULT 0.0
      )
    ''');

    await db.execute('''
      CREATE TABLE inventory (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER DEFAULT 1,
        item_code TEXT,
        item_name TEXT NOT NULL,
        unit TEXT DEFAULT 'PCs',
        quantity_on_hand REAL DEFAULT 0.0,
        unit_cost REAL DEFAULT 0.0,
        selling_price REAL DEFAULT 0.0,
        vat_type TEXT DEFAULT '15% Standard',
        sales_account_id TEXT,
        inventory_account_id TEXT,
        cogs_account_id TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE employees (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER DEFAULT 1,
        emp_code TEXT,
        full_name TEXT NOT NULL,
        tin TEXT,
        position TEXT,
        hiring_date TEXT,
        emergency_name TEXT,
        emergency_phone TEXT,
        basic_salary REAL DEFAULT 0.0,
        taxable_allowance_type TEXT DEFAULT 'Position Allowance',
        taxable_allowance REAL DEFAULT 0.0,
        non_taxable_allowance_type TEXT DEFAULT 'Transportation Allowance',
        non_taxable_allowance REAL DEFAULT 0.0,
        other_non_taxable_type TEXT DEFAULT 'Medical Allowance',
        other_non_taxable_allowance REAL DEFAULT 0.0,
        other_amount REAL DEFAULT 0.0,
        is_permanent INTEGER DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE payroll_runs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER DEFAULT 1,
        month_year TEXT NOT NULL,
        pay_date TEXT NOT NULL,
        employee_id INTEGER,
        emp_code TEXT,
        employee_name TEXT,
        employee_tin TEXT,
        basic_salary REAL DEFAULT 0.0,
        overtime REAL DEFAULT 0.0,
        taxable_allowance REAL DEFAULT 0.0,
        non_taxable_allowance REAL DEFAULT 0.0,
        other_non_taxable_allowance REAL DEFAULT 0.0,
        bonus REAL DEFAULT 0.0,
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
      CREATE TABLE fixed_assets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER DEFAULT 1,
        asset_code TEXT,
        asset_name TEXT NOT NULL,
        cost REAL DEFAULT 0.0,
        depreciation_rate REAL DEFAULT 20.0,
        purchase_date TEXT,
        accumulated_depreciation REAL DEFAULT 0.0,
        asset_account TEXT,
        dep_expense_account TEXT,
        accum_dep_account TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE bank_reconciliations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER DEFAULT 1,
        bank_account_id TEXT NOT NULL,
        bank_name TEXT,
        statement_date TEXT NOT NULL,
        statement_balance REAL DEFAULT 0.0,
        book_balance REAL DEFAULT 0.0,
        deposits_in_transit REAL DEFAULT 0.0,
        outstanding_checks REAL DEFAULT 0.0,
        bank_error_add REAL DEFAULT 0.0,
        bank_error_deduct REAL DEFAULT 0.0,
        interest_earned REAL DEFAULT 0.0,
        nsf_amount REAL DEFAULT 0.0,
        service_charge REAL DEFAULT 0.0,
        company_error_adjust REAL DEFAULT 0.0,
        adjusted_bank_balance REAL DEFAULT 0.0,
        adjusted_book_balance REAL DEFAULT 0.0,
        difference REAL DEFAULT 0.0,
        notes TEXT
      )
    ''');

    await db.insert('app_settings', {
      'setting_key': 'app_password',
      'setting_value': '1234',
    });
    await db.insert('app_settings', {
      'setting_key': 'active_company_id',
      'setting_value': '1',
    });
  }

  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 3) {
      for (final tbl in [
        'chart_of_accounts',
        'journal_entries',
        'source_documents',
        'parties',
        'inventory',
        'employees',
        'payroll_runs',
        'fixed_assets',
        'bank_reconciliations',
      ]) {
        await _addColumnIfMissing(db, tbl, 'company_id', 'INTEGER DEFAULT 1');
      }
      await _addColumnIfMissing(db, 'parties', 'email', 'TEXT');
      await _addColumnIfMissing(db, 'employees', 'hiring_date', 'TEXT');
      await _addColumnIfMissing(db, 'employees', 'emergency_name', 'TEXT');
      await _addColumnIfMissing(db, 'employees', 'emergency_phone', 'TEXT');
      await _addColumnIfMissing(db, 'employees', 'taxable_allowance_type', "TEXT DEFAULT 'Position Allowance'");
      await _addColumnIfMissing(db, 'employees', 'non_taxable_allowance_type', "TEXT DEFAULT 'Transportation Allowance'");
      await _addColumnIfMissing(db, 'employees', 'other_non_taxable_type', "TEXT DEFAULT 'Medical Allowance'");
      await _addColumnIfMissing(db, 'employees', 'other_non_taxable_allowance', 'REAL DEFAULT 0.0');
      await _addColumnIfMissing(db, 'employees', 'other_amount', 'REAL DEFAULT 0.0');
      await _addColumnIfMissing(db, 'payroll_runs', 'emp_code', 'TEXT');
      await _addColumnIfMissing(db, 'payroll_runs', 'other_non_taxable_allowance', 'REAL DEFAULT 0.0');
      await _addColumnIfMissing(db, 'payroll_runs', 'bonus', 'REAL DEFAULT 0.0');
      await _addColumnIfMissing(db, 'bank_reconciliations', 'bank_error_add', 'REAL DEFAULT 0.0');
      await _addColumnIfMissing(db, 'bank_reconciliations', 'bank_error_deduct', 'REAL DEFAULT 0.0');
      await _addColumnIfMissing(db, 'bank_reconciliations', 'interest_earned', 'REAL DEFAULT 0.0');
      await _addColumnIfMissing(db, 'bank_reconciliations', 'service_charge', 'REAL DEFAULT 0.0');
      await _addColumnIfMissing(db, 'bank_reconciliations', 'company_error_adjust', 'REAL DEFAULT 0.0');
    }
  }

  Future<void> _addColumnIfMissing(Database db, String table, String column, String type) async {
    final info = await db.rawQuery('PRAGMA table_info($table)');
    final exists = info.any((row) => row['name'] == column);
    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $type');
    }
  }

  Future<int> getActiveCompanyId() async {
    final val = await getAppSetting('active_company_id');
    return int.tryParse(val ?? '1') ?? 1;
  }

  Future<void> setActiveCompanyId(int companyId) async {
    await setAppSetting('active_company_id', companyId.toString());
  }

    // ===========================================================================
  // CHART OF ACCOUNTS (MULTI-COMPANY AWARE)
  // ===========================================================================
  Future<int> saveChartAccount({
    required String accountId,
    required String accountName,
    required String type,
    int liquidityOrder = 50,
    double openingBalance = 0.0,
  }) async {
    final db = await database;
    final compId = await getActiveCompanyId();
    final existing = await db.query(
      'chart_of_accounts',
      where: 'company_id = ? AND account_id = ?',
      whereArgs: [compId, accountId.trim()],
    );
    if (existing.isNotEmpty) {
      return db.update(
        'chart_of_accounts',
        {
          'account_name': accountName.trim(),
          'type': type,
          'liquidity_order': liquidityOrder,
          'balance': openingBalance,
        },
        where: 'id = ?',
        whereArgs: [existing.first['id']],
      );
    }
    return db.insert('chart_of_accounts', {
      'company_id': compId,
      'account_id': accountId.trim(),
      'account_name': accountName.trim(),
      'type': type,
      'liquidity_order': liquidityOrder,
      'balance': openingBalance,
    });
  }

  Future<List<Map<String, dynamic>>> getChartOfAccounts({String? type}) async {
    final db = await database;
    final compId = await getActiveCompanyId();
    if (type != null && type.isNotEmpty) {
      return db.query(
        'chart_of_accounts',
        where: 'company_id = ? AND type = ?',
        whereArgs: [compId, type],
        orderBy: 'liquidity_order ASC, account_id ASC',
      );
    }
    return db.query(
      'chart_of_accounts',
      where: 'company_id = ?',
      whereArgs: [compId],
      orderBy: 'liquidity_order ASC, account_id ASC',
    );
  }

  Future<void> deleteChartAccount(int id) async {
    final db = await database;
    await db.delete('chart_of_accounts', where: 'id = ?', whereArgs: [id]);
  }

  // ===========================================================================
  // INVENTORY & FIXED ASSETS SAFE SAVE HELPERS
  // ===========================================================================
  Future<int> saveInventoryItem(Map<String, dynamic> data) async {
    final db = await database;
    final compId = await getActiveCompanyId();
    final payload = Map<String, dynamic>.from(data)..['company_id'] = compId;
    return db.insert('inventory', payload);
  }

  Future<int> saveFixedAsset(Map<String, dynamic> data) async {
    final db = await database;
    final compId = await getActiveCompanyId();
    final payload = Map<String, dynamic>.from(data)..['company_id'] = compId;
    return db.insert('fixed_assets', payload);
  }

  // ===========================================================================
  // JOURNAL & SOURCE DOCUMENTS (MULTI-COMPANY AWARE)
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
    final compId = await getActiveCompanyId();
    await db.insert('journal_entries', {
      'company_id': compId,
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

  Future<int> saveSourceDocument({
    required String docDate,
    required String docType,
    String fsNo = '',
    String referenceNo = '',
    String partyName = '',
    String partyTin = '',
    String description = '',
    String supplyCategory = '15% Standard',
    bool hasVat = false,
    double baseAmount = 0.0,
    double vatAmount = 0.0,
    double whtRate = 0.0,
    double whtAmount = 0.0,
    double netAmount = 0.0,
    double paidAmount = 0.0,
    double balanceDue = 0.0,
    String paymentMethod = 'Cash',
    String qrPayload = '',
  }) async {
    final db = await database;
    final compId = await getActiveCompanyId();
    return db.insert('source_documents', {
      'company_id': compId,
      'doc_date': docDate,
      'doc_type': docType,
      'fs_no': fsNo,
      'reference_no': referenceNo,
      'party_name': partyName,
      'party_tin': partyTin,
      'description': description,
      'supply_category': supplyCategory,
      'has_vat': hasVat ? 1 : 0,
      'base_amount': baseAmount,
      'vat_amount': vatAmount,
      'wht_rate': whtRate,
      'wht_amount': whtAmount,
      'net_amount': netAmount,
      'paid_amount': paidAmount,
      'balance_due': balanceDue,
      'payment_method': paymentMethod,
      'qr_payload': qrPayload,
    });
  }

  Future<List<Map<String, dynamic>>> getSourceDocuments({
    String? docType,
    String? startDate,
    String? endDate,
  }) async {
    final db = await database;
    final compId = await getActiveCompanyId();
    final List<String> where = ['company_id = ?'];
    final List<Object?> args = [compId];
    if (docType != null && docType.isNotEmpty) {
      where.add('doc_type = ?');
      args.add(docType);
    }
    if (startDate != null && startDate.isNotEmpty) {
      where.add('doc_date >= ?');
      args.add(startDate);
    }
    if (endDate != null && endDate.isNotEmpty) {
      where.add('doc_date <= ?');
      args.add(endDate);
    }
    return db.query(
      'source_documents',
      where: where.join(' AND '),
      whereArgs: args,
      orderBy: 'doc_date DESC, id DESC',
    );
  }
   // ===========================================================================
  // RECEIVE MONEY & PAY BILLS
  // ===========================================================================
  Future<void> recordCustomerReceipt({
    required int docId,
    required String receiptDate,
    required String receiptNo,
    required String customerName,
    required String customerTin,
    required double amount,
    required String cashAccountId,
    required String arAccountId,
    required String qrPayload,
  }) async {
    final db = await database;
    final rows = await db.query('source_documents', where: 'id = ?', whereArgs: [docId]);
    if (rows.isEmpty) return;
    final doc = rows.first;
    final newPaid = ((doc['paid_amount'] as num?)?.toDouble() ?? 0.0) + amount;
    final newDue = (((doc['balance_due'] as num?)?.toDouble() ?? 0.0) - amount).clamp(0.0, double.infinity);

    await db.update('source_documents', {'paid_amount': newPaid, 'balance_due': newDue}, where: 'id = ?', whereArgs: [docId]);
    await saveSourceDocument(
      docDate: receiptDate,
      docType: 'Cash Receipt',
      referenceNo: receiptNo,
      fsNo: doc['fs_no']?.toString() ?? '',
      partyName: customerName,
      partyTin: customerTin,
      description: 'Customer Receipt for ${doc['reference_no']}',
      netAmount: amount,
      paidAmount: amount,
      paymentMethod: 'Cash/Bank',
      qrPayload: qrPayload,
    );
    await postJournalLine(
      date: receiptDate,
      referenceNo: receiptNo,
      accountId: cashAccountId,
      accountName: 'Cash / Bank',
      description: 'Receive Money from $customerName ($receiptNo)',
      debit: amount,
      sourceType: 'Receipt',
    );
    await postJournalLine(
      date: receiptDate,
      referenceNo: receiptNo,
      accountId: arAccountId,
      accountName: 'Accounts Receivable',
      description: 'AR Settlement ($customerName)',
      credit: amount,
      sourceType: 'Receipt',
    );
  }

  Future<void> recordVendorPayment({
    required int docId,
    required String paymentDate,
    required String voucherNo,
    required String vendorName,
    required String vendorTin,
    required double amount,
    required String cashAccountId,
    required String apAccountId,
    required String qrPayload,
  }) async {
    final db = await database;
    final rows = await db.query('source_documents', where: 'id = ?', whereArgs: [docId]);
    if (rows.isEmpty) return;
    final doc = rows.first;
    final newPaid = ((doc['paid_amount'] as num?)?.toDouble() ?? 0.0) + amount;
    final newDue = (((doc['balance_due'] as num?)?.toDouble() ?? 0.0) - amount).clamp(0.0, double.infinity);

    await db.update('source_documents', {'paid_amount': newPaid, 'balance_due': newDue}, where: 'id = ?', whereArgs: [docId]);
    await saveSourceDocument(
      docDate: paymentDate,
      docType: 'Payment Voucher',
      referenceNo: voucherNo,
      fsNo: doc['fs_no']?.toString() ?? '',
      partyName: vendorName,
      partyTin: vendorTin,
      description: 'Vendor Payment for ${doc['reference_no']}',
      netAmount: amount,
      paidAmount: amount,
      paymentMethod: 'Cash/Bank',
      qrPayload: qrPayload,
    );
    await postJournalLine(
      date: paymentDate,
      referenceNo: voucherNo,
      accountId: apAccountId,
      accountName: 'Accounts Payable',
      description: 'Pay Vendor Bill - $vendorName ($voucherNo)',
      debit: amount,
      sourceType: 'Payment',
    );
    await postJournalLine(
      date: paymentDate,
      referenceNo: voucherNo,
      accountId: cashAccountId,
      accountName: 'Cash / Bank',
      description: 'Disbursement ($vendorName)',
      credit: amount,
      sourceType: 'Payment',
    );
  }

  // ===========================================================================
  // VAT & WHT DECLARATION QUERIES (MULTI-COMPANY AWARE)
  // ===========================================================================
  Future<Map<String, dynamic>> getMorVatDeclarationData(String startDate, String endDate) async {
    final db = await database;
    final compId = await getActiveCompanyId();
    final sales = await db.rawQuery('''
      SELECT
        COALESCE(SUM(CASE WHEN supply_category = '15% Standard' THEN base_amount ELSE 0 END), 0) AS std_taxable_sales,
        COALESCE(SUM(CASE WHEN supply_category = '0% Zero-Rated' THEN base_amount ELSE 0 END), 0) AS zero_rated_sales,
        COALESCE(SUM(CASE WHEN supply_category = 'Exempt' THEN base_amount ELSE 0 END), 0) AS exempt_sales,
        COALESCE(SUM(vat_amount), 0) AS output_vat
      FROM source_documents
      WHERE company_id = ? AND doc_type = 'Sales Invoice' AND doc_date >= ? AND doc_date <= ?
    ''', [compId, startDate, endDate]);

    final purchases = await db.rawQuery('''
      SELECT
        COALESCE(SUM(CASE WHEN supply_category = '15% Standard' THEN base_amount ELSE 0 END), 0) AS std_taxable_purchases,
        COALESCE(SUM(CASE WHEN supply_category = '0% Zero-Rated' THEN base_amount ELSE 0 END), 0) AS zero_rated_purchases,
        COALESCE(SUM(CASE WHEN supply_category = 'Exempt' THEN base_amount ELSE 0 END), 0) AS exempt_purchases,
        COALESCE(SUM(vat_amount), 0) AS input_vat
      FROM source_documents
      WHERE company_id = ? AND doc_type = 'Purchase Bill' AND doc_date >= ? AND doc_date <= ?
    ''', [compId, startDate, endDate]);

    final s = sales.first;
    final p = purchases.first;
    final outputVat = (s['output_vat'] as num).toDouble();
    final inputVat = (p['input_vat'] as num).toDouble();

    return {
      'std_taxable_sales': (s['std_taxable_sales'] as num).toDouble(),
      'zero_rated_sales': (s['zero_rated_sales'] as num).toDouble(),
      'exempt_sales': (s['exempt_sales'] as num).toDouble(),
      'output_vat': outputVat,
      'std_taxable_purchases': (p['std_taxable_purchases'] as num).toDouble(),
      'zero_rated_purchases': (p['zero_rated_purchases'] as num).toDouble(),
      'exempt_purchases': (p['exempt_purchases'] as num).toDouble(),
      'input_vat': inputVat,
      'net_vat_payable': outputVat - inputVat,
    };
  }

  Future<Map<String, dynamic>> getMorWhtDeclarationData(String startDate, String endDate) async {
    final db = await database;
    final compId = await getActiveCompanyId();
    final rows = await db.rawQuery('''
      SELECT
        COALESCE(SUM(CASE WHEN wht_rate = 3.0 THEN base_amount ELSE 0 END), 0) AS base_3_pct,
        COALESCE(SUM(CASE WHEN wht_rate = 3.0 THEN wht_amount ELSE 0 END), 0) AS wht_3_pct,
        COALESCE(SUM(CASE WHEN wht_rate = 30.0 THEN base_amount ELSE 0 END), 0) AS base_30_pct,
        COALESCE(SUM(CASE WHEN wht_rate = 30.0 THEN wht_amount ELSE 0 END), 0) AS wht_30_pct,
        COALESCE(SUM(CASE WHEN wht_rate NOT IN (3.0, 30.0) AND wht_rate > 0 THEN base_amount ELSE 0 END), 0) AS base_other_pct,
        COALESCE(SUM(CASE WHEN wht_rate NOT IN (3.0, 30.0) AND wht_rate > 0 THEN wht_amount ELSE 0 END), 0) AS wht_other_pct,
        COALESCE(SUM(wht_amount), 0) AS total_wht_payable
      FROM source_documents
      WHERE company_id = ? AND doc_type = 'Purchase Bill' AND wht_amount > 0 AND doc_date >= ? AND doc_date <= ?
    ''', [compId, startDate, endDate]);

    final r = rows.first;
    return {
      'base_3_pct': (r['base_3_pct'] as num).toDouble(),
      'wht_3_pct': (r['wht_3_pct'] as num).toDouble(),
      'base_30_pct': (r['base_30_pct'] as num).toDouble(),
      'wht_30_pct': (r['wht_30_pct'] as num).toDouble(),
      'base_other_pct': (r['base_other_pct'] as num).toDouble(),
      'wht_other_pct': (r['wht_other_pct'] as num).toDouble(),
      'total_wht_payable': (r['total_wht_payable'] as num).toDouble(),
    };
  }

  Future<List<Map<String, dynamic>>> getTrialBalance(String startDate, String endDate) async {
    final db = await database;
    final compId = await getActiveCompanyId();
    return db.rawQuery('''
      SELECT
        c.account_id,
        c.account_name,
        c.type,
        c.liquidity_order,
        c.balance AS opening_balance,
        COALESCE(SUM(j.debit), 0.0) AS total_debit,
        COALESCE(SUM(j.credit), 0.0) AS total_credit
      FROM chart_of_accounts c
      LEFT JOIN journal_entries j
        ON c.account_id = j.account_id
        AND j.company_id = ?
        AND j.date >= ? AND j.date <= ?
      WHERE c.company_id = ?
      GROUP BY c.account_id, c.account_name, c.type, c.liquidity_order, c.balance
      ORDER BY c.liquidity_order ASC, c.account_id ASC
    ''', [compId, startDate, endDate, compId]);
  }

  static double calculateBusinessIncomeTax({
    required String taxCategory,
    required double grossTurnover,
    required double profitBeforeTax,
  }) {
    if (taxCategory == 'Category B') {
      if (grossTurnover <= 0) return 0.0;
      if (grossTurnover <= 100000) return grossTurnover * 0.02;
      if (grossTurnover <= 500000) return grossTurnover * 0.03;
      if (grossTurnover <= 1000000) return grossTurnover * 0.05;
      if (grossTurnover <= 1500000) return grossTurnover * 0.07;
      return grossTurnover * 0.09;
    }
    return profitBeforeTax > 0 ? profitBeforeTax * 0.30 : 0.0;
  }

  static double calculateEthiopianEmploymentTax(double taxableIncome) {
    if (taxableIncome <= 2000) return 0.0;
    if (taxableIncome <= 4000) return (taxableIncome * 0.15) - 300.0;
    if (taxableIncome <= 7000) return (taxableIncome * 0.20) - 500.0;
    if (taxableIncome <= 10000) return (taxableIncome * 0.25) - 850.0;
    if (taxableIncome <= 14000) return (taxableIncome * 0.30) - 1350.0;
    return (taxableIncome * 0.35) - 2050.0;
  }

  // ===========================================================================
  // MULTI-COMPANY PROFILE MANAGEMENT (ADD NEW & OPEN EXISTING)
  // ===========================================================================
  Future<List<Map<String, dynamic>>> getAllCompanies() async {
    final db = await database;
    return db.query('company', orderBy: 'id ASC');
  }

    Future<Map<String, dynamic>?> getCompanyProfile() async {
    final db = await database;
    final compId = await getActiveCompanyId();
    final res = await db.query('company', where: 'id = ?', whereArgs: [compId], limit: 1);
    if (res.isNotEmpty) return res.first;
    final fallback = await db.query('company', limit: 1);
    if (fallback.isNotEmpty) {
      await setActiveCompanyId(fallback.first['id'] as int);
      return fallback.first;
    }
    return null;
  }

  Future<int> addNewCompanyProfile(Map<String, dynamic> data) async {
    final db = await database;
    final newId = await db.insert('company', data);
    await setActiveCompanyId(newId);
    return newId;
  }

  Future<void> saveCompanyProfile(Map<String, dynamic> data) async {
    final db = await database;
    final existing = await getCompanyProfile();
    if (existing == null) {
      final newId = await db.insert('company', data);
      await setActiveCompanyId(newId);
    } else {
      await db.update('company', data, where: 'id = ?', whereArgs: [existing['id']]);
    }
  }

  Future<void> setAppSetting(String key, String value) async {
    final db = await database;
    await db.insert(
      'app_settings',
      {'setting_key': key, 'setting_value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<String?> getAppSetting(String key) async {
    final db = await database;
    final rows = await db.query('app_settings', where: 'setting_key = ?', whereArgs: [key], limit: 1);
    if (rows.isEmpty) return null;
    return rows.first['setting_value']?.toString();
  }

  Future<bool> isActivated() async {
    final status = await getAppSetting('activation_status');
    return status == 'active';
  }

  Future<void> saveActivation({
    required String licenseKey,
    required String deviceId,
    String? customerName,
  }) async {
    await setAppSetting('license_key', licenseKey);
    await setAppSetting('device_id', deviceId);
    await setAppSetting('customer_name', customerName ?? 'Licensed User');
    await setAppSetting('activation_status', 'active');
  }
}
