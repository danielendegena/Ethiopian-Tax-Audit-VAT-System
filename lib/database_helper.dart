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
      version: 3,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 3) {
      await _createDB(db, newVersion);
    }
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
        account_type TEXT NOT NULL,
        balance REAL DEFAULT 0.0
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
        has_valid_license INTEGER DEFAULT 1,
        balance REAL DEFAULT 0.0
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
        journal_summary TEXT,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS fixed_assets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        asset_code TEXT UNIQUE NOT NULL,
        name TEXT NOT NULL,
        pool_category TEXT NOT NULL,
        depreciation_rate REAL NOT NULL,
        purchase_date TEXT NOT NULL,
        cost REAL NOT NULL,
        accumulated_depreciation REAL DEFAULT 0.0,
        book_value REAL NOT NULL,
        asset_account_id TEXT DEFAULT '1500',
        accum_depr_account_id TEXT DEFAULT '1590',
        depr_expense_account_id TEXT DEFAULT '6200'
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
        allowance REAL DEFAULT 0.0,
        transport_allowance REAL DEFAULT 0.0,
        other_allowance REAL DEFAULT 0.0,
        other_allowance_taxable INTEGER DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS payroll_runs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        pay_period TEXT NOT NULL,
        pay_date TEXT NOT NULL,
        emp_id TEXT,
        full_name TEXT NOT NULL,
        tin TEXT,
        basic_salary REAL DEFAULT 0.0,
        overtime_pay REAL DEFAULT 0.0,
        allowance REAL DEFAULT 0.0,
        transport_allowance REAL DEFAULT 0.0,
        other_allowance REAL DEFAULT 0.0,
        taxable_allowance REAL DEFAULT 0.0,
        non_taxable_allowance REAL DEFAULT 0.0,
        gross_pay REAL DEFAULT 0.0,
        taxable_gross_pay REAL DEFAULT 0.0,
        income_tax REAL DEFAULT 0.0,
        employee_pension REAL DEFAULT 0.0,
        employer_pension REAL DEFAULT 0.0,
        other_deductions REAL DEFAULT 0.0,
        net_pay REAL DEFAULT 0.0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS bank_reconciliations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        recon_date TEXT NOT NULL,
        bank_account_id TEXT DEFAULT '1020',
        statement_balance REAL DEFAULT 0.0,
        book_balance REAL DEFAULT 0.0,
        deposits_in_transit REAL DEFAULT 0.0,
        outstanding_checks REAL DEFAULT 0.0,
        bank_service_charge REAL DEFAULT 0.0,
        interest_earned REAL DEFAULT 0.0,
        adjusted_balance REAL DEFAULT 0.0,
        status TEXT DEFAULT 'Reconciled'
      )
    ''');

    await _seedInitialData(db);
  }
    Future<void> _seedInitialData(Database db) async {
    await db.insert('app_settings', {'key': 'is_activated', 'value': '1'},
        conflictAlgorithm: ConflictAlgorithm.ignore);
    await db.insert('app_settings', {'key': 'app_password', 'value': ''},
        conflictAlgorithm: ConflictAlgorithm.ignore);

    final defaultAccounts = [
      {'account_id': '1010', 'account_name': 'Cash on Hand', 'account_type': 'Current Asset'},
      {'account_id': '1020', 'account_name': 'Cash at Bank (CBE / Private)', 'account_type': 'Current Asset'},
      {'account_id': '1100', 'account_name': 'Accounts Receivable', 'account_type': 'Current Asset'},
      {'account_id': '1200', 'account_name': 'VAT Receivable (Input VAT 15%)', 'account_type': 'Current Asset'},
      {'account_id': '1210', 'account_name': 'Withholding Tax Receivable (3%)', 'account_type': 'Current Asset'},
      {'account_id': '1300', 'account_name': 'Merchandise Inventory', 'account_type': 'Current Asset'},
      {'account_id': '1400', 'account_name': 'Prepaid Expenses', 'account_type': 'Current Asset'},
      {'account_id': '1500', 'account_name': 'Property, Plant & Equipment', 'account_type': 'Non-Current Asset'},
      {'account_id': '1590', 'account_name': 'Accumulated Depreciation', 'account_type': 'Non-Current Asset'},
      {'account_id': '2010', 'account_name': 'Accounts Payable', 'account_type': 'Current Liability'},
      {'account_id': '2100', 'account_name': 'VAT Payable (Output VAT 15%)', 'account_type': 'Current Liability'},
      {'account_id': '2110', 'account_name': 'Withholding Tax Payable (3% / 30%)', 'account_type': 'Current Liability'},
      {'account_id': '2200', 'account_name': 'Employment Income Tax Payable', 'account_type': 'Current Liability'},
      {'account_id': '2210', 'account_name': 'Pension Contribution Payable (7%+11%)', 'account_type': 'Current Liability'},
      {'account_id': '2220', 'account_name': 'Salaries & Wages Payable', 'account_type': 'Current Liability'},
      {'account_id': '2500', 'account_name': 'Long-Term Loan Payable', 'account_type': 'Non-Current Liability'},
      {'account_id': '3010', 'account_name': 'Owner / Paid-in Capital', 'account_type': 'Equity'},
      {'account_id': '3100', 'account_name': 'Retained Earnings', 'account_type': 'Equity'},
      {'account_id': '3900', 'account_name': 'Income Summary', 'account_type': 'Equity'},
      {'account_id': '4000', 'account_name': 'Sales Revenue', 'account_type': 'Revenue'},
      {'account_id': '4010', 'account_name': 'Service Income', 'account_type': 'Revenue'},
      {'account_id': '4100', 'account_name': 'Sales Returns & Allowances', 'account_type': 'Revenue'},
      {'account_id': '4200', 'account_name': 'Other / Interest Income', 'account_type': 'Revenue'},
      {'account_id': '5000', 'account_name': 'Cost of Goods Sold (COGS)', 'account_type': 'COGS'},
      {'account_id': '5100', 'account_name': 'Purchase Returns & Allowances', 'account_type': 'COGS'},
      {'account_id': '6010', 'account_name': 'Salaries, Overtime & Allowances Expense', 'account_type': 'Expense'},
      {'account_id': '6020', 'account_name': 'Employer Pension Expense (11%)', 'account_type': 'Expense'},
      {'account_id': '6100', 'account_name': 'Rent & Utilities Expense', 'account_type': 'Expense'},
      {'account_id': '6200', 'account_name': 'Depreciation Expense', 'account_type': 'Expense'},
      {'account_id': '6300', 'account_name': 'Bank Charges & Interest Expense', 'account_type': 'Expense'},
      {'account_id': '6400', 'account_name': 'General & Admin Expense', 'account_type': 'Expense'},
    ];

    for (var acc in defaultAccounts) {
      await db.insert('chart_of_accounts', acc,
          conflictAlgorithm: ConflictAlgorithm.ignore);
    }

    final existingParties = await db.query('parties', limit: 1);
    if (existingParties.isEmpty) {
      await db.insert('parties', {
        'party_type': 'Customer',
        'name': 'Walk-in / General Customer',
        'tin': '0000000000',
        'address': 'Addis Ababa',
        'phone': '',
        'email': '',
        'credit_limit': 100000.0,
        'has_valid_license': 1,
        'balance': 0.0,
      });

      await db.insert('parties', {
        'party_type': 'Vendor',
        'name': 'General Local Supplier',
        'tin': '0000000000',
        'address': 'Addis Ababa',
        'phone': '',
        'email': '',
        'credit_limit': 100000.0,
        'has_valid_license': 1,
        'balance': 0.0,
      });
    }

    final existingInv = await db.query('inventory', limit: 1);
    if (existingInv.isEmpty) {
      await db.insert('inventory', {
        'item_code': 'ITEM-001',
        'description': 'Standard Merchandise Item',
        'category': 'General',
        'account_id': '4000',
        'unit_price': 150.0,
        'cost_price': 100.0,
        'quantity': 100.0,
      });
    }
  }
   Future<void> postJournalVoucher({
    required String date,
    required String referenceNo,
    String fsNo = '',
    required String sourceType,
    required String description,
    required List<Map<String, dynamic>> lines,
    String? docTypeForArchive,
    String? partyName,
    String? partyTin,
    int hasVat = 0,
    double baseAmount = 0.0,
    double vatAmount = 0.0,
    double whtAmount = 0.0,
    double netAmount = 0.0,
    double paidAmount = 0.0,
    double balanceDue = 0.0,
    String paymentMethod = 'Cash',
  }) async {
    final db = await database;
    final buffer = StringBuffer();

    await db.transaction((txn) async {
      for (var line in lines) {
        final accId = line['account_id'] as String;
        final accName = line['account_name'] as String;
        final debit = (line['debit'] ?? 0.0).toDouble();
        final credit = (line['credit'] ?? 0.0).toDouble();

        if (debit == 0 && credit == 0) continue;

        await txn.insert('journal_entries', {
          'date': date,
          'reference_no': referenceNo,
          'fs_no': fsNo,
          'account_id': accId,
          'account_name': accName,
          'description': description,
          'debit': debit,
          'credit': credit,
          'source_type': sourceType,
        });

        final accRows = await txn.query(
          'chart_of_accounts',
          where: 'account_id = ?',
          whereArgs: [accId],
          limit: 1,
        );
        if (accRows.isNotEmpty) {
          final acc = accRows.first;
          final type = (acc['account_type'] ?? '').toString();
          final currentBal = ((acc['balance'] ?? 0.0) as num).toDouble();
          final isDebitNormal = type.contains('Asset') ||
              type == 'COGS' ||
              type == 'Expense';
          final newBal = isDebitNormal
              ? currentBal + debit - credit
              : currentBal + credit - debit;

          await txn.update(
            'chart_of_accounts',
            {'balance': newBal},
            where: 'account_id = ?',
            whereArgs: [accId],
          );
        }

        if (debit > 0) {
          buffer.writeln('Dr. $accId - $accName : ${debit.toStringAsFixed(2)}');
        } else {
          buffer.writeln('    Cr. $accId - $accName : ${credit.toStringAsFixed(2)}');
        }
      }

      if (docTypeForArchive != null) {
        await txn.insert('source_documents', {
          'doc_date': date,
          'doc_type': docTypeForArchive,
          'fs_no': fsNo.isEmpty ? referenceNo : fsNo,
          'reference_no': referenceNo,
          'party_name': partyName ?? '',
          'party_tin': partyTin ?? '',
          'description': description,
          'has_vat': hasVat,
          'base_amount': baseAmount,
          'vat_amount': vatAmount,
          'wht_amount': whtAmount,
          'net_amount': netAmount,
          'paid_amount': paidAmount,
          'balance_due': balanceDue,
          'payment_method': paymentMethod,
          'journal_summary': buffer.toString().trim(),
          'created_at': DateTime.now().toIso8601String(),
        });
      }
    });
  }

  Future<void> settleTransactionBalance({
    required int transactionId,
    required double paymentAmount,
    required String paymentDate,
    required String voucherNo,
    required String cashOrBankAccountId,
  }) async {
    final db = await database;
    final txRows = await db.query(
      'transactions',
      where: 'id = ?',
      whereArgs: [transactionId],
      limit: 1,
    );
    if (txRows.isEmpty) return;

    final tx = txRows.first;
    final isSale = tx['trans_type'] == 'Sale';
    final oldPaid = ((tx['paid_amount'] ?? 0.0) as num).toDouble();
    final oldDue = ((tx['balance_due'] ?? 0.0) as num).toDouble();
    final newPaid = oldPaid + paymentAmount;
    final newDue = (oldDue - paymentAmount).clamp(0.0, double.infinity);

    await db.update(
      'transactions',
      {
        'paid_amount': newPaid,
        'balance_due': newDue,
      },
      where: 'id = ?',
      whereArgs: [transactionId],
    );

    if (tx['party_id'] != null) {
      await db.rawUpdate(
        'UPDATE parties SET balance = balance - ? WHERE id = ?',
        [paymentAmount, tx['party_id']],
      );
    }

    final cashAccName = cashOrBankAccountId == '1020'
        ? 'Cash at Bank (CBE / Private)'
        : 'Cash on Hand';

    if (isSale) {
      await postJournalVoucher(
        date: paymentDate,
        referenceNo: voucherNo,
        fsNo: tx['fs_no']?.toString() ?? voucherNo,
        sourceType: 'Receipt',
        description: 'Customer Receipt from ${tx['party_name']} (Ref: ${tx['fs_no']})',
        docTypeForArchive: 'Cash Receipt',
        partyName: tx['party_name']?.toString(),
        partyTin: tx['party_tin']?.toString(),
        netAmount: paymentAmount,
        paidAmount: paymentAmount,
        balanceDue: newDue,
        paymentMethod: cashOrBankAccountId == '1020' ? 'Bank' : 'Cash',
        lines: [
          {'account_id': cashOrBankAccountId, 'account_name': cashAccName, 'debit': paymentAmount, 'credit': 0.0},
          {'account_id': '1100', 'account_name': 'Accounts Receivable', 'debit': 0.0, 'credit': paymentAmount},
        ],
      );
    } else {
      await postJournalVoucher(
        date: paymentDate,
        referenceNo: voucherNo,
        fsNo: tx['fs_no']?.toString() ?? voucherNo,
        sourceType: 'Payment',
        description: 'Vendor Payment to ${tx['party_name']} (Ref: ${tx['fs_no']})',
        docTypeForArchive: 'Payment Voucher',
        partyName: tx['party_name']?.toString(),
        partyTin: tx['party_tin']?.toString(),
        netAmount: paymentAmount,
        paidAmount: paymentAmount,
        balanceDue: newDue,
        paymentMethod: cashOrBankAccountId == '1020' ? 'Bank' : 'Cash',
        lines: [
          {'account_id': '2010', 'account_name': 'Accounts Payable', 'debit': paymentAmount, 'credit': 0.0},
          {'account_id': cashOrBankAccountId, 'account_name': cashAccName, 'debit': 0.0, 'credit': paymentAmount},
        ],
      );
    }
  }
}

  
  
    
    
