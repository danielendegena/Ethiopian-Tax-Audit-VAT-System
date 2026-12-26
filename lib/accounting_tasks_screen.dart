import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'database_helper.dart';

class AccountingTasksScreen extends StatefulWidget {
  const AccountingTasksScreen({super.key});

  @override
  State<AccountingTasksScreen> createState() => _AccountingTasksScreenState();
}

class _AccountingTasksScreenState extends State<AccountingTasksScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final DatabaseHelper dbHelper = DatabaseHelper.instance;
  final NumberFormat fmt = NumberFormat('#,##0.00');

  List<Map<String, dynamic>> accounts = [];
  List<Map<String, dynamic>> recentJournal = [];
  List<Map<String, dynamic>> reconHistory = [];

  final jDateCtrl = TextEditingController(text: DateFormat('yyyy-MM-dd').format(DateTime.now()));
  String? selectedAccountId;
  final lineDescCtrl = TextEditingController();
  final debitCtrl = TextEditingController(text: '0');
  final creditCtrl = TextEditingController(text: '0');

  final List<Map<String, dynamic>> pendingLines = [];
  bool isPostingJournal = false;

  // Bank Reconciliation Controllers
  String? selectedBankAccountId;
  final bankNameCtrl = TextEditingController();
  final stmtDateCtrl = TextEditingController(text: DateFormat('yyyy-MM-dd').format(DateTime.now()));
  final stmtBalCtrl = TextEditingController(text: '0');
  final bookBalCtrl = TextEditingController(text: '0');
  final depInTransitCtrl = TextEditingController(text: '0');
  final outChecksCtrl = TextEditingController(text: '0');
  final bankErrAddCtrl = TextEditingController(text: '0');
  final bankErrDedCtrl = TextEditingController(text: '0');
  final interestCtrl = TextEditingController(text: '0');
  final nsfCtrl = TextEditingController(text: '0');
  final serviceChargeCtrl = TextEditingController(text: '0');
  final compErrCtrl = TextEditingController(text: '0');
  final reconNotesCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    jDateCtrl.dispose();
    lineDescCtrl.dispose();
    debitCtrl.dispose();
    creditCtrl.dispose();
    bankNameCtrl.dispose();
    stmtDateCtrl.dispose();
    stmtBalCtrl.dispose();
    bookBalCtrl.dispose();
    depInTransitCtrl.dispose();
    outChecksCtrl.dispose();
    bankErrAddCtrl.dispose();
    bankErrDedCtrl.dispose();
    interestCtrl.dispose();
    nsfCtrl.dispose();
    serviceChargeCtrl.dispose();
    compErrCtrl.dispose();
    reconNotesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final db = await dbHelper.database;
    final coa = await dbHelper.getChartOfAccounts();
    final jRows = await db.query('journal_entries', orderBy: 'date DESC, id DESC', limit: 30);
    final rRows = await db.query('bank_reconciliations', orderBy: 'statement_date DESC, id DESC');

    if (!mounted) return;
    setState(() {
      accounts = coa;
      recentJournal = jRows;
      reconHistory = rRows;
    });
  }

  double get _totalPendingDebit =>
      pendingLines.fold(0.0, (sum, l) => sum + ((l['debit'] as num?)?.toDouble() ?? 0.0));

  double get _totalPendingCredit =>
      pendingLines.fold(0.0, (sum, l) => sum + ((l['credit'] as num?)?.toDouble() ?? 0.0));

  bool get _isJournalBalanced =>
      pendingLines.length >= 2 && (_totalPendingDebit - _totalPendingCredit).abs() < 0.01 && _totalPendingDebit > 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('General Journal & Bank Reconciliation'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.amber,
          tabs: const [
            Tab(icon: Icon(Icons.edit_note), text: 'General Journal Entry'),
            Tab(icon: Icon(Icons.account_balance), text: 'Bank Reconciliation'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildGeneralJournalTab(),
          _buildBankReconciliationTab(),
        ],
      ),
    );
  }

  Widget _buildGeneralJournalTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'General Journal Entry',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF17365D)),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: jDateCtrl,
                    readOnly: true,
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: DateTime.tryParse(jDateCtrl.text) ?? DateTime.now(),
                        firstDate: DateTime(2015),
                        lastDate: DateTime(2050),
                      );
                      if (picked != null) {
                        setState(() => jDateCtrl.text = DateFormat('yyyy-MM-dd').format(picked));
                      }
                    },
                    decoration: const InputDecoration(
                      labelText: 'Journal Date',
                      border: OutlineInputBorder(),
                      suffixIcon: Icon(Icons.calendar_month),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Add Journal Line',
                    style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D)),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: accounts.any((a) => a['account_id'].toString() == selectedAccountId) ? selectedAccountId : null,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Select Account ID & Name',
                      border: OutlineInputBorder(),
                    ),
                    items: accounts.map((a) {
                      final id = a['account_id'].toString();
                      final name = a['account_name'].toString();
                      return DropdownMenuItem<String>(
                        value: id,
                        child: Text('$id - $name', overflow: TextOverflow.ellipsis),
                      );
                    }).toList(),
                    onChanged: (val) => setState(() => selectedAccountId = val),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: lineDescCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: debitCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Debit (ETB)', border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: creditCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Credit (ETB)', border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed: _addJournalLine,
                        icon: const Icon(Icons.add),
                        label: const Text('Add Line'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (pendingLines.isNotEmpty) ...[
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowColor: WidgetStateProperty.all(const Color(0xFFE9EEF5)),
                        columns: const [
                          DataColumn(label: Text('Account ID')),
                          DataColumn(label: Text('Account Name')),
                          DataColumn(label: Text('Description')),
                          DataColumn(label: Text('Debit'), numeric: true),
                          DataColumn(label: Text('Credit'), numeric: true),
                          DataColumn(label: Text('Remove')),
                        ],
                        rows: List.generate(pendingLines.length, (i) {
                          final line = pendingLines[i];
                          return DataRow(cells: [
                            DataCell(Text(line['account_id'].toString(), style: const TextStyle(fontWeight: FontWeight.bold))),
                            DataCell(Text(line['account_name'].toString())),
                            DataCell(Text(line['description'].toString())),
                            DataCell(Text(fmt.format(line['debit']))),
                                                        DataCell(Text(fmt.format(line['credit']))),
                            DataCell(
                              IconButton(
                                icon: const Icon(Icons.delete_outline, color: Colors.red),
                                onPressed: () => setState(() => pendingLines.removeAt(i)),
                              ),
                            ),
                          ]);
                        }),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      color: _isJournalBalanced ? const Color(0xFFE6F4EA) : const Color(0xFFFCE8E6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Total Debit: ${fmt.format(_totalPendingDebit)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                          Text('Total Credit: ${fmt.format(_totalPendingCredit)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                          Text(
                            _isJournalBalanced ? 'BALANCED' : 'OUT OF BALANCE',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: _isJournalBalanced ? Colors.green.shade800 : Colors.red.shade800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 46,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF17365D),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: (!_isJournalBalanced || isPostingJournal) ? null : _postGeneralJournal,
                        icon: const Icon(Icons.check_circle),
                        label: Text(isPostingJournal ? 'Posting...' : 'POST GENERAL JOURNAL'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Recent General Journal Entries', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 8),
          ...recentJournal.map((j) {
            final dr = (j['debit'] as num?)?.toDouble() ?? 0.0;
            final cr = (j['credit'] as num?)?.toDouble() ?? 0.0;
            return Card(
              child: ListTile(
                title: Text('${j['account_id']} - ${j['account_name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('${j['date']} | ${j['description'] ?? ''}'),
                trailing: Text(
                  dr > 0 ? 'Dr ${fmt.format(dr)}' : 'Cr ${fmt.format(cr)}',
                  style: TextStyle(fontWeight: FontWeight.bold, color: dr > 0 ? Colors.indigo : Colors.teal),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  void _addJournalLine() {
    if ((selectedAccountId ?? '').isEmpty) return;
    final dr = double.tryParse(debitCtrl.text) ?? 0.0;
    final cr = double.tryParse(creditCtrl.text) ?? 0.0;
    if ((dr <= 0 && cr <= 0) || (dr > 0 && cr > 0)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter either a Debit amount OR a Credit amount.')),
      );
      return;
    }
    final acc = accounts.firstWhere((a) => a['account_id'].toString() == selectedAccountId);
    setState(() {
      pendingLines.add({
        'account_id': acc['account_id'].toString(),
        'account_name': acc['account_name'].toString(),
        'description': lineDescCtrl.text.trim(),
        'debit': dr,
        'credit': cr,
      });
      lineDescCtrl.clear();
      debitCtrl.text = '0';
      creditCtrl.text = '0';
    });
  }

  Future<void> _postGeneralJournal() async {
    if (!_isJournalBalanced) return;
    setState(() => isPostingJournal = true);
    try {
      for (final line in pendingLines) {
        await dbHelper.postJournalLine(
          date: jDateCtrl.text.trim(),
          accountId: line['account_id'].toString(),
          accountName: line['account_name'].toString(),
          description: line['description'].toString(),
          debit: (line['debit'] as num).toDouble(),
          credit: (line['credit'] as num).toDouble(),
          sourceType: 'General',
        );
      }
      setState(() => pendingLines.clear());
      await _loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('General Journal Posted Successfully!')),
      );
    } finally {
      if (mounted) setState(() => isPostingJournal = false);
    }
  }
    // ===========================================================================
  // TAB 2: BANK RECONCILIATION & DIRECT ADJUSTING JOURNAL ENTRY
  // ===========================================================================
  double get _adjustedBankBalance {
    final stmt = double.tryParse(stmtBalCtrl.text) ?? 0.0;
    final dep = double.tryParse(depInTransitCtrl.text) ?? 0.0;
    final out = double.tryParse(outChecksCtrl.text) ?? 0.0;
    final bErrAdd = double.tryParse(bankErrAddCtrl.text) ?? 0.0;
    final bErrDed = double.tryParse(bankErrDedCtrl.text) ?? 0.0;
    return stmt + dep - out + bErrAdd - bErrDed;
  }

  double get _adjustedBookBalance {
    final book = double.tryParse(bookBalCtrl.text) ?? 0.0;
    final interest = double.tryParse(interestCtrl.text) ?? 0.0;
    final nsf = double.tryParse(nsfCtrl.text) ?? 0.0;
    final fee = double.tryParse(serviceChargeCtrl.text) ?? 0.0;
    final cErr = double.tryParse(compErrCtrl.text) ?? 0.0;
    return book + interest - nsf - fee + cErr;
  }

  Widget _buildBankReconciliationTab() {
    final diff = _adjustedBankBalance - _adjustedBookBalance;
    final isReconciled = diff.abs() < 0.01;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Bank Reconciliation Statement',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF17365D)),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<String>(
                          value: accounts.any((a) => a['account_id'].toString() == selectedBankAccountId)
                              ? selectedBankAccountId
                              : null,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Select Bank Account ID',
                            border: OutlineInputBorder(),
                          ),
                          items: accounts.map((a) {
                            final id = a['account_id'].toString();
                            return DropdownMenuItem<String>(
                              value: id,
                              child: Text('$id - ${a['account_name']}', overflow: TextOverflow.ellipsis),
                            );
                          }).toList(),
                          onChanged: (v) {
                            final acc = accounts.firstWhere((a) => a['account_id'].toString() == v);
                            setState(() {
                              selectedBankAccountId = v;
                              bankNameCtrl.text = acc['account_name'].toString();
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: stmtDateCtrl,
                          readOnly: true,
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: DateTime.tryParse(stmtDateCtrl.text) ?? DateTime.now(),
                              firstDate: DateTime(2015),
                              lastDate: DateTime(2050),
                            );
                            if (picked != null) {
                              setState(() => stmtDateCtrl.text = DateFormat('yyyy-MM-dd').format(picked));
                            }
                          },
                          decoration: const InputDecoration(
                            labelText: 'Statement Date',
                            border: OutlineInputBorder(),
                            suffixIcon: Icon(Icons.calendar_month),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text('PART A: BANK STATEMENT SECTION', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
                  const SizedBox(height: 8),
                  _numField(stmtBalCtrl, 'Ending Bank Statement Balance'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: _numField(depInTransitCtrl, 'Add: Deposits in Transit')),
                      const SizedBox(width: 8),
                      Expanded(child: _numField(outChecksCtrl, 'Deduct: Outstanding Checks')),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: _numField(bankErrAddCtrl, 'Add: Bank Error (+)')),
                      const SizedBox(width: 8),
                      Expanded(child: _numField(bankErrDedCtrl, 'Deduct: Bank Error (-)')),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text('PART B: COMPANY BOOK SECTION', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
                  const SizedBox(height: 8),
                  _numField(bookBalCtrl, 'Ending Company Book Balance'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: _numField(interestCtrl, 'Add: Interest / Bank Collection')),
                      const SizedBox(width: 8),
                      Expanded(child: _numField(nsfCtrl, 'Deduct: NSF (Bounced) Checks')),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: _numField(serviceChargeCtrl, 'Deduct: Bank Service Charge')),
                      const SizedBox(width: 8),
                      Expanded(child: _numField(compErrCtrl, 'Add/(Deduct): Company Error')),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isReconciled ? const Color(0xFFE6F4EA) : const Color(0xFFFCE8E6),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        _summaryRow('Adjusted Bank Balance:', _adjustedBankBalance),
                        _summaryRow('Adjusted Book Balance:', _adjustedBookBalance),
                        const Divider(),
                        _summaryRow(
                          isReconciled ? 'Difference (RECONCILED):' : 'Unreconciled Difference:',
                          diff,
                          bold: true,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF17365D),
                            foregroundColor: Colors.white,
                          ),
                          onPressed: _saveReconciliation,
                          icon: const Icon(Icons.save),
                          label: const Text('Save Bank Reconciliation'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            setState(() {
                              jDateCtrl.text = stmtDateCtrl.text;
                              selectedAccountId = selectedBankAccountId;
                              lineDescCtrl.text = 'Bank Reconciliation Adjustment (${bankNameCtrl.text})';
                            });
                            _tabController.animateTo(0);
                          },
                          icon: const Icon(Icons.post_add),
                          label: const Text('Record Adjusting Journal'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _numField(TextEditingController ctrl, String label) {
    return TextField(
      controller: ctrl,
      keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      ),
    );
  }

  Widget _summaryRow(String label, double val, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
                    Text('${fmt.format(val)} ETB', style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.w600)),
        ],
      ),
    );
  }

  Future<void> _saveReconciliation() async {
    if ((selectedBankAccountId ?? '').isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a Bank Account ID first.')),
      );
      return;
    }
    final db = await dbHelper.database;
    await db.insert('bank_reconciliations', {
      'bank_account_id': selectedBankAccountId,
      'bank_name': bankNameCtrl.text.trim(),
      'statement_date': stmtDateCtrl.text.trim(),
      'statement_balance': double.tryParse(stmtBalCtrl.text) ?? 0.0,
      'book_balance': double.tryParse(bookBalCtrl.text) ?? 0.0,
      'deposits_in_transit': double.tryParse(depInTransitCtrl.text) ?? 0.0,
      'outstanding_checks': double.tryParse(outChecksCtrl.text) ?? 0.0,
      'bank_error_add': double.tryParse(bankErrAddCtrl.text) ?? 0.0,
      'bank_error_deduct': double.tryParse(bankErrDedCtrl.text) ?? 0.0,
      'interest_earned': double.tryParse(interestCtrl.text) ?? 0.0,
      'nsf_amount': double.tryParse(nsfCtrl.text) ?? 0.0,
      'service_charge': double.tryParse(serviceChargeCtrl.text) ?? 0.0,
      'company_error_adjust': double.tryParse(compErrCtrl.text) ?? 0.0,
      'adjusted_bank_balance': _adjustedBankBalance,
      'adjusted_book_balance': _adjustedBookBalance,
      'difference': _adjustedBankBalance - _adjustedBookBalance,
      'notes': reconNotesCtrl.text.trim(),
    });
    await _loadData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Bank Reconciliation Saved!')),
    );
  }
}
