import 'package:flutter/material.dart';
import 'database_helper.dart';
import 'export_service.dart';

class _JournalLineItem {
  String? selectedAccount;
  final TextEditingController debitCtrl = TextEditingController(text: '0');
  final TextEditingController creditCtrl = TextEditingController(text: '0');
}

class AccountingTasksScreen extends StatefulWidget {
  const AccountingTasksScreen({super.key});

  @override
  State<AccountingTasksScreen> createState() => _AccountingTasksScreenState();
}

class _AccountingTasksScreenState extends State<AccountingTasksScreen> {
  final DatabaseHelper _dbHelper = DatabaseHelper();

  Map<String, dynamic>? _company;
  List<Map<String, dynamic>> _coa = [];
  List<Map<String, dynamic>> _postedEntries = [];

  DateTime _selectedDate = DateTime.now();
  final TextEditingController _voucherCtrl = TextEditingController();
  final TextEditingController _refCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();

  final List<_JournalLineItem> _lines = [
    _JournalLineItem(),
    _JournalLineItem(),
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final db = await _dbHelper.database;
    final compRows = await db.query('company', limit: 1);
    _company = compRows.isNotEmpty ? compRows.first : null;
    _coa = await db.query('chart_of_accounts', orderBy: 'account_id ASC');
    _postedEntries = await db.query('journal_entries', orderBy: 'id DESC');
    if (_voucherCtrl.text.isEmpty) {
      _voucherCtrl.text = 'JV-${(_postedEntries.length ~/ 2) + 101}';
    }
    setState(() {});
  }

  double get _totalDebit => _lines.fold(
      0.0, (sum, l) => sum + (double.tryParse(l.debitCtrl.text) ?? 0.0));

  double get _totalCredit => _lines.fold(
      0.0, (sum, l) => sum + (double.tryParse(l.creditCtrl.text) ?? 0.0));

  bool get _isBalanced =>
      _totalDebit > 0 && (_totalDebit - _totalCredit).abs() < 0.01;
    void _addLine() {
    setState(() {
      _lines.add(_JournalLineItem());
    });
  }

  void _removeLine(int index) {
    if (_lines.length <= 2) return;
    setState(() {
      _lines.removeAt(index);
    });
  }

