import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _database;
  // አሁን የተመረጠውን ድርጅት ID የሚይዝ
  static int currentCompanyId = 1;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String dbPath = await getDatabasesPath();
    String path = join(dbPath, 'ethio_tax_ifrs_multi_v1.db');

    // 1. ዋናው ዳታቤዝ በቫይረስ ቢጠፋ ወይም ቢበላሽ ከBackup መመለስ
    await _restoreFromBackupIfCorrupted(path);

    final db = await openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
      onConfigure: (db) async {
        // ዳታቤዙ በድንገት እንዳይበላሽ WAL Mode ማብራት
        await db.rawQuery('PRAGMA journal_mode = WAL;');
      },
    );

    // 2. አፑ ሲከፈት የዕለቱን Auto-Backup መውሰድ
    await createAutoBackup(path);

    return db;
  }

  // በየቀኑ ራስ-ሰር Backup የሚወስድ ተግባር
  static Future<String> createAutoBackup(String sourceDbPath) async {
    try {
      final File sourceFile = File(sourceDbPath);
      if (!await sourceFile.exists()) return '';

      final Directory docDir = await getApplicationDocumentsDirectory();
      final Directory backupDir = Directory(join(docDir.path, 'EthioTax_Backups'));
      if (!await backupDir.exists()) {
        await backupDir.create(recursive: true);
      }

      String today = DateTime.now().toIso8601String().split('T').first;
      String backupPath = join(backupDir.path, 'backup_$today.db');

      await sourceFile.copy(backupPath);

      // ከ 7 ቀን በላይ የቆዩ አሮጌ Backup ፋይሎችን ማጽዳት
      final List<FileSystemEntity> files = backupDir.listSync()
        ..sort((a, b) => b.path.compareTo(a.path));
      if (files.length > 7) {
        for (int i = 7; i < files.length; i++) {
          await files[i].delete();
        }
      }

      return backupPath;
    } catch (e) {
      return '';
    }
  }

  // ዋናው ዳታቤዝ ከተበላሸ ከBackup የሚመልስ ተግባር
  static Future<void> _restoreFromBackupIfCorrupted(String targetDbPath) async {
    try {
      final File targetFile = File(targetDbPath);
      bool needsRestore = !await targetFile.exists() || (await targetFile.length()) == 0;

      if (needsRestore) {
        final Directory docDir = await getApplicationDocumentsDirectory();
        final Directory backupDir = Directory(join(docDir.path, 'EthioTax_Backups'));
        if (await backupDir.exists()) {
          final List<FileSystemEntity> backups = backupDir
              .listSync()
              .where((f) => f.path.endsWith('.db'))
              .toList()
            ..sort((a, b) => b.path.compareTo(a.path));

          if (backups.isNotEmpty) {
            await File(backups.first.path).copy(targetDbPath);
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _onCreate(Database db, int version) async {
    // 1. Device Activation & Annual License Gate
    await db.execute('''
      CREATE TABLE app_activation (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        request_code INTEGER,
        is_activated INTEGER DEFAULT 0,
        activated_date TEXT
      )
    ''');

    // 2. Multi-Company Master Table (ከ1 በላይ ድርጅቶች)
    await db.execute('''
      CREATE TABLE company (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT,
        tin_no TEXT,
        vat_reg_no TEXT,
        category TEXT DEFAULT 'Category A',
        business_entity TEXT DEFAULT 'PLC',
        business_type TEXT DEFAULT 'Merchandise',
        address TEXT,
        phone_no TEXT,
        email TEXT,
        capital REAL DEFAULT 0.0,
        long_term_loan REAL DEFAULT 0.0
      )
    ''');
        // 3. Chart of Accounts (16 Standard Types - ባዶ ሆኖ ይጀምራል፤ አካውንታንቱ በራሱ ያስገባል)
    await db.execute('''
      CREATE TABLE chart_of_accounts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER NOT NULL DEFAULT 1,
        account_id TEXT NOT NULL,
        account_name TEXT NOT NULL,
        account_type TEXT NOT NULL,
        liquidity_rank INTEGER DEFAULT 10,
        beginning_balance REAL DEFAULT 0.0
      )
    ''');

    // 4. Customers Master Table (Multi-Company)
    await db.execute('''
      CREATE TABLE customers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER NOT NULL DEFAULT 1,
        customer_id TEXT,
        name TEXT NOT NULL,
        tin_no TEXT,
        vat_reg_no TEXT,
        address TEXT,
        phone_no TEXT,
        email TEXT,
        beginning_balance REAL DEFAULT 0.0
      )
    ''');
        // 5. Vendors Master Table (Multi-Company)
    await db.execute('''
      CREATE TABLE vendors (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER NOT NULL DEFAULT 1,
        vendor_id TEXT,
        name TEXT NOT NULL,
        tin_no TEXT,
        vat_reg_no TEXT,
        address TEXT,
        phone_no TEXT,
        email TEXT,
        beginning_balance REAL DEFAULT 0.0
      )
    ''');

    // 6. Inventory Items Table (Multi-Company)
    await db.execute('''
      CREATE TABLE inventory (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER NOT NULL DEFAULT 1,
        item_id TEXT,
        description TEXT NOT NULL,
        unit TEXT,
        unit_cost REAL DEFAULT 0.0,
        sales_price REAL DEFAULT 0.0,
        qty_on_hand REAL DEFAULT 0.0,
        vat_status TEXT DEFAULT '15% Taxable'
      )
    ''');
        // 7. Fixed & Intangible Assets Table (Ethiopian Tax Pools - Multi-Company)
    await db.execute('''
      CREATE TABLE fixed_assets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER NOT NULL DEFAULT 1,
        asset_id TEXT,
        asset_name TEXT NOT NULL,
        pool_category TEXT,
        depreciation_rate REAL DEFAULT 0.20,
        acquisition_date TEXT,
        cost REAL DEFAULT 0.0,
        accumulated_dep REAL DEFAULT 0.0
      )
    ''');

    // 8. Employees Master Table (ከሁሉም Taxable & Non-Taxable Allowances ጋር)
    await db.execute('''
      CREATE TABLE employees (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER NOT NULL DEFAULT 1,
        emp_id TEXT,
        full_name TEXT NOT NULL,
        tin_no TEXT,
        position TEXT,
        basic_salary REAL DEFAULT 0.0,
        transport_taxable REAL DEFAULT 0.0,
        transport_nontaxable REAL DEFAULT 0.0,
        housing_taxable REAL DEFAULT 0.0,
        housing_nontaxable REAL DEFAULT 0.0,
        position_taxable REAL DEFAULT 0.0,
        position_nontaxable REAL DEFAULT 0.0,
        hardship_taxable REAL DEFAULT 0.0,
        hardship_nontaxable REAL DEFAULT 0.0,
        overtime_taxable REAL DEFAULT 0.0,
        other_taxable REAL DEFAULT 0.0,
        other_nontaxable REAL DEFAULT 0.0
      )
    ''');
        // 9. Sales / Invoicing Table (Multi-Company)
    await db.execute('''
      CREATE TABLE sales (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER NOT NULL DEFAULT 1,
        date TEXT,
        invoice_no TEXT,
        mrc_code TEXT,
        customer_name TEXT,
        customer_tin TEXT,
        item_description TEXT,
        account_id TEXT,
        vat_type TEXT DEFAULT '15% Taxable',
        amount REAL DEFAULT 0.0,
        vat_amount REAL DEFAULT 0.0,
        wht_amount REAL DEFAULT 0.0,
        total_amount REAL DEFAULT 0.0,
        payment_status TEXT DEFAULT 'Cash',
        notes TEXT
      )
    ''');

    // 10. Purchases / Vendor Bills Table (Multi-Company)
    await db.execute('''
      CREATE TABLE purchases (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER NOT NULL DEFAULT 1,
        date TEXT,
        receipt_no TEXT,
        mrc_code TEXT,
        vendor_name TEXT,
        vendor_tin TEXT,
        item_description TEXT,
        account_id TEXT,
        vat_type TEXT DEFAULT '15% Taxable',
        wht_type TEXT DEFAULT 'None',
        amount REAL DEFAULT 0.0,
        vat_amount REAL DEFAULT 0.0,
        wht_amount REAL DEFAULT 0.0,
        total_amount REAL DEFAULT 0.0,
        payment_status TEXT DEFAULT 'Cash',
        notes TEXT
      )
    ''');
        // 11. Payroll Registration Sheet Table (Multi-Company)
    await db.execute('''
      CREATE TABLE payroll (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER NOT NULL DEFAULT 1,
        date TEXT,
        emp_id TEXT,
        employee_name TEXT,
        basic_salary REAL DEFAULT 0.0,
        taxable_allowance REAL DEFAULT 0.0,
        nontaxable_allowance REAL DEFAULT 0.0,
        gross_salary REAL DEFAULT 0.0,
        income_tax REAL DEFAULT 0.0,
        employee_pension REAL DEFAULT 0.0,
        employer_pension REAL DEFAULT 0.0,
        net_pay REAL DEFAULT 0.0
      )
    ''');

    // 12. General Journal Entries Table (Double-Entry Dr/Cr - Multi-Company)
    await db.execute('''
      CREATE TABLE journal_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER NOT NULL DEFAULT 1,
        date TEXT,
        reference_no TEXT,
        source_document TEXT,
        description TEXT,
        account_id TEXT,
        account_name TEXT,
        debit REAL DEFAULT 0.0,
        credit REAL DEFAULT 0.0
      )
    ''');
        // 13. General Transactions & 10+ Years Source Documents Vault (Multi-Company)
    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER NOT NULL DEFAULT 1,
        date TEXT,
        fiscal_year TEXT,
        type TEXT,
        account_id TEXT,
        account_name TEXT,
        party_name TEXT,
        party_tin TEXT,
        receipt_no TEXT,
        mrc_code TEXT,
        description TEXT,
        amount REAL DEFAULT 0.0,
        vat_amount REAL DEFAULT 0.0,
        wht_amount REAL DEFAULT 0.0,
        image_path TEXT
      )
    ''');
  }
}

