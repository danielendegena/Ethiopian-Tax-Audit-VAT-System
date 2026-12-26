import 'package:flutter/material.dart';
import 'database_helper.dart';
import 'export_service.dart';

class AccountingTasksScreen extends StatefulWidget {
  const AccountingTasksScreen({super.key});

  @override
  State<AccountingTasksScreen> createState() => _AccountingTasksScreenState();
}

class _AccountingTasksScreenState extends State<AccountingTasksScreen> {
  final DatabaseHelper _dbHelper = DatabaseHelper();

  Map<String, dynamic>? _company;
  List<Map<String, dynamic>> _coa = [];
  List<Map<String, dynamic>> _entries = [];

  DateTime _entryDate = DateTime.now();
  final TextEditingController _refCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();

  String _sourceDocType = 'Cash Receipt Voucher (CRV)';
  final List<String> _sourceDocuments = [
    'Cash Receipt Voucher (CRV)',
    'Payment Voucher (PV)',
    'Check Payment Voucher (CPV)',
    'Bank Deposit Slip',
    'Bank Debit / Credit Advice',
    'Journal Voucher (JV)',
    'Tax / VAT / WHT Adjustment Memo',
  ];

  // 7 Accounts Linked to COA (3 Debits + 4 Credits)
  String? _drAcc1;
  String? _drAcc2;
  String? _drAcc3;
  String? _crAcc1;
  String? _crAcc2;
  String? _crAcc3;
  String? _crAcc4;

  final TextEditingController _drAmt1Ctrl = TextEditingController(text: '0');
  final TextEditingController _drAmt2Ctrl = TextEditingController(text: '0');
  final TextEditingController _drAmt3Ctrl = TextEditingController(text: '0');
  final TextEditingController _crAmt1Ctrl = TextEditingController(text: '0');
  final TextEditingController _crAmt2Ctrl = TextEditingController(text: '0');
  final TextEditingController _crAmt3Ctrl = TextEditingController(text: '0');
  final TextEditingController _crAmt4Ctrl = TextEditingController(text: '0');

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final db = await _dbHelper.database;
    int compId = DatabaseHelper.currentCompanyId;

