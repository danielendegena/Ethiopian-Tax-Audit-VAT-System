
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  DatabaseHelper._privateConstructor();

  static final DatabaseHelper instance =
      DatabaseHelper._privateConstructor();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'af_accounting.db');

    return openDatabase(
      path,
      version: 2,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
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

  Future<void> closeDatabase() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }
}
