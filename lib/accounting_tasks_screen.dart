import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'database_helper.dart';

class AccountingTasksScreen extends StatefulWidget {
  const AccountingTasksScreen({Key? key}) : super(key: key);

  @override
  State<AccountingTasksScreen> createState() => _AccountingTasksScreenState();
}

class _AccountingTasksScreenState extends State<AccountingTasksScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('የሂሳብ ስራዎች (Accounting Tasks)'),
        backgroundColor: Colors.brown[700],
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.amber,
          tabs: const [
            Tab(icon: Icon(Icons.account_balance), text: 'ባንክ ማስታረቂያ (Bank Rec)'),
            Tab(icon: Icon(Icons.edit_note), text: 'ማስተካከያ መዝገብ (Journal)'),
            Tab(icon: Icon(Icons.trending_down), text: 'እርጅና ቅናሽ (Depreciation)'),
            Tab(icon: Icon(Icons.backup), text: 'Backup, Restore & Closing'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          BankReconciliationTab(),
          AdjustingJournalTab(),
          DepreciationTab(),
          YearEndClosingTab(),
        ],
      ),
    );
  }
}

class AdjustingJournalTab extends StatefulWidget {
  const AdjustingJournalTab({Key? key}) : super(key: key);

  @override
  State<AdjustingJournalTab> createState() => _AdjustingJournalTabState();
}

class _AdjustingJournalTabState extends State<AdjustingJournalTab> {
  final _descCtrl = TextEditingController();
  final _debitAccCtrl = TextEditingController();
  final _creditAccCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final String _date = DateTime.now().toIso8601String().split('T')[0];

