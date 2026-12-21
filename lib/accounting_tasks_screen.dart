import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'database_helper.dart';
import 'sales_screen.dart';
import 'purchases_screen.dart';
import 'payroll_screen.dart';

class AccountingTasksScreen extends StatefulWidget {
  const AccountingTasksScreen({super.key});

  @override
  State<AccountingTasksScreen> createState() => _AccountingTasksScreenState();
}

class _AccountingTasksScreenState extends State<AccountingTasksScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  final _assetNameCtrl = TextEditingController();
  final _assetCostCtrl = TextEditingController();
  String _assetPool = 'Computers & Software (25%)';
  double _assetRate = 25.0;
  List<Map<String, dynamic>> _assetsList = [];

  final _refCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  String _debitAcc = '5300';
  String _creditAcc = '1590';
  List<Map<String, dynamic>> _accounts = [];

  final _stmtBalCtrl = TextEditingController();
  final _depTransitCtrl = TextEditingController(text: '0');
  final _outCheckCtrl = TextEditingController(text: '0');
  final _bankChargeCtrl = TextEditingController(text: '0');
  double _bookBalance = 0.0;
  double _adjustedBank = 0.0;

  final _passCtrl = TextEditingController();
  int _closingYear = DateTime.now().year;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 7, vsync: this);
    _loadData();
  }

  Future<void> _loadData() async {
    final db = await DatabaseHelper.instance.database;
    final accs = await db.query('chart_of_accounts', orderBy: 'account_code ASC');
    final assets = await db.query('fixed_assets', orderBy: 'id DESC');
    final bankEntries = await db.rawQuery(
      "SELECT SUM(debit) - SUM(credit) as bal FROM journal_entries WHERE account_code IN ('1010', '1020')",
    );
    double bBal = (bankEntries.first['bal'] as num?)?.toDouble() ?? 0.0;
    setState(() {
      _accounts = accs;
      _assetsList = assets;
      _bookBalance = bBal;
      if (_accounts.isNotEmpty) {
        _debitAcc = _accounts.first['account_code'];
        _creditAcc = _accounts.length > 1 ? _accounts[1]['account_code'] : _accounts.first['account_code'];
      }
    });
  }

  Future<void> _saveFixedAsset() async {
    double cost = double.tryParse(_assetCostCtrl.text) ?? 0.0;
    if (_assetNameCtrl.text.isEmpty || cost <= 0) return;

    final db = await DatabaseHelper.instance.database;
    final now = DateTime.now();
    final dateStr = "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
    final name = _assetNameCtrl.text.trim();
    final ref = 'FA-${now.millisecondsSinceEpoch.toString().substring(8)}';

    await db.insert('fixed_assets', {
      'asset_name': name,
      'pool_category': _assetPool,
      'rate_percent': _assetRate,
      'acquisition_date': dateStr,
      'cost': cost,
      'accumulated_dep': 0.0,
    });

    await DatabaseHelper.instance.postJournalLine(date: dateStr, refNo: ref, description: 'Asset - $name', accountCode: '1500', debit: cost, sourceModule: 'FIXED_ASSETS');
    await DatabaseHelper.instance.postJournalLine(date: dateStr, refNo: ref, description: 'Asset - $name', accountCode: '1020', credit: cost, sourceModule: 'FIXED_ASSETS');

    _assetNameCtrl.clear();
    _assetCostCtrl.clear();
    _loadData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ቋሚ ንብረቱ ተመዝግቧል!'), backgroundColor: Colors.green));
  }

  Future<void> _postAdjustingJournal() async {
    double amt = double.tryParse(_amountCtrl.text) ?? 0.0;
    if (amt <= 0 || _descCtrl.text.isEmpty) return;

    final now = DateTime.now();
    final dateStr = "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
    final ref = _refCtrl.text.trim().isEmpty ? 'ADJ-${now.millisecondsSinceEpoch.toString().substring(8)}' : _refCtrl.text.trim();

    await DatabaseHelper.instance.postJournalLine(date: dateStr, refNo: ref, description: _descCtrl.text.trim(), accountCode: _debitAcc, debit: amt, sourceModule: 'ADJUSTING_JOURNAL');
    await DatabaseHelper.instance.postJournalLine(date: dateStr, refNo: ref, description: _descCtrl.text.trim(), accountCode: _creditAcc, credit: amt, sourceModule: 'ADJUSTING_JOURNAL');

    _refCtrl.clear();
    _descCtrl.clear();
    _amountCtrl.clear();
    _loadData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Adjusting Journal ተመዝግቧል!'), backgroundColor: Colors.green));
  }

  void _calcBankRec() {
    double stmt = double.tryParse(_stmtBalCtrl.text) ?? 0.0;
    double dep = double.tryParse(_depTransitCtrl.text) ?? 0.0;
    double chk = double.tryParse(_outCheckCtrl.text) ?? 0.0;
    setState(() => _adjustedBank = stmt + dep - chk);
  }

  Future<void> _saveBankRec() async {
    _calcBankRec();
    final db = await DatabaseHelper.instance.database;
    final now = DateTime.now();
    final dateStr = "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
    double charge = double.tryParse(_bankChargeCtrl.text) ?? 0.0;

    if (charge > 0) {
      await DatabaseHelper.instance.postJournalLine(date: dateStr, refNo: 'BNK-CHG', description: 'Bank Service Charge', accountCode: '5400', debit: charge, sourceModule: 'BANK_REC');
      await DatabaseHelper.instance.postJournalLine(date: dateStr, refNo: 'BNK-CHG', description: 'Bank Service Charge', accountCode: '1020', credit: charge, sourceModule: 'BANK_REC');
    }

    await db.insert('bank_reconciliations', {
      'rec_date': dateStr,
      'statement_balance': double.tryParse(_stmtBalCtrl.text) ?? 0.0,
      'book_balance': _bookBalance,
      'deposits_in_transit': double.tryParse(_depTransitCtrl.text) ?? 0.0,
      'outstanding_checks': double.tryParse(_outCheckCtrl.text) ?? 0.0,
      'bank_charges': charge,
      'adjusted_balance': _adjustedBank,
    });

    _loadData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('የባንክ ማስታረቂያ ተቀምጧል!'), backgroundColor: Colors.green));
  }

  Future<void> _runClosingWizard() async {
    final db = await DatabaseHelper.instance.database;
    final revRes = await db.rawQuery("SELECT SUM(credit) - SUM(debit) as total FROM journal_entries WHERE fiscal_year = ? AND account_code LIKE '4%'", [_closingYear]);
    final expRes = await db.rawQuery("SELECT SUM(debit) - SUM(credit) as total FROM journal_entries WHERE fiscal_year = ? AND account_code LIKE '5%'", [_closingYear]);
    double netIncome = ((revRes.first['total'] as num?)?.toDouble() ?? 0.0) - ((expRes.first['total'] as num?)?.toDouble() ?? 0.0);

    await DatabaseHelper.instance.postJournalLine(
      date: '$_closingYear-12-31',
      refNo: 'CLOSE-$_closingYear',
      description: 'Year-End Closing ($_closingYear)',
      accountCode: '3020',
      credit: netIncome >= 0 ? netIncome : 0.0,
      debit: netIncome < 0 ? netIncome.abs() : 0.0,
      sourceModule: 'CLOSING_WIZARD',
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('የ$_closingYear ዓመት ተዘግቷል! Net Profit: ${netIncome.toStringAsFixed(2)} ETB'), backgroundColor: Colors.purple));
  }
    @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Peachtree Tasks (All Transactions)'),
        backgroundColor: Colors.brown.shade800,
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Sales'),
            Tab(text: 'Purchases'),
            Tab(text: 'Payroll'),
            Tab(text: 'Fixed Assets'),
            Tab(text: 'Adjusting Journal'),
            Tab(text: 'Bank Rec'),
            Tab(text: 'Closing & Backup'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          const SalesScreen(),
          const PurchasesScreen(),
          const PayrollScreen(),
          SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(controller: _assetNameCtrl, decoration: const InputDecoration(labelText: 'የንብረቱ ስም (Asset Name)', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: _assetPool,
                  decoration: const InputDecoration(labelText: 'የታክስ እርጅና ምድብ (ET Tax Pool)', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 'Computers & Software (25%)', child: Text('Computers & Software (25%)')),
                    DropdownMenuItem(value: 'Vehicles & Machinery (20%)', child: Text('Vehicles & Machinery (20%)')),
                    DropdownMenuItem(value: 'Buildings & Structures (5%)', child: Text('Buildings & Structures (5%)')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        _assetPool = v;
                        _assetRate = v.contains('25%') ? 25.0 : (v.contains('20%') ? 20.0 : 5.0);
                      });
                    }
                  },
                ),
                const SizedBox(height: 10),
                TextField(controller: _assetCostCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'የግዢ ዋጋ (Cost ETB)', border: OutlineInputBorder())),
                const SizedBox(height: 12),
                ElevatedButton.icon(onPressed: _saveFixedAsset, icon: const Icon(Icons.add_business), label: const Text('ቋሚ ንብረት መዝግብ')),
                const SizedBox(height: 12),
                ..._assetsList.map((a) => Card(child: ListTile(title: Text('${a['asset_name']} (${a['pool_category']})'), subtitle: Text('Date: ${a['acquisition_date']}'), trailing: Text('${a['cost']} ETB', style: const TextStyle(fontWeight: FontWeight.bold))))),
              ],
            ),
          ),
          SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(controller: _refCtrl, decoration: const InputDecoration(labelText: 'Reference No', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: _descCtrl, decoration: const InputDecoration(labelText: 'ማብራሪያ (Description)', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: _accounts.any((a) => a['account_code'] == _debitAcc) ? _debitAcc : null,
                  decoration: const InputDecoration(labelText: 'Debit Account', border: OutlineInputBorder()),
                  items: _accounts.map((a) => DropdownMenuItem<String>(value: a['account_code'], child: Text('${a['account_code']} - ${a['account_name']}'))).toList(),
                  onChanged: (v) { if (v != null) setState(() => _debitAcc = v); },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: _accounts.any((a) => a['account_code'] == _creditAcc) ? _creditAcc : null,
                  decoration: const InputDecoration(labelText: 'Credit Account', border: OutlineInputBorder()),
                  items: _accounts.map((a) => DropdownMenuItem<String>(value: a['account_code'], child: Text('${a['account_code']} - ${a['account_name']}'))).toList(),
                  onChanged: (v) { if (v != null) setState(() => _creditAcc = v); },
                ),
                const SizedBox(height: 10),
                TextField(controller: _amountCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'መጠን (Amount ETB)', border: OutlineInputBorder())),
                const SizedBox(height: 14),
                ElevatedButton.icon(onPressed: _postAdjustingJournal, icon: const Icon(Icons.check), label: const Text('Post Adjusting Journal')),
              ],
            ),
          ),
          SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(color: Colors.amber.shade50, child: ListTile(title: const Text('Book Balance'), trailing: Text('${_bookBalance.toStringAsFixed(2)} ETB', style: const TextStyle(fontWeight: FontWeight.bold)))),
                const SizedBox(height: 10),
                TextField(controller: _stmtBalCtrl, keyboardType: TextInputType.number, onChanged: (_) => _calcBankRec(), decoration: const InputDecoration(labelText: 'Bank Statement Balance', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: _depTransitCtrl, keyboardType: TextInputType.number, onChanged: (_) => _calcBankRec(), decoration: const InputDecoration(labelText: 'Add: Deposits in Transit', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: _outCheckCtrl, keyboardType: TextInputType.number, onChanged: (_) => _calcBankRec(), decoration: const InputDecoration(labelText: 'Less: Outstanding Checks', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: _bankChargeCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Bank Service Charge', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                Card(color: Colors.green.shade50, child: ListTile(title: const Text('Adjusted Bank Balance'), trailing: Text('${_adjustedBank.toStringAsFixed(2)} ETB', style: const TextStyle(fontWeight: FontWeight.bold)))),
                const SizedBox(height: 12),
                ElevatedButton.icon(onPressed: _saveBankRec, icon: const Icon(Icons.account_balance), label: const Text('Reconcile & Save')),
              ],
            ),
          ),
          SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Year-End Closing Wizard', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  value: _closingYear,
                  decoration: const InputDecoration(labelText: 'Fiscal Year', border: OutlineInputBorder()),
                  items: List.generate(10, (i) => DateTime.now().year - 5 + i).map((y) => DropdownMenuItem(value: y, child: Text('$y'))).toList(),
                  onChanged: (v) { if (v != null) setState(() => _closingYear = v); },
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(onPressed: _runClosingWizard, icon: const Icon(Icons.lock_clock), label: const Text('Run Closing Wizard')),
                const Divider(height: 24),
                const Text('Password & Backup', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextField(controller: _passCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'አዲስ Password / PIN', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  onPressed: () async {
                    if (_passCtrl.text.isEmpty) return;
                    final db = await DatabaseHelper.instance.database;
                    await db.insert('app_settings', {'key': 'app_password', 'value': _passCtrl.text.trim()}, conflictAlgorithm: ConflictAlgorithm.replace);
                    _passCtrl.clear();
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password ተቀምጧል!'), backgroundColor: Colors.green));
                  },
                  icon: const Icon(Icons.lock),
                  label: const Text('Password አስቀምጥ'),
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  onPressed: () async {
                    final path = await DatabaseHelper.instance.backupDatabase();
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Backup: $path'), backgroundColor: Colors.blue));
                  },
                  icon: const Icon(Icons.backup),
                  label: const Text('Backup Database'),
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  onPressed: () async {
                                        final ok = await DatabaseHelper.instance.restoreDatabase();
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(ok ? 'መረጃው ተመልሷል!' : 'Backup የለም'),
                        backgroundColor: ok ? Colors.green : Colors.red,
                      ),
                    );
                  },
                  icon: const Icon(Icons.restore),
                  label: const Text('Restore Database'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