    final compRows = await db.query('company', where: 'id = ?', whereArgs: [compId], limit: 1);
    _company = compRows.isNotEmpty ? compRows.first : null;
    _coa = await db.query('chart_of_accounts', where: 'company_id = ?', whereArgs: [compId], orderBy: 'account_id ASC');
    _entries = await db.query('journal_entries', where: 'company_id = ?', whereArgs: [compId], orderBy: 'id DESC');
    setState(() {});
  }

    Future<void> _postJournal() async {
    if (_refCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('እባክዎ Reference / Voucher No ያስገቡ!')),
      );
      return;
    }

    double d1 = double.tryParse(_drAmt1Ctrl.text) ?? 0.0;
    double d2 = double.tryParse(_drAmt2Ctrl.text) ?? 0.0;
    double d3 = double.tryParse(_drAmt3Ctrl.text) ?? 0.0;
    double c1 = double.tryParse(_crAmt1Ctrl.text) ?? 0.0;
    double c2 = double.tryParse(_crAmt2Ctrl.text) ?? 0.0;
    double c3 = double.tryParse(_crAmt3Ctrl.text) ?? 0.0;
    double c4 = double.tryParse(_crAmt4Ctrl.text) ?? 0.0;

    double totalDr = d1 + d2 + d3;
    double totalCr = c1 + c2 + c3 + c4;

    if (totalDr <= 0 && totalCr <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('እባክዎ ቢያንስ አንድ Debit እና Credit መጠን ያስገቡ!')),
      );
      return;
    }

    if ((totalDr - totalCr).abs() > 0.01) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Out of Balance! Total Debit (${totalDr.toStringAsFixed(2)}) != Total Credit (${totalCr.toStringAsFixed(2)})'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    String dateStr = '${_entryDate.year}-${_entryDate.month.toString().padLeft(2, '0')}-${_entryDate.day.toString().padLeft(2, '0')}';

    final db = await _dbHelper.database;
    int compId = DatabaseHelper.currentCompanyId;

    Future<void> insertLine(String? accStr, double dr, double cr) async {
      if (accStr == null || accStr.isEmpty || (dr == 0 && cr == 0)) return;
      final parts = accStr.split(' - ');
      await db.insert('journal_entries', {
        'company_id': compId,
        'date': dateStr,
        'ref_no': _refCtrl.text.trim(),
        'source_doc': _sourceDocType,
        'account_id': parts.first.trim(),
        'account_name': parts.length > 1 ? parts[1].trim() : accStr,
        'description': _descCtrl.text.trim(),
        'debit': dr,
        'credit': cr,
      });
    }

    await insertLine(_drAcc1, d1, 0);
    await insertLine(_drAcc2, d2, 0);
    await insertLine(_drAcc3, d3, 0);
    await insertLine(_crAcc1, 0, c1);
    await insertLine(_crAcc2, 0, c2);
    await insertLine(_crAcc3, 0, c3);
    await insertLine(_crAcc4, 0, c4);

    _refCtrl.clear();
    _descCtrl.clear();
    _drAmt1Ctrl.text = '0';
    _drAmt2Ctrl.text = '0';
    _drAmt3Ctrl.text = '0';
    _crAmt1Ctrl.text = '0';
    _crAmt2Ctrl.text = '0';
    _crAmt3Ctrl.text = '0';
    _crAmt4Ctrl.text = '0';
    await _loadData();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('General Journal (Dr/Cr) በትክክል ተመዝግቧል!'), backgroundColor: Colors.green),
      );
    }
  }
  Widget _accountRow({
    required String label,
    required String? selectedValue,
    required TextEditingController amtCtrl,
    required ValueChanged<String?> onChanged,
  }) {
    final coaItems = _coa.map((a) => '${a['account_id']} - ${a['account_name']}').toList();

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: DropdownButtonFormField<String>(
              value: coaItems.contains(selectedValue) ? selectedValue : null,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: label,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              items: [
                const DropdownMenuItem<String>(value: null, child: Text('-- Select COA Account --', style: TextStyle(fontSize: 11.5, color: Colors.grey))),
                ...coaItems.map((str) => DropdownMenuItem(value: str, child: Text(str, style: const TextStyle(fontSize: 11.5)))),
              ],
              onChanged: onChanged,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: TextField(
              controller: amtCtrl,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Amount',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    String dateStr = '${_entryDate.year}-${_entryDate.month.toString().padLeft(2, '0')}-${_entryDate.day.toString().padLeft(2, '0')}';

    double totalDr = (double.tryParse(_drAmt1Ctrl.text) ?? 0) +
        (double.tryParse(_drAmt2Ctrl.text) ?? 0) +
        (double.tryParse(_drAmt3Ctrl.text) ?? 0);
    double totalCr = (double.tryParse(_crAmt1Ctrl.text) ?? 0) +
        (double.tryParse(_crAmt2Ctrl.text) ?? 0) +
        (double.tryParse(_crAmt3Ctrl.text) ?? 0) +
        (double.tryParse(_crAmt4Ctrl.text) ?? 0);

    return Scaffold(
      appBar: AppBar(
        title: const Text('General Journal Entry (7 Accounts)'),
        backgroundColor: Colors.teal.shade900,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.print),
            tooltip: 'Print General Journal',
            onPressed: () {
              ExportService.exportAndPrintPdf(
                company: _company,
                reportTitle: 'GENERAL JOURNAL REGISTER (DOUBLE-ENTRY)',
                periodLabel: 'As of $dateStr',
                lines: _entries
                    .map((e) => ReportExportLine(
                          label: '${e['date']} | Ref:${e['ref_no']} [${e['source_doc']}] ${e['account_id']} - ${e['account_name']}',
                          amount: ((e['debit'] as num?)?.toDouble() ?? 0) > 0
                              ? (e['debit'] as num).toDouble()
                              : -(e['credit'] as num).toDouble(),
                        ))
                    .toList(),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.table_view),
            tooltip: 'Export Excel',
            onPressed: () {
              ExportService.exportToExcel(
                company: _company,
                reportTitle: 'GENERAL JOURNAL REGISTER (DOUBLE-ENTRY)',
                periodLabel: 'As of $dateStr',
                lines: _entries
                    .map((e) => ReportExportLine(
                          label: '${e['date']} | Ref:${e['ref_no']} | ${e['source_doc']} | ${e['account_id']} - ${e['account_name']} | Dr:${e['debit']} Cr:${e['credit']}',
                          amount: ((e['debit'] as num?)?.toDouble() ?? 0) > 0
                              ? (e['debit'] as num).toDouble()
                              : -(e['credit'] as num).toDouble(),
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
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text('Entry Date: $dateStr', style: const TextStyle(fontWeight: FontWeight.bold))),
                        TextButton.icon(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _entryDate,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2035),
                            );
                            if (picked != null) setState(() => _entryDate = picked);
                          },
                          icon: const Icon(Icons.calendar_today, size: 16),
                          label: const Text('Pick Date'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: _sourceDocType,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Source Document Type (የሰነድ አይነት) *',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: _sourceDocuments.map((s) => DropdownMenuItem(value: s, child: Text(s, style: const TextStyle(fontSize: 13)))).toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _sourceDocType = v);
                      },
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _refCtrl,
                            decoration: const InputDecoration(labelText: 'Voucher / Reference No *', border: OutlineInputBorder(), isDense: true),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: _descCtrl,
                            decoration: const InputDecoration(labelText: 'Memo / Narration', border: OutlineInputBorder(), isDense: true),
                          ),
                        ),
                      ],
                    ),

                                        const Divider(height: 22),
                    const Text(
                      '7 ACCOUNTS LINKED TO COA (3 DEBITS + 4 CREDITS)',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF004D40)),
                    ),
                    const SizedBox(height: 8),
                    _accountRow(label: '1. Debit Account (Dr)', selectedValue: _drAcc1, amtCtrl: _drAmt1Ctrl, onChanged: (v) => setState(() => _drAcc1 = v)),
                    _accountRow(label: '2. Debit Account (Dr)', selectedValue: _drAcc2, amtCtrl: _drAmt2Ctrl, onChanged: (v) => setState(() => _drAcc2 = v)),
                    _accountRow(label: '3. Debit Account (Dr)', selectedValue: _drAcc3, amtCtrl: _drAmt3Ctrl, onChanged: (v) => setState(() => _drAcc3 = v)),
                    const Divider(),
                    _accountRow(label: '4. Credit Account (Cr)', selectedValue: _crAcc1, amtCtrl: _crAmt1Ctrl, onChanged: (v) => setState(() => _crAcc1 = v)),
                    _accountRow(label: '5. Credit Account (Cr)', selectedValue: _crAcc2, amtCtrl: _crAmt2Ctrl, onChanged: (v) => setState(() => _crAcc2 = v)),
                    _accountRow(label: '6. Credit Account (Cr)', selectedValue: _crAcc3, amtCtrl: _crAmt3Ctrl, onChanged: (v) => setState(() => _crAcc3 = v)),
                    _accountRow(label: '7. Credit Account (Cr)', selectedValue: _crAcc4, amtCtrl: _crAmt4Ctrl, onChanged: (v) => setState(() => _crAcc4 = v)),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: (totalDr - totalCr).abs() < 0.01 ? Colors.green.shade50 : Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: (totalDr - totalCr).abs() < 0.01 ? Colors.green : Colors.red,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Total Debit: ${totalDr.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                          Text('Total Credit: ${totalCr.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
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
                        onPressed: _postJournal,
                        icon: const Icon(Icons.check_circle),
                        label: const Text('Post Balanced General Journal Entry'),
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
                      'Posted General Journal Lines (All Modules)',
                      style: TextStyle(fontWeight: FontWeight.bold, color: Colors.teal),
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowColor: MaterialStateProperty.all(Colors.teal.shade50),
                        columnSpacing: 16,
                        columns: const [
                          DataColumn(label: Text('Date')),
                          DataColumn(label: Text('Ref No')),
                          DataColumn(label: Text('Source Doc')),
                          DataColumn(label: Text('Account')),
                          DataColumn(label: Text('Debit'), numeric: true),
                          DataColumn(label: Text('Credit'), numeric: true),
                        ],
                        rows: _entries.map((e) {
                          double dr = (e['debit'] as num?)?.toDouble() ?? 0.0;
                          double cr = (e['credit'] as num?)?.toDouble() ?? 0.0;
                          return DataRow(cells: [
                            DataCell(Text('${e['date'] ?? ''}')),
                            DataCell(Text('${e['ref_no'] ?? ''}')),
                            DataCell(Text('${e['source_doc'] ?? ''}')),
                            DataCell(Text('${e['account_id'] ?? ''} - ${e['account_name'] ?? ''}')),
                            DataCell(Text(dr > 0 ? dr.toStringAsFixed(2) : '-')),
                            DataCell(Text(cr > 0 ? cr.toStringAsFixed(2) : '-')),
                          ]);
                        }).toList(),
                      ),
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


            
  
