import 'package:flutter/material.dart';
import 'database_helper.dart';

class AccountingTasksScreen extends StatefulWidget {
  const AccountingTasksScreen({super.key});

  @override
  State<AccountingTasksScreen> createState() => _AccountingTasksScreenState();
}

class _AccountingTasksScreenState extends State<AccountingTasksScreen> {
  final DatabaseHelper _dbHelper = DatabaseHelper();
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _refNoCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  final TextEditingController _amountCtrl = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  String? _debitAccount;
  String? _creditAccount;

  List<Map<String, dynamic>> _coaList = [];
  List<Map<String, dynamic>> _journalList = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _initJournalData();
  }

  Future<void> _initJournalData() async {
    setState(() => _isLoading = true);
    final db = await _dbHelper.database;

    await db.execute('''
      CREATE TABLE IF NOT EXISTS journal_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT,
        reference_no TEXT,
        description TEXT,
        debit_account TEXT,
        credit_account TEXT,
        amount REAL
      )
    ''');

    _coaList = await db.query('chart_of_accounts', orderBy: 'account_id ASC');
    _journalList = await db.query('journal_entries', orderBy: 'id DESC');

    if (_coaList.isNotEmpty) {
      _debitAccount ??= '${_coaList.first['account_id']} - ${_coaList.first['account_name']}';
      _creditAccount ??= '${_coaList.last['account_id']} - ${_coaList.last['account_name']}';
    }

    setState(() => _isLoading = false);
  }
    Future<void> _postJournalEntry() async {
    if (!_formKey.currentState!.validate()) return;
    if (_debitAccount == null || _creditAccount == null) return;

    if (_debitAccount == _creditAccount) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Debit እና Credit አካውንት አንድ አይነት መሆን አይችልም!'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    double amt = double.parse(_amountCtrl.text);
    String dateStr =
        '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';

    final db = await _dbHelper.database;
    await db.insert('journal_entries', {
      'date': dateStr,
      'reference_no': _refNoCtrl.text.trim(),
      'description': _descCtrl.text.trim(),
      'debit_account': _debitAccount,
      'credit_account': _creditAccount,
      'amount': amt,
    });

    _refNoCtrl.clear();
    _descCtrl.clear();
    _amountCtrl.clear();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('General Journal Entry በተሳካ ሁኔታ ተመዝግቧል!'),
          backgroundColor: Colors.green,
        ),
      );
    }
    _initJournalData();
  }

  Future<void> _deleteEntry(int id) async {
    final db = await _dbHelper.database;
    await db.delete('journal_entries', where: 'id = ?', whereArgs: [id]);
    _initJournalData();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }
    @override
  Widget build(BuildContext context) {
    String dateStr =
        '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';

    List<String> accountItems = _coaList
        .map((a) => '${a['account_id']} - ${a['account_name']}')
        .toList();

    return Scaffold(
      appBar: AppBar(
                title: const Text('General Journal Entry (Dr / Cr)'),
        
        backgroundColor: const Color(0xFF004D40),
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Card(
                    elevation: 3,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'General Journal (Debit / Credit Voucher)',
                              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold, color: Color(0xFF004D40)),
                            ),
                            const Divider(),
                            Row(
                              children: [
                                Expanded(child: Text('Journal Date: $dateStr', style: const TextStyle(fontWeight: FontWeight.w600))),
                                TextButton.icon(
                                  onPressed: _pickDate,
                                  icon: const Icon(Icons.calendar_today, size: 18),
                                  label: const Text('Select Date'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _refNoCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Source Document / Reference No (e.g. JV-001) *',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                            ),
                            const SizedBox(height: 10),
                            DropdownButtonFormField<String>(
                              value: accountItems.contains(_debitAccount) ? _debitAccount : null,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Debit Account (Dr.)',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              items: accountItems
                                  .map((acc) => DropdownMenuItem(value: acc, child: Text(acc, style: const TextStyle(fontSize: 13))))
                                  .toList(),
                              onChanged: (v) => setState(() => _debitAccount = v),
                            ),
                            const SizedBox(height: 10),
                            DropdownButtonFormField<String>(
                              value: accountItems.contains(_creditAccount) ? _creditAccount : null,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Credit Account (Cr.)',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              items: accountItems
                                  .map((acc) => DropdownMenuItem(value: acc, child: Text(acc, style: const TextStyle(fontSize: 13))))
                                  .toList(),
                              onChanged: (v) => setState(() => _creditAccount = v),
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: _amountCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'Amount (Dr. = Cr. ETB) *',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              validator: (v) => (double.tryParse(v ?? '') == null || double.parse(v!) <= 0)
                                  ? 'Enter valid amount'
                                  : null,
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: _descCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Journal Description / Memo *',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF004D40),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                ),
                                onPressed: _postJournalEntry,
                                icon: const Icon(Icons.post_add),
                                label: const Text('Post General Journal Entry'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('Posted General Journal Entries', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  _journalList.isEmpty
                      ? const Center(child: Text('No journal entries posted yet.'))
                      : ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _journalList.length,
                          itemBuilder: (ctx, i) {
                            final j = _journalList[i];
                            return Card(
                              child: ListTile(
                                title: Text('${j['reference_no']} | ${j['description']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                subtitle: Text('Date: ${j['date']}\nDr: ${j['debit_account']}\nCr: ${j['credit_account']}'),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text('${(j['amount'] as num).toStringAsFixed(2)}\nETB', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.teal)),
                                    IconButton(
                                      icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                                      onPressed: () => _deleteEntry(j['id'] as int),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ],
              ),
            ),
    );
  }
}
