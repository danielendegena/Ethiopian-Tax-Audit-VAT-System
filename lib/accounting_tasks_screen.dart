import 'package:flutter/material.dart';
import 'database_helper.dart';

class AccountingTasksScreen extends StatefulWidget {
  const AccountingTasksScreen({super.key});

  @override
  State<AccountingTasksScreen> createState() => _AccountingTasksScreenState();
}

class _AccountingTasksScreenState extends State<AccountingTasksScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  List<Map<String, dynamic>> _accounts = [];
  List<Map<String, dynamic>> _fixedAssets = [];
  List<Map<String, dynamic>> _journalEntries = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  Future<void> _loadData() async {
    final db = await _dbHelper.database;
    final accs = await db.query('chart_of_accounts', orderBy: 'account_id ASC');
    final assets = await db.query('fixed_assets', orderBy: 'id DESC');
    final journals = await db.query('journal_entries', orderBy: 'date DESC, id DESC');

    setState(() {
      _accounts = accs;
      _fixedAssets = assets;
      _journalEntries = journals;
    });
  }

    void _showJournalDialog([Map<String, dynamic>? existing]) {
    if (_accounts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add accounts in Maintain -> Chart of Accounts first!')),
      );
      return;
    }

    String selectedAccId = existing?['account_id']?.toString() ??
        _accounts.first['account_id'].toString();
    if (!_accounts.any((a) => a['account_id'].toString() == selectedAccId)) {
      selectedAccId = _accounts.first['account_id'].toString();
    }

    final dateCtrl = TextEditingController(
      text: existing?['date'] ?? DateTime.now().toIso8601String().split('T').first,
    );
    final refCtrl = TextEditingController(text: existing?['reference'] ?? 'JV-001');
    final descCtrl = TextEditingController(text: existing?['description'] ?? '');
    final debitCtrl = TextEditingController(text: (existing?['debit'] ?? 0).toString());
    final creditCtrl = TextEditingController(text: (existing?['credit'] ?? 0).toString());

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'New Journal Entry' : 'Edit Journal Entry'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: dateCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Date (YYYY-MM-DD)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: refCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Reference / Voucher No.',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: selectedAccId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Select Account (Chart of Accounts) *',
                    border: OutlineInputBorder(),
                  ),
                  items: _accounts.map((acc) {
                    return DropdownMenuItem<String>(
                      value: acc['account_id'].toString(),
                      child: Text('${acc['account_id']} - ${acc['description']}'),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => selectedAccId = val);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Memo / Description *',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: debitCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Debit (ETB)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: creditCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Credit (ETB)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                final matchedAcc = _accounts.firstWhere(
                  (a) => a['account_id'].toString() == selectedAccId,
                );
                final db = await _dbHelper.database;
                final data = {
                  'date': dateCtrl.text.trim(),
                  'reference': refCtrl.text.trim(),
                  'account_id': selectedAccId,
                  'account_name': matchedAcc['description'].toString(),
                  'description': descCtrl.text.trim(),
                  'debit': double.tryParse(debitCtrl.text) ?? 0.0,
                  'credit': double.tryParse(creditCtrl.text) ?? 0.0,
                };

                if (existing == null) {
                  await db.insert('journal_entries', data);
                } else {
                  await db.update('journal_entries', data, where: 'id = ?', whereArgs: [existing['id']]);
                }

                if (context.mounted) Navigator.pop(context);
                _loadData();
              },
              child: const Text('Save Entry'),
            ),
          ],
        ),
      ),
    );
  }
  void _showDepreciationDialog([Map<String, dynamic>? existingAsset]) {
    if (_accounts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please register accounts in Chart of Accounts first!')),
      );
      return;
    }

    String selectedAssetAccId = existingAsset?['asset_account_id']?.toString() ??
        _accounts.first['account_id'].toString();
    if (!_accounts.any((a) => a['account_id'].toString() == selectedAssetAccId)) {
      selectedAssetAccId = _accounts.first['account_id'].toString();
    }

    String depExpenseAccId = _accounts.first['account_id'].toString();
    String accumDepAccId = _accounts.first['account_id'].toString();

    final costCtrl = TextEditingController(
      text: (existingAsset?['cost'] ?? 0).toString(),
    );
    final rateCtrl = TextEditingController(
      text: (existingAsset?['depreciation_rate'] ?? 20).toString(),
    );
    final periodMonthsCtrl = TextEditingController(text: '12');
    final dateCtrl = TextEditingController(
      text: DateTime.now().toIso8601String().split('T').first,
    );

    double calculatedDep = 0.0;
    void calcDep() {
      final cost = double.tryParse(costCtrl.text) ?? 0.0;
      final rate = double.tryParse(rateCtrl.text) ?? 0.0;
      final months = double.tryParse(periodMonthsCtrl.text) ?? 12.0;
      calculatedDep = (cost * (rate / 100.0)) * (months / 12.0);
    }

    calcDep();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Calculate & Post Depreciation (COA Linked)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: selectedAssetAccId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Select Fixed Asset (from Chart of Accounts) *',
                    border: OutlineInputBorder(),
                  ),
                  items: _accounts.map((acc) {
                    return DropdownMenuItem<String>(
                      value: acc['account_id'].toString(),
                      child: Text('${acc['account_id']} - ${acc['description']}'),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setDialogState(() {
                        selectedAssetAccId = val;
                        final linked = _fixedAssets.where((fa) => fa['asset_account_id'] == val).toList();
                        if (linked.isNotEmpty) {
                          costCtrl.text = linked.first['cost'].toString();
                          rateCtrl.text = linked.first['depreciation_rate'].toString();
                          calcDep();
                        }
                      });
                    }
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: costCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setDialogState(() => calcDep()),
                        decoration: const InputDecoration(
                          labelText: 'Asset Cost (ETB)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: rateCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setDialogState(() => calcDep()),
                        decoration: const InputDecoration(
                          labelText: 'Tax Rate (%)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: periodMonthsCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setDialogState(() => calcDep()),
                        decoration: const InputDecoration(
                          labelText: 'Months (1 or 12)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: dateCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Posting Date',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: depExpenseAccId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Debit: Depreciation Expense Account',
                    border: OutlineInputBorder(),
                  ),
                  items: _accounts.map((acc) {
                    return DropdownMenuItem<String>(
                      value: acc['account_id'].toString(),
                      child: Text('${acc['account_id']} - ${acc['description']}'),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => depExpenseAccId = val);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: accumDepAccId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Credit: Accumulated Depreciation Account',
                    border: OutlineInputBorder(),
                  ),
                  items: _accounts.map((acc) {
                    return DropdownMenuItem<String>(
                      value: acc['account_id'].toString(),
                      child: Text('${acc['account_id']} - ${acc['description']}'),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => accumDepAccId = val);
                  },
                ),

                                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.teal.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.teal),
                  ),
                  child: Text(
                    'Calculated Depreciation: ${calculatedDep.toStringAsFixed(2)} ETB',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (calculatedDep <= 0) return;
                final db = await _dbHelper.database;
                final assetAcc = _accounts.firstWhere((a) => a['account_id'].toString() == selectedAssetAccId);
                final expAcc = _accounts.firstWhere((a) => a['account_id'].toString() == depExpenseAccId);
                final accumAcc = _accounts.firstWhere((a) => a['account_id'].toString() == accumDepAccId);

                final ref = 'DEP-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
                final memo = 'Depreciation for [${assetAcc['account_id']}] ${assetAcc['description']}';

                await db.insert('journal_entries', {
                  'date': dateCtrl.text.trim(),
                  'reference': ref,
                  'account_id': depExpenseAccId,
                  'account_name': expAcc['description'].toString(),
                  'description': memo,
                  'debit': calculatedDep,
                  'credit': 0.0,
                });

                await db.insert('journal_entries', {
                  'date': dateCtrl.text.trim(),
                  'reference': ref,
                  'account_id': accumDepAccId,
                  'account_name': accumAcc['description'].toString(),
                  'description': memo,
                  'debit': 0.0,
                  'credit': calculatedDep,
                });

                if (existingAsset != null) {
                  final prevAccum = (existingAsset['accumulated_depreciation'] as num?)?.toDouble() ?? 0.0;
                  await db.update(
                    'fixed_assets',
                    {'accumulated_depreciation': prevAccum + calculatedDep},
                    where: 'id = ?',
                    whereArgs: [existingAsset['id']],
                  );
                }

                if (context.mounted) Navigator.pop(context);
                _loadData();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Depreciation Posted to Journal & Asset Register!'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              },
              child: const Text('Post Depreciation'),
            ),
          ],
        ),
      ),
    );
  }

    Future<void> _deleteItem(String table, int id) async {
    final db = await _dbHelper.database;
    await db.delete(table, where: 'id = ?', whereArgs: [id]);
    _loadData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Accounting Tasks & Depreciation'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(icon: Icon(Icons.book), text: 'General Journal'),
            Tab(icon: Icon(Icons.trending_down), text: 'Fixed Asset Depreciation'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildJournalTab(),
          _buildDepreciationTab(),
        ],
      ),
    );
  }

  Widget _buildJournalTab() {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showJournalDialog(),
        icon: const Icon(Icons.add),
        label: const Text('New Journal Entry'),
      ),
      body: _journalEntries.isEmpty
          ? const Center(child: Text('No journal entries recorded yet.'))
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _journalEntries.length,
              itemBuilder: (context, index) {
                final j = _journalEntries[index];
                return Card(
                  child: ListTile(
                    title: Text(
                      '[${j['account_id']}] ${j['account_name']} (${j['reference']})',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      'Date: ${j['date']} | ${j['description']}\n'
                      'Debit: ${j['debit']} ETB  |  Credit: ${j['credit']} ETB',
                    ),
                    isThreeLine: true,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit, color: Colors.blue),
                          onPressed: () => _showJournalDialog(j),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () => _deleteItem('journal_entries', j['id']),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _buildDepreciationTab() {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showDepreciationDialog(),
        icon: const Icon(Icons.calculate),
        label: const Text('Run Asset Depreciation'),
      ),
      body: _fixedAssets.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('No fixed assets listed yet. Tap below to run depreciation from Chart of Accounts.'),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: () => _showDepreciationDialog(),
                    icon: const Icon(Icons.calculate),
                    label: const Text('Calculate Depreciation from COA'),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _fixedAssets.length,
              itemBuilder: (context, index) {
                final asset = _fixedAssets[index];
                final cost = (asset['cost'] as num?)?.toDouble() ?? 0.0;
                final accum = (asset['accumulated_depreciation'] as num?)?.toDouble() ?? 0.0;
                final nbv = cost - accum;

                return Card(
                  child: ListTile(
                    title: Text(
                      '[${asset['asset_account_id']}] ${asset['asset_name']}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      'Cost: ${cost.toStringAsFixed(2)} | Rate: ${asset['depreciation_rate']}%\n'
                      'Accum. Dep: ${accum.toStringAsFixed(2)} | Net Book Value: ${nbv.toStringAsFixed(2)} ETB',
                    ),
                    isThreeLine: true,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Post Depreciation',
                          icon: const Icon(Icons.calculate, color: Colors.teal),
                          onPressed: () => _showDepreciationDialog(asset),
                        ),
                        IconButton(
                          tooltip: 'Delete Asset',
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () => _deleteItem('fixed_assets', asset['id']),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}


  
