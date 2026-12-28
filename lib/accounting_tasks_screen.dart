import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'database_helper.dart';

class _JournalGridRow {
  TextEditingController dateCtrl;
  String? accountId;
  String accountName;
  TextEditingController drCtrl;
  TextEditingController crCtrl;

  _JournalGridRow({
    required String defaultDate,
    this.accountId,
    this.accountName = '',
    double dr = 0.0,
    double cr = 0.0,
  })  : dateCtrl = TextEditingController(text: defaultDate),
        drCtrl = TextEditingController(text: dr > 0 ? dr.toStringAsFixed(2) : ''),
        crCtrl = TextEditingController(text: cr > 0 ? cr.toStringAsFixed(2) : '');

  void dispose() {
    dateCtrl.dispose();
    drCtrl.dispose();
    crCtrl.dispose();
  }
}

class AccountingTasksScreen extends StatefulWidget {
  final int initialTabIndex;
  const AccountingTasksScreen({super.key, this.initialTabIndex = 0});

  @override
  State<AccountingTasksScreen> createState() => _AccountingTasksScreenState();
}

class _AccountingTasksScreenState extends State<AccountingTasksScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final DatabaseHelper dbHelper = DatabaseHelper.instance;
  final NumberFormat fmt = NumberFormat('#,##0.00');

  List<Map<String, dynamic>> accounts = [];
  List<Map<String, dynamic>> recentJournals = [];
  Map<String, dynamic>? companyProfile;

  // General Journal & Adjusting Entry Controllers
  final refNoCtrl = TextEditingController();
  final memoCtrl = TextEditingController();
  String entryVoucherType = 'General'; // 'General' or 'AdjustingEntry'
  final List<_JournalGridRow> journalLines = [];

  // Bank Reconciliation Controllers
  String? selectedBankAccId;
  final bankNameCtrl = TextEditingController();
  final stmtDateCtrl = TextEditingController(text: DateFormat('yyyy-MM-dd').format(DateTime.now()));
  final stmtBalCtrl = TextEditingController(text: '0');
  final bookBalCtrl = TextEditingController(text: '0');
  final depTransitCtrl = TextEditingController(text: '0');
  final outChecksCtrl = TextEditingController(text: '0');
  final bankErrAddCtrl = TextEditingController(text: '0');
  final bankErrDedCtrl = TextEditingController(text: '0');
  final interestCtrl = TextEditingController(text: '0');
  final nsfCtrl = TextEditingController(text: '0');
  final srvChargeCtrl = TextEditingController(text: '0');
  final compErrCtrl = TextEditingController(text: '0');

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
    );
    refNoCtrl.text = 'JV-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    journalLines.add(_JournalGridRow(defaultDate: today));
    journalLines.add(_JournalGridRow(defaultDate: today));
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    refNoCtrl.dispose();
    memoCtrl.dispose();
    for (final line in journalLines) {
      line.dispose();
    }
    bankNameCtrl.dispose();
    stmtDateCtrl.dispose();
    stmtBalCtrl.dispose();
    bookBalCtrl.dispose();
    depTransitCtrl.dispose();
    outChecksCtrl.dispose();
    bankErrAddCtrl.dispose();
    bankErrDedCtrl.dispose();
    interestCtrl.dispose();
    nsfCtrl.dispose();
    srvChargeCtrl.dispose();
    compErrCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final db = await dbHelper.database;
    final compId = await dbHelper.getActiveCompanyId();
    final comp = await dbHelper.getCompanyProfile();
    final coa = await dbHelper.getChartOfAccounts();
    final jList = await db.query(
      'journal_entries',
      where: 'company_id = ?',
      whereArgs: [compId],
      orderBy: 'id DESC',
      limit: 30,
    );

    if (!mounted) return;
    setState(() {
      companyProfile = comp;
      accounts = coa;
      recentJournals = jList;
    });
  }

  void _addNewRowIfLast(int index) {
    if (index == journalLines.length - 1) {
      final lastDate = journalLines.last.dateCtrl.text.trim().isNotEmpty
          ? journalLines.last.dateCtrl.text.trim()
          : DateFormat('yyyy-MM-dd').format(DateTime.now());
      setState(() {
        journalLines.add(_JournalGridRow(defaultDate: lastDate));
      });
    }
  }

  double get _totalDebit => journalLines.fold(0.0, (s, r) => s + (double.tryParse(r.drCtrl.text) ?? 0.0));
  double get _totalCredit => journalLines.fold(0.0, (s, r) => s + (double.tryParse(r.crCtrl.text) ?? 0.0));

  Future<void> _pickRowDate(TextEditingController ctrl) async {
    final initial = DateTime.tryParse(ctrl.text) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2050),
    );
    if (picked != null) {
      setState(() => ctrl.text = DateFormat('yyyy-MM-dd').format(picked));
    }
  }
    @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('General Journal & Bank Reconciliation'),
        actions: [
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            onPressed: () => _printJournalVoucherPdf(isExport: false),
            icon: const Icon(Icons.print, size: 18),
            label: const Text('Print / PDF'),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.amber),
            onPressed: () => _printJournalVoucherPdf(isExport: true),
            icon: const Icon(Icons.ios_share, size: 18),
            label: const Text('Export'),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.amber,
          tabs: const [
            Tab(icon: Icon(Icons.edit_note), text: 'General & Adjusting Journal'),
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

  // ===========================================================================
  // TAB 1: 5-COLUMN AUTO-EXPANDING GENERAL & ADJUSTING JOURNAL ENTRY
  // ===========================================================================
  Widget _buildGeneralJournalTab() {
    final totalDr = _totalDebit;
    final totalCr = _totalCredit;
    final diff = (totalDr - totalCr).abs();
    final isBalanced = totalDr > 0 && diff < 0.01;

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
                    'General Journal / Adjusting Entry (5-Column Auto-Expanding Grid)',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF17365D)),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: refNoCtrl,
                          decoration: const InputDecoration(labelText: 'Voucher / Reference No.', border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: entryVoucherType,
                          decoration: const InputDecoration(labelText: 'Voucher Classification', border: OutlineInputBorder()),
                          items: const [
                            DropdownMenuItem<String>(value: 'General', child: Text('Journal Voucher (General)')),
                            DropdownMenuItem<String>(value: 'AdjustingEntry', child: Text('Adjusting Voucher (Adjusting Entry)')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => entryVoucherType = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: memoCtrl,
                    decoration: const InputDecoration(labelText: 'Journal Description / Narration', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 14),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(const Color(0xFFE9EEF5)),
                      columnSpacing: 12,
                      columns: const [
                        DataColumn(label: Text('Date (Calendar)')),
                        DataColumn(label: Text('Acc ID')),
                        DataColumn(label: Text('Account')),
                        DataColumn(label: Text('Dr Balance'), numeric: true),
                        DataColumn(label: Text('Cr Balance'), numeric: true),
                        DataColumn(label: Text('')),
                      ],
                      rows: List.generate(journalLines.length, (idx) {
                        final row = journalLines[idx];
                        return DataRow(
                          cells: [
                            // 1. Date (Calendar Bracket)
                            DataCell(
                              SizedBox(
                                width: 128,
                                child: TextField(
                                  controller: row.dateCtrl,
                                  readOnly: true,
                                  onTap: () => _pickRowDate(row.dateCtrl),
                                  decoration: const InputDecoration(
                                    isDense: true,
                                    border: OutlineInputBorder(),
                                    suffixIcon: Icon(Icons.calendar_month, size: 16),
                                  ),
                                ),
                              ),
                            ),
                            // 2. Acc ID (Linked with Chart of Accounts)
                            DataCell(
                              SizedBox(
                                width: 110,
                                child: DropdownButtonFormField<String>(
                                  value: accounts.any((a) => a['account_id'].toString() == row.accountId) ? row.accountId : null,
                                  isExpanded: true,
                                  decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                                  hint: const Text('ID', style: TextStyle(fontSize: 12)),
                                  items: accounts.map((a) {
                                    final id = a['account_id'].toString();
                                    return DropdownMenuItem<String>(value: id, child: Text(id, style: const TextStyle(fontSize: 12)));
                                  }).toList(),
                                  onChanged: (val) {
                                    if (val == null) return;
                                    final matched = accounts.firstWhere((a) => a['account_id'].toString() == val);
                                    setState(() {
                                      row.accountId = val;
                                      row.accountName = matched['account_name'].toString();
                                    });
                                    _addNewRowIfLast(idx);
                                  },
                                ),
                              ),
                            ),
                            // 3. Account Name (Linked with Chart of Accounts)
                            DataCell(
                              SizedBox(
                                width: 210,
                                child: DropdownButtonFormField<String>(
                                  value: accounts.any((a) => a['account_id'].toString() == row.accountId) ? row.accountId : null,
                                  isExpanded: true,
                                  decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                                  hint: const Text('Select Account', style: TextStyle(fontSize: 12)),
                                  items: accounts.map((a) {
                                    final id = a['account_id'].toString();
                                    return DropdownMenuItem<String>(
                                      value: id,
                                      child: Text(a['account_name'].toString(), overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                                    );
                                  }).toList(),
                                  onChanged: (val) {
                                    if (val == null) return;
                                    final matched = accounts.firstWhere((a) => a['account_id'].toString() == val);
                                    setState(() {
                                      row.accountId = val;
                                      row.accountName = matched['account_name'].toString();
                                    });
                                    _addNewRowIfLast(idx);
                                  },
                                ),
                              ),
                            ),
                            // 4. Dr Balance
                            DataCell(
                              SizedBox(
                                width: 115,
                                child: TextField(
                                  controller: row.drCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  onChanged: (_) => setState(() {}),
                                  onSubmitted: (_) => _addNewRowIfLast(idx),
                                  decoration: const InputDecoration(isDense: true, border: OutlineInputBorder(), hintText: '0.00'),
                                ),
                              ),
                                                          ),
                            // 5. Cr Balance
                            DataCell(
                              SizedBox(
                                width: 115,
                                child: TextField(
                                  controller: row.crCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  onChanged: (_) => setState(() {}),
                                  onSubmitted: (_) => _addNewRowIfLast(idx),
                                  decoration: const InputDecoration(isDense: true, border: OutlineInputBorder(), hintText: '0.00'),
                                ),
                              ),
                            ),
                            DataCell(
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline, color: Colors.red, size: 18),
                                onPressed: journalLines.length <= 2
                                    ? null
                                    : () => setState(() {
                                          journalLines[idx].dispose();
                                          journalLines.removeAt(idx);
                                        }),
                              ),
                            ),
                          ],
                        );
                      }),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _addNewRowIfLast(journalLines.length - 1),
                        icon: const Icon(Icons.add),
                        label: const Text('Add Row (Enter)'),
                      ),
                      Text(
                        'Total Dr: ${fmt.format(totalDr)}  |  Total Cr: ${fmt.format(totalCr)}  |  Diff: ${fmt.format(diff)}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: isBalanced ? Colors.green.shade800 : Colors.red.shade800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF17365D), foregroundColor: Colors.white),
                      onPressed: isBalanced ? _postGeneralJournalToLedger : null,
                      icon: const Icon(Icons.check_circle),
                      label: const Text('POST TO GENERAL LEDGER'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Recent General Ledger Entries', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 8),
          ...recentJournals.map((j) {
            final dr = (j['debit'] as num?)?.toDouble() ?? 0.0;
            final cr = (j['credit'] as num?)?.toDouble() ?? 0.0;
            return Card(
              child: ListTile(
                title: Text('${j['account_id']} - ${j['account_name']} (${j['reference_no'] ?? ''})', style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('${j['date']} | ${j['description']}'),
                trailing: Text(
                  dr > 0 ? 'Dr: ${fmt.format(dr)}' : 'Cr: ${fmt.format(cr)}',
                  style: TextStyle(fontWeight: FontWeight.bold, color: dr > 0 ? Colors.indigo : Colors.teal),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Future<void> _postGeneralJournalToLedger() async {
    final desc = memoCtrl.text.trim().isEmpty
        ? (entryVoucherType == 'AdjustingEntry' ? 'Adjusting Journal Entry' : 'General Journal Entry')
        : memoCtrl.text.trim();

    for (final line in journalLines) {
      final dr = double.tryParse(line.drCtrl.text) ?? 0.0;
      final cr = double.tryParse(line.crCtrl.text) ?? 0.0;
      if ((line.accountId ?? '').isEmpty || (dr <= 0 && cr <= 0)) continue;

      await dbHelper.postJournalLine(
        date: line.dateCtrl.text.trim(),
        referenceNo: refNoCtrl.text.trim(),
        accountId: line.accountId!,
        accountName: line.accountName,
        description: desc,
        debit: dr,
        credit: cr,
        sourceType: entryVoucherType,
      );
    }

    await _printJournalVoucherPdf(isExport: false);

    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    for (final l in journalLines) {
      l.dispose();
    }
    journalLines.clear();
    journalLines.add(_JournalGridRow(defaultDate: today));
    journalLines.add(_JournalGridRow(defaultDate: today));
    refNoCtrl.text = 'JV-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    memoCtrl.clear();

    await _loadData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Journal Entry Posted to General Ledger!')),
    );
  }
    // ===========================================================================
  // TAB 2: BANK RECONCILIATION
  // ===========================================================================
  Widget _buildBankReconciliationTab() {
    final bankAccounts = accounts.where((a) => a['type'] == 'Cash').toList();
    final bankDropdownSource = bankAccounts.isNotEmpty ? bankAccounts : accounts;

    final stmtBal = double.tryParse(stmtBalCtrl.text) ?? 0.0;
    final depTransit = double.tryParse(depTransitCtrl.text) ?? 0.0;
    final outChecks = double.tryParse(outChecksCtrl.text) ?? 0.0;
    final bErrAdd = double.tryParse(bankErrAddCtrl.text) ?? 0.0;
    final bErrDed = double.tryParse(bankErrDedCtrl.text) ?? 0.0;
    final adjBank = stmtBal + depTransit + bErrAdd - outChecks - bErrDed;

    final bookBal = double.tryParse(bookBalCtrl.text) ?? 0.0;
    final interest = double.tryParse(interestCtrl.text) ?? 0.0;
    final nsf = double.tryParse(nsfCtrl.text) ?? 0.0;
    final srvCharge = double.tryParse(srvChargeCtrl.text) ?? 0.0;
    final cErr = double.tryParse(compErrCtrl.text) ?? 0.0;
    final adjBook = bookBal + interest + cErr - nsf - srvCharge;
    final diff = (adjBank - adjBook).abs();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Monthly Bank Statement Reconciliation',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF17365D)),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<String>(
                      value: bankDropdownSource.any((a) => a['account_id'].toString() == selectedBankAccId) ? selectedBankAccId : null,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Select Bank Cash Account', border: OutlineInputBorder()),
                      items: bankDropdownSource.map((a) {
                        final id = a['account_id'].toString();
                        return DropdownMenuItem<String>(
                          value: id,
                          child: Text('$id - ${a['account_name']}', overflow: TextOverflow.ellipsis),
                        );
                      }).toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        final matched = accounts.firstWhere((a) => a['account_id'].toString() == v);
                        setState(() {
                          selectedBankAccId = v;
                          bankNameCtrl.text = matched['account_name'].toString();
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: stmtDateCtrl,
                      readOnly: true,
                      onTap: () => _pickRowDate(stmtDateCtrl),
                      decoration: const InputDecoration(
                        labelText: 'Statement Date',
                        border: OutlineInputBorder(),
                        suffixIcon: Icon(Icons.calendar_month),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: stmtBalCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: 'Bank Statement Balance', border: OutlineInputBorder()),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: bookBalCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: 'Company Book Balance', border: OutlineInputBorder()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: depTransitCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: 'Add: Deposits in Transit', border: OutlineInputBorder()),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: interestCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: 'Add: Bank Interest Earned', border: OutlineInputBorder()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: outChecksCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: 'Less: Outstanding Checks', border: OutlineInputBorder()),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: nsfCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: 'Less: NSF / Bounced Checks', border: OutlineInputBorder()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: bankErrAddCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: 'Bank Error (+/-)', border: OutlineInputBorder()),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: srvChargeCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: 'Less: Bank Service Charge', border: OutlineInputBorder()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: compErrCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: 'Company Book Error Adjustment (+/-)', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(8)),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Adjusted Bank Balance:', style: TextStyle(fontWeight: FontWeight.bold)),
                        Text('${fmt.format(adjBank)} ETB', style: const TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Adjusted Book Balance:', style: TextStyle(fontWeight: FontWeight.bold)),
                        Text('${fmt.format(adjBook)} ETB', style: const TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Reconciliation Difference:', style: TextStyle(fontWeight: FontWeight.bold)),
                        Text(
                          '${fmt.format(diff)} ETB',
                          style: TextStyle(fontWeight: FontWeight.bold, color: diff < 0.01 ? Colors.green.shade800 : Colors.red.shade800),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
                            SizedBox(
                height: 46,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF17365D), foregroundColor: Colors.white),
                  onPressed: () async {
                    if ((selectedBankAccId ?? '').isEmpty) return;
                    final db = await dbHelper.database;
                    final compId = await dbHelper.getActiveCompanyId();
                    await db.insert('bank_reconciliations', {
                      'company_id': compId,
                      'bank_account_id': selectedBankAccId!,
                      'bank_name': bankNameCtrl.text.trim(),
                      'statement_date': stmtDateCtrl.text.trim(),
                      'statement_balance': stmtBal,
                      'book_balance': bookBal,
                      'deposits_in_transit': depTransit,
                      'outstanding_checks': outChecks,
                      'bank_error_add': bErrAdd,
                      'bank_error_deduct': bErrDed,
                      'interest_earned': interest,
                      'nsf_amount': nsf,
                      'service_charge': srvCharge,
                      'company_error_adjust': cErr,
                      'adjusted_bank_balance': adjBank,
                      'adjusted_book_balance': adjBook,
                      'difference': diff,
                    });
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Bank Reconciliation Saved!')),
                    );
                  },
                  icon: const Icon(Icons.save),
                  label: const Text('SAVE BANK RECONCILIATION'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // DUAL-SIGN-OFF JOURNAL & ADJUSTING VOUCHER PDF PRINT & EXPORT
  // ===========================================================================
  Future<void> _printJournalVoucherPdf({required bool isExport}) async {
    final pdf = pw.Document();
    final compName = companyProfile?['name']?.toString() ?? 'COMPANY NAME';
    final compTin = companyProfile?['tin']?.toString() ?? '-';
    final compVat = companyProfile?['vat_number']?.toString() ?? '-';
    final voucherTitle = entryVoucherType == 'AdjustingEntry' ? 'ADJUSTING VOUCHER' : 'JOURNAL VOUCHER';

    final rows = <List<String>>[];
    for (final line in journalLines) {
      final dr = double.tryParse(line.drCtrl.text) ?? 0.0;
      final cr = double.tryParse(line.crCtrl.text) ?? 0.0;
      if ((line.accountId ?? '').isEmpty && dr == 0 && cr == 0) continue;
      rows.add([
        line.dateCtrl.text.trim(),
        line.accountId ?? '',
        line.accountName,
        dr > 0 ? fmt.format(dr) : '-',
        cr > 0 ? fmt.format(cr) : '-',
      ]);
    }
    rows.add(['', '', 'TOTAL', fmt.format(_totalDebit), fmt.format(_totalCredit)]);

    final qrPayload =
        'TIN:$compTin|TYPE:$voucherTitle|REF:${refNoCtrl.text}|DR:${_totalDebit.toStringAsFixed(2)}|CR:${_totalCredit.toStringAsFixed(2)}';

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(compName.toUpperCase(), style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
                      pw.Text('TIN: $compTin  |  VAT Reg. No: $compVat', style: const pw.TextStyle(fontSize: 10)),
                      pw.SizedBox(height: 8),
                      pw.Text(voucherTitle, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
                      pw.Text('Voucher No: ${refNoCtrl.text} | Narration: ${memoCtrl.text}', style: const pw.TextStyle(fontSize: 10)),
                    ],
                  ),
                ),
                pw.BarcodeWidget(barcode: pw.Barcode.qrCode(), data: qrPayload, width: 70, height: 70),
              ],
            ),
            pw.Divider(thickness: 1.2),
            pw.SizedBox(height: 10),
            pw.TableHelper.fromTextArray(
              headers: ['Date', 'Acc ID', 'Account', 'Dr Balance', 'Cr Balance'],
              data: rows,
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10, color: PdfColors.white),
              headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF17365D)),
              cellStyle: const pw.TextStyle(fontSize: 10),
            ),
            pw.Spacer(),
            pw.Divider(),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('Prepared By: ______________________', style: const pw.TextStyle(fontSize: 10)),
                    pw.SizedBox(height: 4),
                    pw.Text('Signature: ________________________', style: const pw.TextStyle(fontSize: 10)),
                    pw.SizedBox(height: 4),
                    pw.Text('Date: ____________________________', style: const pw.TextStyle(fontSize: 10)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('Authorized By: ____________________', style: const pw.TextStyle(fontSize: 10)),
                    pw.SizedBox(height: 4),
                    pw.Text('Signature: ________________________', style: const pw.TextStyle(fontSize: 10)),
                    pw.SizedBox(height: 4),
                    pw.Text('Date: ____________________________', style: const pw.TextStyle(fontSize: 10)),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );

    final Uint8List bytes = await pdf.save();
    final docsDir = await getApplicationDocumentsDirectory();
    final safeRef = refNoCtrl.text.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final filePath = p.join(docsDir.path, '${safeRef}_${DateTime.now().millisecondsSinceEpoch}.pdf');
    final file = File(filePath);
    await file.writeAsBytes(bytes, flush: true);

    if (isExport || (!kIsWeb && Platform.isWindows)) {
      if (!kIsWeb && Platform.isWindows) {
        await Process.run('cmd', ['/c', 'start', '', filePath]);
      } else {
        await Printing.sharePdf(bytes: bytes, filename: '$safeRef.pdf');
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Voucher exported to: $filePath')));
    } else {
      await Printing.layoutPdf(onLayout: (_) async => bytes);
    }
  }
}
