import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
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

  List<Map<String, dynamic>> _docs = [];
  List<Map<String, dynamic>> _journals = [];
  List<Map<String, dynamic>> _accounts = [];
  Map<String, dynamic>? _company;

  final TextEditingController _searchCtrl = TextEditingController();
  String _selectedDateFilter = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadData();
  }

  Future<void> _loadData() async {
    final db = await _dbHelper.database;
    final comp = await db.query('company', limit: 1);
    final docsList = await db.query(
      'source_documents',
      orderBy: 'doc_date DESC, id DESC',
    );
    final jeList = await db.query(
      'journal_entries',
      orderBy: 'date DESC, id ASC',
    );
    final accList = await db.query(
      'chart_of_accounts',
      orderBy: 'account_id ASC',
    );

    setState(() {
      _company = comp.isNotEmpty ? comp.first : null;
      _docs = docsList;
      _journals = jeList;
      _accounts = accList;
    });
  }

  Future<void> _printSourceDocument(Map<String, dynamic> doc) async {
    final pdf = pw.Document();
    final compName = _company?['name']?.toString() ?? 'Company Name';

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context ctx) {
          return pw.Container(
            padding: const pw.EdgeInsets.all(24),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(width: 1.5),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Center(
                  child: pw.Text(
                    compName.toUpperCase(),
                    style: pw.TextStyle(
                        fontSize: 18, fontWeight: pw.FontWeight.bold),
                  ),
                ),
                pw.Center(
                  child: pw.Text(
                    doc['doc_type']?.toString().toUpperCase() ??
                        'SOURCE VOUCHER',
                    style: pw.TextStyle(
                        fontSize: 14, fontWeight: pw.FontWeight.bold),
                  ),
                ),
                pw.SizedBox(height: 12),
                pw.Divider(),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('FS / Voucher No: ${doc['fs_no'] ?? ''}'),
                    pw.Text('Date: ${doc['doc_date'] ?? ''}'),
                  ],
                ),
                pw.SizedBox(height: 6),
                pw.Text('Party / Name: ${doc['party_name'] ?? ''}'),
                if ((doc['party_tin']?.toString() ?? '').isNotEmpty)
                  pw.Text('Party TIN: ${doc['party_tin']}'),
                pw.Text('Payment Mode: ${doc['payment_method'] ?? ''}'),
                pw.SizedBox(height: 12),
                pw.TableHelper.fromTextArray(
                  headers: ['Description', 'Amount (ETB)'],
                  data: [
                    [
                      doc['description']?.toString() ?? 'Transaction',
                      (doc['base_amount'] as num).toStringAsFixed(2),
                    ],
                    if (((doc['vat_amount'] as num?) ?? 0) > 0)
                      [
                        'VAT (15%)',
                        (doc['vat_amount'] as num).toStringAsFixed(2),
                      ],
                    if (((doc['wht_amount'] as num?) ?? 0) > 0)
                      [
                        'Less: WHT / Tax Deducted',
                        '- ${(doc['wht_amount'] as num).toStringAsFixed(2)}',
                      ],
                    [
                      'Total Net Amount',
                      (doc['net_amount'] as num).toStringAsFixed(2),
                    ],
                    [
                      'Paid / Received Amount',
                      (doc['paid_amount'] as num).toStringAsFixed(2),
                    ],
                    [
                      'Remaining Balance Due',
                      (doc['balance_due'] as num).toStringAsFixed(2),
                    ],
                  ],
                ),
                pw.Spacer(),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Prepared By: _______________'),
                    pw.Text('Approved By: _______________'),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => pdf.save());
  }
    Future<void> _settleRemainingBalance(Map<String, dynamic> doc) async {
    final double due = (doc['balance_due'] as num?)?.toDouble() ?? 0.0;
    if (due <= 0) return;

    final payCtrl = TextEditingController(text: due.toStringAsFixed(2));
    final dateCtrl = TextEditingController(
        text: DateTime.now().toIso8601String().split('T').first);

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Settle Balance: ${doc['fs_no']}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Remaining Balance: ETB ${due.toStringAsFixed(2)}'),
            const SizedBox(height: 10),
            TextField(
              controller: dateCtrl,
              decoration: const InputDecoration(
                  labelText: 'Settlement Date', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: payCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                  labelText: 'Amount Paid / Received Now',
                  border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final amt = double.tryParse(payCtrl.text) ?? 0.0;
              if (amt <= 0) return;
              final db = await _dbHelper.database;
              final newPaid = ((doc['paid_amount'] as num).toDouble()) + amt;
              final newDue = (due - amt) < 0 ? 0.0 : (due - amt);
              final isSale = doc['doc_type'].toString().contains('Sales');
              final newRef =
                  'SET-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';

              await db.update(
                'source_documents',
                {'paid_amount': newPaid, 'balance_due': newDue},
                where: 'id = ?',
                whereArgs: [doc['id']],
              );

              await _dbHelper.saveSourceDocument(
                docDate: dateCtrl.text.trim(),
                docType: isSale
                    ? 'Cash Receipt Voucher (A/R Collection)'
                    : 'Payment Voucher (A/P Settlement)',
                fsNo: newRef,
                referenceNo: doc['fs_no']?.toString() ?? '',
                partyName: doc['party_name']?.toString() ?? '',
                partyTin: doc['party_tin']?.toString() ?? '',
                description: 'Balance Settlement for ${doc['fs_no']}',
                hasVat: false,
                baseAmount: amt,
                vatAmount: 0,
                whtAmount: 0,
                netAmount: amt,
                paidAmount: amt,
                balanceDue: newDue,
                paymentMethod: 'Cash / Bank',
              );

              if (isSale) {
                await _dbHelper.postJournalLine(
                  date: dateCtrl.text.trim(),
                  referenceNo: newRef,
                  fsNo: doc['fs_no']?.toString() ?? '',
                  accountId: '1000',
                  accountName: 'Cash on Hand',
                  description: 'A/R Collection - ${doc['fs_no']}',
                  debit: amt,
                  credit: 0,
                  sourceType: 'Receipt',
                );
                await _dbHelper.postJournalLine(
                  date: dateCtrl.text.trim(),
                  referenceNo: newRef,
                  fsNo: doc['fs_no']?.toString() ?? '',
                  accountId: '1100',
                  accountName: 'Accounts Receivable',
                  description: 'A/R Cleared - ${doc['fs_no']}',
                  debit: 0,
                  credit: amt,
                  sourceType: 'Receipt',
                );
              } else {
                await _dbHelper.postJournalLine(
                  date: dateCtrl.text.trim(),
                  referenceNo: newRef,
                  fsNo: doc['fs_no']?.toString() ?? '',
                  accountId: '2000',
                  accountName: 'Accounts Payable',
                  description: 'A/P Paid - ${doc['fs_no']}',
                  debit: amt,
                  credit: 0,
                  sourceType: 'Payment',
                );
                await _dbHelper.postJournalLine(
                  date: dateCtrl.text.trim(),
                  referenceNo: newRef,
                  fsNo: doc['fs_no']?.toString() ?? '',
                  accountId: '1000',
                  accountName: 'Cash on Hand',
                  description: 'Cash Paid for A/P - ${doc['fs_no']}',
                  debit: 0,
                  credit: amt,
                  sourceType: 'Payment',
                );
              }

              await _loadData();
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Post Settlement'),
          ),
        ],
      ),
    );
    }
    void _showManualJournalDialog() {
    final dateCtrl = TextEditingController(
        text: DateTime.now().toIso8601String().split('T').first);
    final refCtrl = TextEditingController(
        text: 'JV-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}');
    final descCtrl = TextEditingController();
    final amtCtrl = TextEditingController();

    String debitAcc =
        _accounts.isNotEmpty ? _accounts.first['account_id'].toString() : '1000';
    String creditAcc =
        _accounts.length > 1 ? _accounts[1]['account_id'].toString() : '3000';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('New General Journal Entry'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: dateCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Date (YYYY-MM-DD)',
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: refCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Journal / FS No.',
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: debitAcc,
                  decoration: const InputDecoration(
                      labelText: 'Debit Account', border: OutlineInputBorder()),
                  items: _accounts
                      .map((a) => DropdownMenuItem(
                            value: a['account_id'].toString(),
                            child:
                                Text('${a['account_id']} - ${a['account_name']}'),
                          ))
                      .toList(),
                  onChanged: (v) => setS(() => debitAcc = v!),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: creditAcc,
                  decoration: const InputDecoration(
                      labelText: 'Credit Account',
                      border: OutlineInputBorder()),
                  items: _accounts
                      .map((a) => DropdownMenuItem(
                            value: a['account_id'].toString(),
                            child:
                                Text('${a['account_id']} - ${a['account_name']}'),
                          ))
                      .toList(),
                  onChanged: (v) => setS(() => creditAcc = v!),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: amtCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Amount (ETB)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Narration / Description',
                      border: OutlineInputBorder()),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                final amt = double.tryParse(amtCtrl.text) ?? 0.0;
                if (amt <= 0) return;

                final dObj = _accounts
                    .firstWhere((a) => a['account_id'].toString() == debitAcc);
                final cObj = _accounts
                    .firstWhere((a) => a['account_id'].toString() == creditAcc);
                final dateStr = dateCtrl.text.trim();
                final refStr = refCtrl.text.trim();
                final descStr = descCtrl.text.trim().isEmpty
                    ? 'Manual Journal Entry'
                    : descCtrl.text.trim();

                await _dbHelper.postJournalLine(
                  date: dateStr,
                  referenceNo: refStr,
                  fsNo: refStr,
                  accountId: debitAcc,
                  accountName: dObj['account_name'].toString(),
                  description: descStr,
                  debit: amt,
                  credit: 0,
                  sourceType: 'Journal',
                );
                await _dbHelper.postJournalLine(
                  date: dateStr,
                  referenceNo: refStr,
                  fsNo: refStr,
                  accountId: creditAcc,
                  accountName: cObj['account_name'].toString(),
                  description: descStr,
                  debit: 0,
                  credit: amt,
                  sourceType: 'Journal',
                );
                await _dbHelper.saveSourceDocument(
                  docDate: dateStr,
                  docType: 'General Journal Voucher',
                  fsNo: refStr,
                  referenceNo: refStr,
                  partyName: 'Internal Journal',
                  partyTin: '',
                  description: descStr,
                  hasVat: false,
                  baseAmount: amt,
                  vatAmount: 0,
                  whtAmount: 0,
                  netAmount: amt,
                  paidAmount: amt,
                  balanceDue: 0,
                  paymentMethod: 'Journal',
                );

                await _loadData();
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Post Journal'),
            ),
          ],
        ),
      ),
    );
    }
    @override
  Widget build(BuildContext context) {
    final query = _searchCtrl.text.trim().toLowerCase();
    final filteredDocs = _docs.where((d) {
      final matchText = query.isEmpty ||
          (d['fs_no']?.toString().toLowerCase().contains(query) ?? false) ||
          (d['party_name']?.toString().toLowerCase().contains(query) ?? false) ||
          (d['doc_type']?.toString().toLowerCase().contains(query) ?? false);
      final matchDate = _selectedDateFilter.isEmpty ||
          (d['doc_date']?.toString().startsWith(_selectedDateFilter) ?? false);
      return matchText && matchDate;
    }).toList();

    final Map<String, List<Map<String, dynamic>>> groupedByDate = {};
    for (var d in filteredDocs) {
      final dt = d['doc_date']?.toString() ?? 'Unknown Date';
      groupedByDate.putIfAbsent(dt, () => []).add(d);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sources of Documents & Journal'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(text: 'Sources of Documents (10-Yr)'),
            Tab(text: 'Journal Entry Structure'),
            Tab(text: 'Bank Rec & Closing'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Search by FS No. / Party / Type',
                          prefixIcon: Icon(Icons.search),
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      icon: const Icon(Icons.calendar_month),
                      tooltip: 'Filter by Date',
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: DateTime.now(),
                          firstDate: DateTime(2015),
                          lastDate: DateTime(2040),
                        );
                        if (picked != null) {
                          setState(() {
                            _selectedDateFilter =
                                picked.toIso8601String().split('T').first;
                          });
                        }
                      },
                    ),
                    if (_selectedDateFilter.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.clear, color: Colors.red),
                        onPressed: () =>
                            setState(() => _selectedDateFilter = ''),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: groupedByDate.isEmpty
                    ? const Center(
                        child: Text('No source documents archived yet.'))
                    : ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        children: groupedByDate.entries.map((entry) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                    vertical: 6, horizontal: 10),
                                margin: const EdgeInsets.only(top: 8, bottom: 4),
                                color: Colors.indigo.shade100,
                                child: Text(
                                  'Date: ${entry.key} (${entry.value.length} Documents)',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                              ...entry.value.map((doc) {
                                final due = (doc['balance_due'] as num?)
                                        ?.toDouble() ??
                                    0.0;
                                return Card(
                                  child: ListTile(
                                    title: Text(
                                      '${doc['doc_type']} • FS: ${doc['fs_no']}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13),
                                    ),
                                    subtitle: Text(
                                      '${doc['party_name']} | Net: ETB ${(doc['net_amount'] as num).toStringAsFixed(2)}'
                                      '${due > 0 ? ' | Balance Due: ${due.toStringAsFixed(2)}' : ''}',
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (due > 0)
                                          TextButton(
                                            onPressed: () =>
                                                _settleRemainingBalance(doc),
                                            child: const Text('Settle'),
                                          ),
                                        IconButton(
                                          icon: const Icon(Icons.print,
                                              color: Color(0xFF006B3F)),
                                          tooltip: 'Print Voucher',
                                          onPressed: () =>
                                              _printSourceDocument(doc),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }),
                            ],
                          );
                        }).toList(),
                      ),
              ),
            ],
          ),
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(10),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _showManualJournalDialog,
                    icon: const Icon(Icons.add),
                    label: const Text('New General Journal Entry'),
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  itemCount: _journals.length,
                  itemBuilder: (ctx, i) {
                    final j = _journals[i];
                    final dr = (j['debit'] as num).toDouble();
                    final cr = (j['credit'] as num).toDouble();
                    return Card(
                      child: ListTile(
                        dense: true,
                        title: Text(
                          '${j['date']} | FS: ${j['fs_no']} | ${j['account_id']} - ${j['account_name']}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(j['description']?.toString() ?? ''),
                        trailing: Text(
                          dr > 0
                              ? 'Dr: ${dr.toStringAsFixed(2)}'
                              : 'Cr: ${cr.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: dr > 0 ? Colors.blue.shade800 : Colors.brown,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.account_balance,
                        color: Color(0xFF006B3F)),
                    title: const Text('Period-End / Year-End Closing',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: const Text(
                        'Transfer Net Profit/Loss to Retained Earnings (3100)'),
                    trailing: ElevatedButton(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Retained Earnings automatically updated in Financial Statements!',
                            ),
                          ),
                        );
                      },
                      child: const Text('Verify'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