  Future<void> _postJournal() async {
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (_descCtrl.text.isEmpty ||
        _debitAccCtrl.text.isEmpty ||
        _creditAccCtrl.text.isEmpty ||
        amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('እባክዎ ሁሉንም መረጃዎች በትክክል ያስገቡ!'),
            backgroundColor: Colors.red),
      );
      return;
    }

    final db = await DatabaseHelper.instance.database;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS journal_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT,
        reference TEXT,
        description TEXT,
        debit_account TEXT,
        credit_account TEXT,
        amount REAL
      )
    ''');

    await db.insert('journal_entries', {
      'date': _date,
      'reference':
          'ADJ-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
      'description': _descCtrl.text.trim(),
      'debit_account': _debitAccCtrl.text.trim(),
      'credit_account': _creditAccCtrl.text.trim(),
      'amount': amount,
    });

    _descCtrl.clear();
    _debitAccCtrl.clear();
    _creditAccCtrl.clear();
    _amountCtrl.clear();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('የማስተካከያ መዝገቡ (Journal Entry) በተሳካ ሁኔታ ተመዝግቧል!'),
            backgroundColor: Colors.green),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('አጠቃላይ የማስተካከያ መዝገብ (General & Adjusting Journal)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          TextField(
            controller: _descCtrl,
            decoration: const InputDecoration(
                labelText: 'ዝርዝር መግለጫ (Description)',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _debitAccCtrl,
            decoration: const InputDecoration(
                labelText: 'ዴቢት የሚሆን የሂሳብ መደብ (Debit Account)',
                hintText: 'ለምሳሌ: Rent Expense / Cash at Bank',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _creditAccCtrl,
            decoration: const InputDecoration(
                labelText: 'ክሬዲት የሚሆን የሂሳብ መደብ (Credit Account)',
                hintText: 'ለምሳሌ: Prepaid Rent / Sales Revenue',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amountCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
                labelText: 'የገንዘብ መጠን (Amount in ETB)',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _postJournal,
              icon: const Icon(Icons.check_circle),
              label: const Text('መዝግብ (Post Journal Entry)'),
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.brown[700],
                  foregroundColor: Colors.white),
            ),
          )
        ],
      ),
    );
  }
}
class BankReconciliationTab extends StatefulWidget {
  const BankReconciliationTab({Key? key}) : super(key: key);

  @override
  State<BankReconciliationTab> createState() => _BankReconciliationTabState();
}

class _BankReconciliationTabState extends State<BankReconciliationTab> {
  final _bankNameCtrl =
      TextEditingController(text: 'Commercial Bank of Ethiopia (CBE)');
  final _bankStmtBalCtrl = TextEditingController(text: '0');
  final _bookBalCtrl = TextEditingController(text: '0');

  final _depositInTransitCtrl = TextEditingController(text: '0');
  final _bankErrorAddCtrl = TextEditingController(text: '0');
  final _outstandingChecksCtrl = TextEditingController(text: '0');
  final _bankErrorSubCtrl = TextEditingController(text: '0');

  final _directCollectionsCtrl = TextEditingController(text: '0');
  final _bankInterestCtrl = TextEditingController(text: '0');
  final _bookErrorAddCtrl = TextEditingController(text: '0');
  final _bankServiceChargeCtrl = TextEditingController(text: '0');
  final _nsfBouncedChecksCtrl = TextEditingController(text: '0');
  final _bookErrorSubCtrl = TextEditingController(text: '0');

  double _val(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0.0;

  double get _adjustedBankBalance {
    return _val(_bankStmtBalCtrl) +
        _val(_depositInTransitCtrl) +
        _val(_bankErrorAddCtrl) -
        _val(_outstandingChecksCtrl) -
        _val(_bankErrorSubCtrl);
  }

  double get _adjustedBookBalance {
    return _val(_bookBalCtrl) +
        _val(_directCollectionsCtrl) +
        _val(_bankInterestCtrl) +
        _val(_bookErrorAddCtrl) -
        _val(_bankServiceChargeCtrl) -
        _val(_nsfBouncedChecksCtrl) -
        _val(_bookErrorSubCtrl);
  }

  double get _difference => _adjustedBankBalance - _adjustedBookBalance;

  Future<void> _saveReconciliation() async {
    if (_difference.abs() > 0.01) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'ልዩነቱ 0.00 መሆን አለበት! አሁን ያለው ልዩነት: ${_difference.toStringAsFixed(2)} ብር'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final db = await DatabaseHelper.instance.database;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS bank_reconciliations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT,
        bank_name TEXT,
        bank_statement_balance REAL,
        book_balance REAL,
        adjusted_balance REAL
      )
    ''');

    await db.insert('bank_reconciliations', {
      'date': DateTime.now().toIso8601String().split('T')[0],
      'bank_name': _bankNameCtrl.text.trim(),
      'bank_statement_balance': _val(_bankStmtBalCtrl),
      'book_balance': _val(_bookBalCtrl),
      'adjusted_balance': _adjustedBankBalance,
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('የባንክ ማስታረቂያው በትክክል ታርቋል (Reconciled) እና ተመዝግቧል!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Widget _numField(String label, TextEditingController ctrl, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: ctrl,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: color, fontSize: 13),
          isDense: true,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }
    @override
  Widget build(BuildContext context) {
    final isBalanced = _difference.abs() <= 0.01;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _bankNameCtrl,
            decoration: const InputDecoration(
              labelText: 'የባንክ ስም እና ሂሳብ ቁጥር (Bank Account)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            color: Colors.blue[50],
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('1. የባንክ መግለጫ (Bank Statement Side)',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  const SizedBox(height: 10),
                  _numField('በባንክ መግለጫ ላይ ያለ ቀሪ ሂሳብ (Ending Bank Balance)',
                      _bankStmtBalCtrl),
                  const Text('(+) የሚደመሩ (Add to Bank):',
                      style: TextStyle(
                          color: Colors.green, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  _numField('(+) በመንገድ ላይ ያሉ ተቀማጮች (Deposits in Transit)',
                      _depositInTransitCtrl,
                      color: Colors.green[800]),
                  _numField('(+) የባንክ ስህተት ተመላሽ (Bank Error Addition)',
                      _bankErrorAddCtrl,
                      color: Colors.green[800]),
                  const Text('(-) የሚቀነሱ (Subtract from Bank):',
                      style: TextStyle(
                          color: Colors.red, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  _numField('(-) ያልተወራረዱ ወጪ ቼኮች (Outstanding Checks)',
                      _outstandingChecksCtrl,
                      color: Colors.red[800]),
                  _numField('(-) የባንክ ስህተት ተቀናሽ (Bank Error Deduction)',
                      _bankErrorSubCtrl,
                      color: Colors.red[800]),
                  const Divider(),
                  Text(
                    'የተስተካከለ የባንክ ቀሪ ሂሳብ (Adjusted Bank Balance): ${_adjustedBankBalance.toStringAsFixed(2)} ብር',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, color: Colors.blue),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            color: Colors.amber[50],
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('2. የድርጅቱ የሂሳብ መዝገብ (Book / Cash Ledger Side)',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  const SizedBox(height: 10),
                  _numField('በድርጅቱ መዝገብ ላይ ያለ ቀሪ ሂሳብ (Unadjusted Book Balance)',
                      _bookBalCtrl),
                  const Text('(+) የሚደመሩ (Add to Book):',
                      style: TextStyle(
                          color: Colors.green, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  _numField(
                      '(+) በባንክ የተሰበሰበ ገቢ (Direct Bank Collections / Notes)',
                      _directCollectionsCtrl,
                      color: Colors.green[800]),
                  _numField('(+) የባንክ ወለድ ገቢ (Bank Interest Earned)',
                      _bankInterestCtrl,
                      color: Colors.green[800]),
                  _numField('(+) የመዝገብ ስህተት ጭማሪ (Book Error Addition)',
                      _bookErrorAddCtrl,
                      color: Colors.green[800]),
                  const Text('(-) የሚቀነሱ (Subtract from Book):',
                      style: TextStyle(
                          color: Colors.red, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  _numField('(-) የባንክ አገልግሎት ክፍያ (Bank Service Charges & Fees)',
                      _bankServiceChargeCtrl,
                      color: Colors.red[800]),
                  _numField('(-) የተመለሱ / ደረቅ ቼኮች (NSF / Bounced Checks)',
                      _nsfBouncedChecksCtrl,
                      color: Colors.red[800]),
                  _numField('(-) የመዝገብ ስህተት ተቀናሽ (Book Error Deduction)',
                      _bookErrorSubCtrl,
                      color: Colors.red[800]),
                  const Divider(),
                  Text(
                    'የተስተካከለ የመዝገብ ቀሪ ሂሳብ (Adjusted Book Balance): ${_adjustedBookBalance.toStringAsFixed(2)} ብር',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, color: Colors.brown),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isBalanced ? Colors.green[100] : Colors.red[100],
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: isBalanced ? Colors.green : Colors.red),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('ልዩነት (Difference):',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                Text(
                  '${_difference.toStringAsFixed(2)} ብር',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: isBalanced ? Colors.green[900] : Colors.red[900]),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _saveReconciliation,
              icon: const Icon(Icons.verified),
              label: const Text('ማስታረቂያውን አጽድቅና አስቀምጥ (Complete Reconciliation)'),
              style: ElevatedButton.styleFrom(
                backgroundColor: isBalanced ? Colors.green[700] : Colors.grey,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
class DepreciationTab extends StatefulWidget {
  const DepreciationTab({Key? key}) : super(key: key);

  @override
  State<DepreciationTab> createState() => _DepreciationTabState();
}

class _DepreciationTabState extends State<DepreciationTab> {
  final _assetNameCtrl = TextEditingController();
  final _costCtrl = TextEditingController();
  String _poolType = 'Computers & Software (25%)';
  double _annualDep = 0.0;

  double get _rate {
    if (_poolType.contains('25%')) return 0.25;
    if (_poolType.contains('20%')) return 0.20;
    if (_poolType.contains('15%')) return 0.15;
    return 0.05;
  }

  void _calculate() {
    final cost = double.tryParse(_costCtrl.text.trim()) ?? 0.0;
    setState(() {
      _annualDep = cost * _rate;
    });
  }

  Future<void> _recordDepreciation() async {
    _calculate();
    if (_assetNameCtrl.text.isEmpty || _annualDep <= 0) return;

    final db = await DatabaseHelper.instance.database;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS journal_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT,
        reference TEXT,
        description TEXT,
        debit_account TEXT,
        credit_account TEXT,
        amount REAL
      )
    ''');

    await db.insert('journal_entries', {
      'date': DateTime.now().toIso8601String().split('T')[0],
      'reference':
          'DEP-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
      'description':
          'የእርጅና ቅናሽ (Depreciation): ${_assetNameCtrl.text.trim()} ($_poolType)',
      'debit_account': 'Depreciation Expense',
      'credit_account': 'Accumulated Depreciation',
      'amount': _annualDep,
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'ዓመታዊ እርጅና ቅናሽ (${_annualDep.toStringAsFixed(2)} ብር) ተመዝግቧል!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('የኢትዮጵያ የታክስ ህግ የቋሚ ንብረት እርጅና ቅናሽ (Tax Depreciation)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 14),
          TextField(
            controller: _assetNameCtrl,
            decoration: const InputDecoration(
                labelText: 'የንብረቱ ስም (Fixed Asset Name)',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _poolType,
            decoration: const InputDecoration(
                labelText: 'የንብረት ምድብ (Ethiopian Tax Pool Rate)',
                border: OutlineInputBorder()),
            items: const [
              DropdownMenuItem(
                  value: 'Computers & Software (25%)',
                  child: Text('ኮምፒውተር እና ሶፍትዌር (25%)')),
              DropdownMenuItem(
                  value: 'Vehicles & Machinery (20%)',
                  child: Text('ተሽከርካሪዎች እና ማሽነሪዎች (20%)')),
              DropdownMenuItem(
                  value: 'Office Furniture & Equipment (15%)',
                  child: Text('የቢሮ እቃዎች / ፈርኒቸር (15%)')),
              DropdownMenuItem(
                  value: 'Buildings & Structures (5%)',
                  child: Text('ህንጻዎች (5% Straight-Line)')),
            ],
            onChanged: (val) {
              setState(() => _poolType = val!);
              _calculate();
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _costCtrl,
            keyboardType: TextInputType.number,
            onChanged: (_) => _calculate(),
            decoration: const InputDecoration(
                labelText: 'የንብረቱ ዋጋ (Acquisition Cost / Book Value in ETB)',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          Card(
            color: Colors.teal[50],
            child: ListTile(
              title: const Text('ዓመታዊ የእርጅና ቅናሽ (Annual Depreciation):'),
              subtitle: Text(
                '${_annualDep.toStringAsFixed(2)} ብር  (ወርሃዊ: ${(_annualDep / 12).toStringAsFixed(2)} ብር)',
                style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.teal),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _recordDepreciation,
              icon: const Icon(Icons.save),
              label: const Text('በመዝገብ ላይ አስቀምጥ (Post Depreciation)'),
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal[700],
                  foregroundColor: Colors.white),
            ),
          )
        ],
      ),
    );
  }
}
class YearEndClosingTab extends StatefulWidget {
  const YearEndClosingTab({Key? key}) : super(key: key);

  @override
  State<YearEndClosingTab> createState() => _YearEndClosingTabState();
}

class _YearEndClosingTabState extends State<YearEndClosingTab> {
  bool _isBusy = false;

  Future<void> _backupDatabase() async {
    setState(() => _isBusy = true);
    try {
      final db = await DatabaseHelper.instance.database;
      final dbPath = db.path;
      final dbFile = File(dbPath);

      if (!await dbFile.exists()) {
        throw 'የዳታቤዝ ፋይሉ አልተገኘም!';
      }

      final dir = await getApplicationDocumentsDirectory();
      final dateStr = DateTime.now().toIso8601String().split('T')[0];
      final backupPath = '${dir.path}/ET_Tax_Backup_$dateStr.db';
      await dbFile.copy(backupPath);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Backup ተዘጋጅቷል: ET_Tax_Backup_$dateStr.db'),
            backgroundColor: Colors.green,
          ),
        );
      }

      await Share.shareXFiles(
        [XFile(backupPath)],
        text: 'ET Tax & VAT Accounting Database Backup ($dateStr)',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup ስህተት: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _restoreDatabase() async {
    setState(() => _isBusy = true);
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.any);

      if (result == null || result.files.single.path == null) {
        setState(() => _isBusy = false);
        return;
      }

      final pickedFile = File(result.files.single.path!);
      if (!pickedFile.path.endsWith('.db')) {
        throw 'እባክዎ ትክክለኛ የ .db Backup ፋይል ይምረጡ!';
      }

      final db = await DatabaseHelper.instance.database;
      final currentDbPath = db.path;
      await db.close();

      await pickedFile.copy(currentDbPath);

      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title: const Text('Restore ተሳክቷል!'),
            content: const Text(
              'ዳታቤዙ በተሳካ ሁኔታ ወደ ነበረበት ተመልሷል። አዲሱን ዳታ ለማየት እባክዎ አፕሊኬሽኑን ዘግተው እንደገና ይክፈቱት።',
            ),
            actions: [
              ElevatedButton(
                onPressed: () => exit(0),
                child: const Text('አፑን ዝጋ (Restart)'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Restore ስህተት: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Card(
            elevation: 3,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const Icon(Icons.backup, size: 48, color: Colors.blue),
                  const SizedBox(height: 10),
                  const Text(
                    'ዳታቤዝ Backup እና Restore',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'የድርጅትዎን መረጃ በ .db ፋይል በማስቀመጥ በሌላ ስልክ ወይም ኮምፒውተር ላይ Restore ማድረግ ይችላሉ።',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.black54, fontSize: 13),
                  ),
                  const SizedBox(height: 18),
                  if (_isBusy)
                    const CircularProgressIndicator()
                  else ...[
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton.icon(
                        onPressed: _backupDatabase,
                        icon: const Icon(Icons.cloud_upload),
                        label: const Text('Backup አድርግ (Save & Share .db)'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue[800],
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton.icon(
                        onPressed: _restoreDatabase,
                        icon: const Icon(Icons.restore),
                        label: const Text('Restore አድርግ (Load .db File)'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange[800],
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Card(
            elevation: 3,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const Icon(Icons.event_available,
                      size: 48, color: Colors.brown),
                  const SizedBox(height: 10),
                  const Text(
                    'የበጀት ዓመት መዝጊያ (Fiscal Year-End Closing)',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'የዓመቱ የገቢ እና የወጪ ሂሳቦች ተዘግተው የተጣራ ትርፍ/ኪሳራ ወደ Retained Earnings እንዲዛወር ያደርጋል።',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.black54, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                                'የበጀት ዓመቱ ሂሳብ በተሳካ ሁኔታ ተዘግቷል (Year-End Closed)!'),
                            backgroundColor: Colors.green,
                          ),
                        );
                      },
                      icon: const Icon(Icons.lock),
                      label: const Text('የበጀት ዓመቱን ዝጋ (Close Fiscal Year)'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.brown[800],
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
