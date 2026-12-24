import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
class DatabaseHelper {
  DatabaseHelper._privateConstructor();

  static final DatabaseHelper instance =
      DatabaseHelper._privateConstructor();

  static Database? _database;

  static const int databaseVersion = 4;
  static const String databaseName = 'af_accounting.db';

  Future<Database> get database async {
    if (_database != null) return _database!;

    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, databaseName);

    return openDatabase(
      path,
      version: databaseVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(
    Database db,
    int version,
  ) async {
    await _createTables(db);
  }

  Future<void> _onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await _createAdditionalTables(db);
    }

    if (oldVersion < 3) {
      await _createActivationTable(db);
    }

    if (oldVersion < 4) {
      await _createNewSystemTables(db);
    }
  }

  Future<void> _createTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS accounts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id TEXT,
        code TEXT UNIQUE,
        account_name TEXT NOT NULL,
        name TEXT,
        type TEXT,
        category TEXT,
        balance REAL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS parties (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT,
        name TEXT NOT NULL,
        tin TEXT,
        phone TEXT,
        address TEXT,
        credit_limit REAL DEFAULT 0,
        has_license INTEGER DEFAULT 1,
        balance REAL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS inventory (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        item_code TEXT,
        item_name TEXT NOT NULL,
        quantity_on_hand REAL DEFAULT 0,
        unit TEXT,
        unit_cost REAL DEFAULT 0,
        selling_price REAL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS fixed_assets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        asset_name TEXT NOT NULL,
        cost REAL DEFAULT 0,
        depreciation_rate REAL DEFAULT 20,
        purchase_date TEXT,
        accumulated_depreciation REAL DEFAULT 0,
        asset_account TEXT DEFAULT '1500',
        dep_expense_account TEXT DEFAULT '6300',
        accum_dep_account TEXT DEFAULT '1590'
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS journal_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT,
        reference TEXT,
        reference_no TEXT,
        account_id TEXT,
        account_code TEXT,
        description TEXT,
        debit REAL DEFAULT 0,
        credit REAL DEFAULT 0,
        source_type TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS depreciation_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        asset_id INTEGER NOT NULL,
        period TEXT NOT NULL,
        amount REAL NOT NULL,
        posted_date TEXT NOT NULL,
        UNIQUE(asset_id, period)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS companies (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_name TEXT NOT NULL,
        tin TEXT,
        address TEXT,
        phone TEXT,
        fiscal_year TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS customers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        tin TEXT,
        phone TEXT,
        address TEXT,
        balance REAL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS vendors (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        tin TEXT,
        phone TEXT,
        address TEXT,
        has_license INTEGER DEFAULT 1,
        balance REAL DEFAULT 0
      )
    ''');

    await _createAdditionalTables(db);
    await _createActivationTable(db);
    await _createNewSystemTables(db);
  }

  Future<void> _createAdditionalTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS source_documents (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        source_type TEXT NOT NULL,
        reference_no TEXT,
        document_date TEXT,
        party_name TEXT,
        description TEXT,
        total_amount REAL DEFAULT 0,
        vat_amount REAL DEFAULT 0,
        status TEXT DEFAULT 'Draft',
        created_at TEXT
      )
    ''');
  }

  Future<void> _createActivationTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS activation (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        license_key TEXT NOT NULL,
        customer_name TEXT,
        device_id TEXT NOT NULL,
        activated_at TEXT NOT NULL,
        expires_at TEXT,
        status TEXT NOT NULL DEFAULT 'active'
      )
    ''');
  }

  // NEW TABLES WILL BE COMPLETED IN PART 2 AND PART 3.

  Future<void> _createNewSystemTables(Database db) async {
    // Reserved for new system tables.
  }

  // EXISTING SOURCE DOCUMENT METHODS
  Future<int> saveSourceDocument({
    required String sourceType,
    required String referenceNo,
    required String documentDate,
    required String partyName,
    required String description,
    required double totalAmount,
    double vatAmount = 0,
    String status = 'Draft',
  }) async {
    final db = await database;

    return db.insert('source_documents', {
      'source_type': sourceType,
      'reference_no': referenceNo,
      'document_date': documentDate,
      'party_name': partyName,
      'description': description,
      'total_amount': totalAmount,
      'vat_amount': vatAmount,
      'status': status,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<int> postJournalLine({
    required String date,
    String? reference,
    String? referenceNo,
    String? accountId,
    String? accountCode,
    required String description,
    double debit = 0,
    double credit = 0,
    String? sourceType,
  }) async {
    final db = await database;

    return db.insert('journal_entries', {
      'date': date,
      'reference': reference,
      'reference_no': referenceNo,
      'account_id': accountId,
      'account_code': accountCode,
      'description': description,
      'debit': debit,
      'credit': credit,
      'source_type': sourceType,
    });
  }

  Future<List<Map<String, dynamic>>> getJournalReportRows({
    required String startDate,
    required String endDate,
  }) async {
    final db = await database;

    return db.query(
      'journal_entries',
      where: 'date >= ? AND date <= ?',
      whereArgs: [startDate, endDate],
      orderBy: 'date ASC, id ASC',
    );
  }

  Future<List<Map<String, dynamic>>> getSourceDocuments({
    String? sourceType,
  }) async {
    final db = await database;

    if (sourceType == null) {
      return db.query(
        'source_documents',
        orderBy: 'id DESC',
      );
    }

    return db.query(
      'source_documents',
      where: 'source_type = ?',
      whereArgs: [sourceType],
      orderBy: 'id DESC',
    );
  }

  // ACTIVATION METHODS WILL BE CONTINUED IN PART 3.
  
  // =====================================================
  // PART 2: BUSINESS, SALES, PURCHASES, VAT AND PAYROLL
  // =====================================================

    Future<void> _createNewSystemTables(Database db) async {
    await _createFinalSystemTables(db);
    }
    // BRANCHES
    await db.execute('''
      CREATE TABLE IF NOT EXISTS branches (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER,
        branch_name TEXT NOT NULL,
        branch_code TEXT,
        address TEXT,
        phone TEXT,
        created_at TEXT
      )
    ''');

    // TAXPAYERS
    await db.execute('''
      CREATE TABLE IF NOT EXISTS taxpayers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER,
        branch_id INTEGER,
        taxpayer_name TEXT NOT NULL,
        tin TEXT,
        tax_type TEXT,
        address TEXT,
        phone TEXT,
        status TEXT DEFAULT 'Active'
      )
    ''');

    // SALES
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sales (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER,
        branch_id INTEGER,
        taxpayer_id INTEGER,
        invoice_no TEXT,
        customer_id INTEGER,
        customer_name TEXT,
        invoice_date TEXT,
        subtotal REAL DEFAULT 0,
        discount REAL DEFAULT 0,
        taxable_amount REAL DEFAULT 0,
        vat_rate REAL DEFAULT 15,
        vat_amount REAL DEFAULT 0,
        total_amount REAL DEFAULT 0,
        payment_status TEXT DEFAULT 'Unpaid',
        status TEXT DEFAULT 'Draft',
        created_at TEXT
      )
    ''');

    // SALES ITEMS
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sales_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sale_id INTEGER NOT NULL,
        item_code TEXT,
        description TEXT,
        quantity REAL DEFAULT 0,
        unit_price REAL DEFAULT 0,
        discount REAL DEFAULT 0,
        taxable_amount REAL DEFAULT 0,
        vat_amount REAL DEFAULT 0,
        total_amount REAL DEFAULT 0
      )
    ''');

    // PURCHASES
    await db.execute('''
      CREATE TABLE IF NOT EXISTS purchases (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER,
        branch_id INTEGER,
        taxpayer_id INTEGER,
        invoice_no TEXT,
        vendor_id INTEGER,
        vendor_name TEXT,
        vendor_tin TEXT,
        invoice_date TEXT,
        subtotal REAL DEFAULT 0,
        taxable_amount REAL DEFAULT 0,
        vat_rate REAL DEFAULT 15,
        vat_amount REAL DEFAULT 0,
        total_amount REAL DEFAULT 0,
        eligible_input_vat REAL DEFAULT 0,
        payment_status TEXT DEFAULT 'Unpaid',
        status TEXT DEFAULT 'Draft',
        created_at TEXT
      )
    ''');

    // PURCHASE ITEMS
    await db.execute('''
      CREATE TABLE IF NOT EXISTS purchase_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        purchase_id INTEGER NOT NULL,
        item_code TEXT,
        description TEXT,
        quantity REAL DEFAULT 0,
        unit_price REAL DEFAULT 0,
        taxable_amount REAL DEFAULT 0,
        vat_amount REAL DEFAULT 0,
        total_amount REAL DEFAULT 0
      )
    ''');

    // VAT TRANSACTIONS
    await db.execute('''
      CREATE TABLE IF NOT EXISTS vat_transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER,
        branch_id INTEGER,
        taxpayer_id INTEGER,
        transaction_type TEXT NOT NULL,
        reference_no TEXT,
        transaction_date TEXT,
        taxable_amount REAL DEFAULT 0,
        vat_rate REAL DEFAULT 15,
        vat_amount REAL DEFAULT 0,
        eligible_amount REAL DEFAULT 0,
        description TEXT,
        created_at TEXT
      )
    ''');

    // VAT DECLARATIONS
    await db.execute('''
      CREATE TABLE IF NOT EXISTS vat_declarations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER,
        taxpayer_id INTEGER,
        tax_period TEXT NOT NULL,
        start_date TEXT,
        end_date TEXT,
        total_sales REAL DEFAULT 0,
        taxable_sales REAL DEFAULT 0,
        output_vat REAL DEFAULT 0,
        total_purchases REAL DEFAULT 0,
        eligible_input_vat REAL DEFAULT 0,
        vat_payable REAL DEFAULT 0,
        vat_credit REAL DEFAULT 0,
        declaration_status TEXT DEFAULT 'Draft',
        created_at TEXT
      )
    ''');

    // EMPLOYEES
    await db.execute('''
      CREATE TABLE IF NOT EXISTS employees (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER,
        branch_id INTEGER,
        employee_no TEXT,
        full_name TEXT NOT NULL,
        tin TEXT,
        phone TEXT,
        position TEXT,
        basic_salary REAL DEFAULT 0,
        employment_date TEXT,
        status TEXT DEFAULT 'Active'
      )
    ''');

    // PAYROLL
    await db.execute('''
      CREATE TABLE IF NOT EXISTS payroll (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER,
        branch_id INTEGER,
        payroll_period TEXT NOT NULL,
        payment_date TEXT,
        total_gross_salary REAL DEFAULT 0,
        total_tax REAL DEFAULT 0,
        total_deductions REAL DEFAULT 0,
        total_net_salary REAL DEFAULT 0,
        status TEXT DEFAULT 'Draft',
        created_at TEXT
      )
    ''');

    // PAYROLL ITEMS
    await db.execute('''
      CREATE TABLE IF NOT EXISTS payroll_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        payroll_id INTEGER NOT NULL,
        employee_id INTEGER NOT NULL,
        basic_salary REAL DEFAULT 0,
        overtime REAL DEFAULT 0,
        allowances REAL DEFAULT 0,
        gross_salary REAL DEFAULT 0,
        employment_tax REAL DEFAULT 0,
        pension REAL DEFAULT 0,
        other_deductions REAL DEFAULT 0,
        net_salary REAL DEFAULT 0
      )
    ''');

  }
  
  // =====================================================
  // PART 3: ACCOUNTING, AUDIT, RECEIPTS AND REPORTS
  // =====================================================

  Future<void> _createFinalSystemTables(Database db) async {

    // ACCOUNTING TASKS
    await db.execute('''
      CREATE TABLE IF NOT EXISTS accounting_tasks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER,
        branch_id INTEGER,
        task_title TEXT NOT NULL,
        description TEXT,
        assigned_to TEXT,
        start_date TEXT,
        due_date TEXT,
        priority TEXT DEFAULT 'Normal',
        status TEXT DEFAULT 'Pending',
        created_at TEXT
      )
    ''');

    // JOURNAL BATCHES
    await db.execute('''
      CREATE TABLE IF NOT EXISTS journal_batches (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER,
        branch_id INTEGER,
        batch_no TEXT,
        transaction_date TEXT,
        description TEXT,
        total_debit REAL DEFAULT 0,
        total_credit REAL DEFAULT 0,
        status TEXT DEFAULT 'Draft',
        created_at TEXT
      )
    ''');

    // GENERAL LEDGER SETTINGS
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ledger_periods (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER,
        fiscal_year TEXT,
        period_name TEXT,
        start_date TEXT,
        end_date TEXT,
        status TEXT DEFAULT 'Open'
      )
    ''');

    // FINANCIAL STATEMENT RECORDS
    await db.execute('''
      CREATE TABLE IF NOT EXISTS financial_reports (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER,
        branch_id INTEGER,
        report_type TEXT NOT NULL,
        start_date TEXT,
        end_date TEXT,
        report_data TEXT,
        created_at TEXT
      )
    ''');

    // TAX AUDIT REPORTS
    await db.execute('''
      CREATE TABLE IF NOT EXISTS tax_audit_reports (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER,
        branch_id INTEGER,
        taxpayer_id INTEGER,
        report_no TEXT,
        audit_type TEXT,
        start_date TEXT,
        end_date TEXT,
        total_sales REAL DEFAULT 0,
        total_purchases REAL DEFAULT 0,
        declared_vat REAL DEFAULT 0,
        assessed_vat REAL DEFAULT 0,
        tax_difference REAL DEFAULT 0,
        findings TEXT,
        recommendations TEXT,
        report_status TEXT DEFAULT 'Draft',
        created_at TEXT
      )
    ''');

    // AUDIT FINDINGS
    await db.execute('''
      CREATE TABLE IF NOT EXISTS audit_findings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        audit_report_id INTEGER NOT NULL,
        finding_type TEXT,
        description TEXT,
        tax_amount REAL DEFAULT 0,
        risk_level TEXT DEFAULT 'Medium',
        recommendation TEXT,
        status TEXT DEFAULT 'Open'
      )
    ''');

    // RECEIPTS
    await db.execute('''
      CREATE TABLE IF NOT EXISTS receipts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER,
        branch_id INTEGER,
        taxpayer_id INTEGER,
        receipt_no TEXT NOT NULL,
        receipt_type TEXT,
        receipt_date TEXT,
        customer_name TEXT,
        customer_tin TEXT,
        description TEXT,
        subtotal REAL DEFAULT 0,
        vat_amount REAL DEFAULT 0,
        total_amount REAL DEFAULT 0,
        payment_method TEXT,
        qr_payload TEXT,
        status TEXT DEFAULT 'Issued',
        created_at TEXT
      )
    ''');

    // RECEIPT ITEMS
    await db.execute('''
      CREATE TABLE IF NOT EXISTS receipt_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        receipt_id INTEGER NOT NULL,
        description TEXT,
        quantity REAL DEFAULT 0,
        unit_price REAL DEFAULT 0,
        amount REAL DEFAULT 0
      )
    ''');

    // OFFLINE QR RECORDS
    await db.execute('''
      CREATE TABLE IF NOT EXISTS qr_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        receipt_id INTEGER,
        qr_reference TEXT UNIQUE,
        qr_payload TEXT NOT NULL,
        created_at TEXT,
        status TEXT DEFAULT 'Generated'
      )
    ''');

    // BACKUP HISTORY
    await db.execute('''
      CREATE TABLE IF NOT EXISTS backup_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        backup_path TEXT NOT NULL,
        backup_date TEXT,
        backup_type TEXT,
        file_size INTEGER DEFAULT 0,
        status TEXT DEFAULT 'Successful'
      )
    ''');

    // APPLICATION SETTINGS
    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_settings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        setting_key TEXT UNIQUE,
        setting_value TEXT,
        updated_at TEXT
      )
    ''');
  }

  // =====================================================
  // ACCOUNTING TASK METHODS
  // =====================================================

  Future<int> saveAccountingTask({
    int? companyId,
    int? branchId,
    required String taskTitle,
    String? description,
    String? assignedTo,
    String? startDate,
    String? dueDate,
    String priority = 'Normal',
  }) async {
    final db = await database;

    return db.insert('accounting_tasks', {
      'company_id': companyId,
      'branch_id': branchId,
      'task_title': taskTitle,
      'description': description,
      'assigned_to': assignedTo,
      'start_date': startDate,
      'due_date': dueDate,
      'priority': priority,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, dynamic>>> getAccountingTasks() async {
    final db = await database;
    return db.query(
      'accounting_tasks',
      orderBy: 'id DESC',
    );
  }

  // =====================================================
  // GENERAL LEDGER AND TRIAL BALANCE
  // =====================================================

  Future<List<Map<String, dynamic>>> getGeneralLedger({
    required String accountCode,
    required String startDate,
    required String endDate,
  }) async {
    final db = await database;

    return db.query(
      'journal_entries',
      where: 'account_code = ? AND date >= ? AND date <= ?',
      whereArgs: [accountCode, startDate, endDate],
      orderBy: 'date ASC, id ASC',
    );
  }

  Future<List<Map<String, dynamic>>> getTrialBalance({
    required String startDate,
    required String endDate,
  }) async {
    final db = await database;

    return db.rawQuery('''
      SELECT
        account_code,
        SUM(debit) AS total_debit,
        SUM(credit) AS total_credit,
        SUM(debit) - SUM(credit) AS balance
      FROM journal_entries
      WHERE date >= ? AND date <= ?
      GROUP BY account_code
      ORDER BY account_code ASC
    ''', [startDate, endDate]);
  }

  // =====================================================
  // FINANCIAL REPORTS
  // =====================================================

  Future<int> saveFinancialReport({
    int? companyId,
    int? branchId,
    required String reportType,
    required String startDate,
    required String endDate,
    required String reportData,
  }) async {
    final db = await database;

    return db.insert('financial_reports', {
      'company_id': companyId,
      'branch_id': branchId,
      'report_type': reportType,
      'start_date': startDate,
      'end_date': endDate,
      'report_data': reportData,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, dynamic>>> getFinancialReports({
    String? reportType,
  }) async {
    final db = await database;

    if (reportType == null) {
      return db.query(
        'financial_reports',
        orderBy: 'id DESC',
      );
    }

    return db.query(
      'financial_reports',
      where: 'report_type = ?',
      whereArgs: [reportType],
      orderBy: 'id DESC',
    );
  }

  // =====================================================
  // TAX AUDIT REPORTS
  // =====================================================

  Future<int> saveTaxAuditReport({
    int? companyId,
    int? branchId,
    int? taxpayerId,
    required String reportNo,
    required String auditType,
    required String startDate,
    required String endDate,
    double totalSales = 0,
    double totalPurchases = 0,
    double declaredVat = 0,
    double assessedVat = 0,
    String? findings,
    String? recommendations,
  }) async {
    final db = await database;

    return db.insert('tax_audit_reports', {
      'company_id': companyId,
      'branch_id': branchId,
      'taxpayer_id': taxpayerId,
      'report_no': reportNo,
      'audit_type': auditType,
      'start_date': startDate,
      'end_date': endDate,
      'total_sales': totalSales,
      'total_purchases': totalPurchases,
      'declared_vat': declaredVat,
      'assessed_vat': assessedVat,
      'tax_difference': assessedVat - declaredVat,
      'findings': findings,
      'recommendations': recommendations,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, dynamic>>> getTaxAuditReports() async {
    final db = await database;

    return db.query(
      'tax_audit_reports',
      orderBy: 'id DESC',
    );
  }

  // =====================================================
  // RECEIPTS AND OFFLINE QR
  // =====================================================

  Future<int> saveReceipt({
    int? companyId,
    int? branchId,
    int? taxpayerId,
    required String receiptNo,
    required String receiptType,
    required String receiptDate,
    String? customerName,
    String? customerTin,
    String? description,
    double subtotal = 0,
    double vatAmount = 0,
    double totalAmount = 0,
    String? paymentMethod,
    String? qrPayload,
  }) async {
    final db = await database;

    return db.insert('receipts', {
      'company_id': companyId,
      'branch_id': branchId,
      'taxpayer_id': taxpayerId,
      'receipt_no': receiptNo,
      'receipt_type': receiptType,
      'receipt_date': receiptDate,
      'customer_name': customerName,
      'customer_tin': customerTin,
      'description': description,
      'subtotal': subtotal,
      'vat_amount': vatAmount,
      'total_amount': totalAmount,
      'payment_method': paymentMethod,
      'qr_payload': qrPayload,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<int> saveQrRecord({
    int? receiptId,
    required String qrReference,
    required String qrPayload,
  }) async {
    final db = await database;

    return db.insert('qr_records', {
      'receipt_id': receiptId,
      'qr_reference': qrReference,
      'qr_payload': qrPayload,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, dynamic>>> getReceipts() async {
    final db = await database;

    return db.query(
      'receipts',
      orderBy: 'id DESC',
    );
  }

  // =====================================================
  // APPLICATION SETTINGS
  // =====================================================

  Future<int> saveSetting(
    String key,
    String value,
  ) async {
    final db = await database;

    return db.insert(
      'app_settings',
      {
        'setting_key': key,
        'setting_value': value,
        'updated_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<String?> getSetting(String key) async {
    final db = await database;

    final result = await db.query(
      'app_settings',
      columns: ['setting_value'],
      where: 'setting_key = ?',
      whereArgs: [key],
      limit: 1,
    );

    if (result.isEmpty) return null;

    return result.first['setting_value']?.toString();
  }
  
  // =====================================================
  // DATABASE BACKUP
  // =====================================================

  Future<String> createDatabaseBackup() async {
    final db = await database;

    // Complete pending SQLite writes before backup.
    await db.rawQuery('PRAGMA wal_checkpoint(FULL)');

    final dbPath = await getDatabasesPath();
    final source = File(join(dbPath, databaseName));

    if (!await source.exists()) {
      throw Exception('Database file not found.');
    }

    final documents = await getApplicationDocumentsDirectory();

    final backupDirectory = Directory(
      join(documents.path, 'AF_Training_Backups'),
    );

    if (!await backupDirectory.exists()) {
      await backupDirectory.create(recursive: true);
    }

    final timestamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-');

    final backupPath = join(
      backupDirectory.path,
      'af_accounting_$timestamp.db',
    );

    await source.copy(backupPath);

    final backupFile = File(backupPath);
    final size = await backupFile.length();

    await db.insert('backup_history', {
      'backup_path': backupPath,
      'backup_date': DateTime.now().toIso8601String(),
      'backup_type': 'Manual',
      'file_size': size,
      'status': 'Successful',
    });

    return backupPath;
  }

  // =====================================================
  // DATABASE RESTORE
  // =====================================================

  Future<void> restoreDatabaseBackup(
    String backupPath,
  ) async {
    final backupFile = File(backupPath);

    if (!await backupFile.exists()) {
      throw Exception('Backup file does not exist.');
    }

    final dbPath = await getDatabasesPath();
    final targetPath = join(dbPath, databaseName);

    // Close current database before replacement.
    if (_database != null) {
      await _database!.close();
      _database = null;
    }

    try {
      await backupFile.copy(targetPath);

      // Reopen restored database.
      _database = await _initDatabase();

    } catch (e) {
      _database = null;
      rethrow;
    }
  }

  // =====================================================
  // BACKUP HISTORY
  // =====================================================

  Future<List<Map<String, dynamic>>> getBackupHistory() async {
    final db = await database;

    return db.query(
      'backup_history',
      orderBy: 'id DESC',
    );
  }

  // =====================================================
  // ACTIVATION METHODS
  // =====================================================

  Future<int> saveActivation({
    required String licenseKey,
    required String deviceId,
    String? customerName,
    String? expiresAt,
  }) async {
    final db = await database;

    return db.insert(
      'activation',
      {
        'id': 1,
        'license_key': licenseKey,
        'customer_name': customerName,
        'device_id': deviceId,
        'activated_at': DateTime.now().toIso8601String(),
        'expires_at': expiresAt,
        'status': 'active',
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<String, dynamic>?> getActivation() async {
    final db = await database;

    final result = await db.query(
      'activation',
      where: 'id = ?',
      whereArgs: [1],
      limit: 1,
    );

    if (result.isEmpty) return null;

    return result.first;
  }

  Future<bool> isActivated() async {
    final activation = await getActivation();

    if (activation == null) return false;

    return validateLicense(
      licenseKey: activation['license_key'].toString(),
      deviceId: activation['device_id'].toString(),
    );
  }

  Future<bool> validateLicense({
    required String licenseKey,
    required String deviceId,
  }) async {
    final activation = await getActivation();

    if (activation == null) return false;

    if (activation['status'] != 'active') return false;

    if (activation['license_key'] != licenseKey) return false;

    if (activation['device_id'] != deviceId) return false;

    final expiresAt = activation['expires_at'];

    if (expiresAt != null && expiresAt.toString().isNotEmpty) {
      final expiryDate = DateTime.tryParse(expiresAt.toString());

      if (expiryDate == null) return false;

      if (DateTime.now().isAfter(expiryDate)) return false;
    }

    return true;
  }

  Future<int> deactivateLicense() async {
    final db = await database;

    return db.update(
      'activation',
      {'status': 'inactive'},
      where: 'id = ?',
      whereArgs: [1],
    );
  }

  Future<int> deleteActivation() async {
    final db = await database;

    return db.delete(
      'activation',
      where: 'id = ?',
      whereArgs: [1],
    );
  }

}