  Future<void> _postJournalEntry() async {
    if (!_isBalanced) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Total Debit እና Total Credit እኩል መሆን አለባቸው!'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    for (var l in _lines) {
      double dr = double.tryParse(l.debitCtrl.text) ?? 0.0;
      double cr = double.tryParse(l.creditCtrl.text) ?? 0.0;
      if ((dr > 0 || cr > 0) &&
          (l.selectedAccount == null || l.selectedAccount!.isEmpty)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('እባክዎ ለሁሉም መስመሮች ከChart of Accounts አካውንት ይምረጡ!'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
    }

    String dateStr =
        '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';
    final db = await _dbHelper.database;

    for (var l in _lines) {
      double dr = double.tryParse(l.debitCtrl.text) ?? 0.0;
      double cr = double.tryParse(l.creditCtrl.text) ?? 0.0;
      if (dr == 0 && cr == 0) continue;

      var parts = l.selectedAccount!.split(' - ');
      String accId = parts.first.trim();
      String accName =
          parts.length > 1 ? parts.sublist(1).join(' - ').trim() : accId;

      await db.insert('journal_entries', {
        'voucher_no': _voucherCtrl.text.trim(),
        'date': dateStr,
        'reference_no': _refCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'account_id': accId,
        'account_name': accName,
        'debit': dr,
        'credit': cr,
      });
    }

    _refCtrl.clear();
    _descCtrl.clear();
    _lines.clear();
    _lines.addAll([_JournalLineItem(), _JournalLineItem()]);
    _voucherCtrl.clear();

    await _loadData();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('General Journal Entry በትክክል ተመዝግቧል!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }
    @override
  Widget build(BuildContext context) {
    String dateStr =
        '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';
    List<String> coaItems =
        _coa.map((a) => '${a['account_id']} - ${a['account_name']}').toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('General Journal Entry (Dr / Cr)'),
        backgroundColor: Colors.teal.shade900,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.print),
            tooltip: 'Print General Journal',
            onPressed: () {
              ExportService.exportAndPrintPdf(
                company: _company,
                reportTitle: 'GENERAL JOURNAL REGISTER',
                periodLabel: 'As of $dateStr',
                lines: _postedEntries
                    .map((e) => ReportExportLine(
                          label:
                              '${e['date']} | ${e['voucher_no']} | ${e['account_id']} - ${e['account_name']} (${(e['debit'] as num) > 0 ? 'Dr' : 'Cr'})',
                          amount: (e['debit'] as num) > 0
                              ? (e['debit'] as num).toDouble()
                              : (e['credit'] as num).toDouble(),
                        ))
                    .toList(),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Card(
              elevation: 3,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('Date: $dateStr',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _selectedDate,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2035),
                            );
                            if (picked != null) {
                              setState(() => _selectedDate = picked);
                            }
                          },
                          icon: const Icon(Icons.calendar_today, size: 16),
                          label: const Text('Pick Date'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _voucherCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Voucher No',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _refCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Source Doc / Ref No',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _descCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Journal Memo / Explanation',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const Divider(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Journal Lines (Linked to COA)',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                              color: Colors.teal),
                        ),
                        OutlinedButton.icon(
                          onPressed: _addLine,
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('Add Line'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ...List.generate(_lines.length, (i) {
                      final line = _lines[i];
                      if (line.selectedAccount != null &&
                          !coaItems.contains(line.selectedAccount)) {
                        line.selectedAccount = null;
                      }
                      return Card(
                        color: Colors.grey.shade50,
                        margin: const EdgeInsets.only(bottom: 8),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: DropdownButtonFormField<String>(
                                      value: line.selectedAccount,
                                      isExpanded: true,
                                      decoration: InputDecoration(
                                        labelText: 'Line ${i + 1}: Account *',
                                        border: const OutlineInputBorder(),
                                        isDense: true,
                                      ),
                                      items: coaItems
                                          .map((e) => DropdownMenuItem(
                                              value: e,
                                              child: Text(e,
                                                  style: const TextStyle(
                                                      fontSize: 12))))
                                          .toList(),
                                      onChanged: (v) => setState(
                                          () => line.selectedAccount = v),
                                    ),
                                  ),
                                  if (_lines.length > 2)
                                    IconButton(
                                      icon: const Icon(Icons.remove_circle,
                                          color: Colors.red, size: 20),
                                      onPressed: () => _removeLine(i),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: line.debitCtrl,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                              decimal: true),
                                      decoration: const InputDecoration(
                                        labelText: 'Debit (ETB)',
                                        border: OutlineInputBorder(),
                                        isDense: true,
                                      ),
                                      onChanged: (_) => setState(() {}),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextField(
                                      controller: line.creditCtrl,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                              decimal: true),
                                      decoration: const InputDecoration(
                                        labelText: 'Credit (ETB)',
                                        border: OutlineInputBorder(),
                                        isDense: true,
                                      ),
                                      onChanged: (_) => setState(() {}),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                                        Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _isBalanced
                            ? Colors.green.shade50
                            : Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: _isBalanced ? Colors.green : Colors.red),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Total Dr: ${_totalDebit.toStringAsFixed(2)}',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 12.5),
                          ),
                          Text(
                            'Total Cr: ${_totalCredit.toStringAsFixed(2)}',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 12.5),
                          ),
                          Text(
                            _isBalanced ? 'BALANCED' : 'OUT OF BALANCE',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: _isBalanced
                                  ? Colors.green.shade800
                                  : Colors.red.shade800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.teal.shade900,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: _postJournalEntry,
                        icon: const Icon(Icons.check_circle),
                        label: const Text('Post General Journal Entry'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Posted General Journal (4-Column Table)',
                      style: TextStyle(
                          fontWeight: FontWeight.bold, color: Colors.indigo),
                    ),
                    const SizedBox(height: 8),
                    Table(
                      border: TableBorder.all(color: Colors.grey.shade400),
                      columnWidths: const {
                        0: FlexColumnWidth(1.3),
                        1: FlexColumnWidth(2.4),
                        2: FlexColumnWidth(1.1),
                        3: FlexColumnWidth(1.1),
                      },
                      children: [
                        TableRow(
                          decoration:
                              BoxDecoration(color: Colors.teal.shade50),
                          children: const [
                            Padding(
                                padding: EdgeInsets.all(6),
                                child: Text('Date',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12))),
                            Padding(
                                padding: EdgeInsets.all(6),
                                child: Text('Account',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12))),
                            Padding(
                                padding: EdgeInsets.all(6),
                                child: Text('Dr',
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12))),
                            Padding(
                                padding: EdgeInsets.all(6),
                                child: Text('Cr',
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12))),
                          ],
                        ),
                        ..._postedEntries.map((e) => TableRow(
                              children: [
                                Padding(
                                    padding: const EdgeInsets.all(6),
                                    child: Text(e['date'] ?? '',
                                        style: const TextStyle(fontSize: 11))),
                                Padding(
                                    padding: const EdgeInsets.all(6),
                                    child: Text(
                                        '${e['account_id']} - ${e['account_name']}',
                                        style: const TextStyle(fontSize: 11))),
                                Padding(
                                    padding: const EdgeInsets.all(6),
                                    child: Text(
                                        ((e['debit'] as num?)?.toDouble() ??
                                                0.0)
                                            .toStringAsFixed(2),
                                        textAlign: TextAlign.right,
                                        style: const TextStyle(fontSize: 11))),
                                Padding(
                                    padding: const EdgeInsets.all(6),
                                    child: Text(
                                        ((e['credit'] as num?)?.toDouble() ??
                                                0.0)
                                            .toStringAsFixed(2),
                                        textAlign: TextAlign.right,
                                        style: const TextStyle(fontSize: 11))),
                              ],
                            )),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
