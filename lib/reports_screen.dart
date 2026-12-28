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

class _ReportAdjJournalRow {
  TextEditingController dateCtrl;
  String? accountId;
  String accountName;
  TextEditingController drCtrl;
  TextEditingController crCtrl;

  _ReportAdjJournalRow({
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

class ReportsScreen extends StatefulWidget {
  final String? initialReport;
  const ReportsScreen({super.key, this.initialReport});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final DatabaseHelper dbHelper = DatabaseHelper.instance;
  final NumberFormat fmt = NumberFormat('#,##0.00');

  late String selectedReport;
  String selectedPeriodMode = 'Monthly';
  String taxCategory = 'Category A';
  String selectedLedgerAccountId = 'ALL';

  late TextEditingController startDateCtrl;
  late TextEditingController endDateCtrl;

  // Audit Narrative / Opinion Controller
  final auditNarrativeCtrl = TextEditingController(
    text: 'Based on our audit examination of the accounting records, source documents, and tax declarations for the stated period, the financial records fairly present the financial position and tax compliance of the enterprise.',
  );

  // 5-Column Adjusting Journal Grid
  final List<_ReportAdjJournalRow> adjJournalGrid = [];

  Map<String, dynamic>? companyProfile;
  Map<String, dynamic> vatData = {};
  Map<String, dynamic> whtData = {};
  List<Map<String, dynamic>> trialBalanceRows = [];
  List<Map<String, dynamic>> chartAccounts = [];
  List<Map<String, dynamic>> sourceDocs = [];
  List<Map<String, dynamic>> journalRows = [];
  List<Map<String, dynamic>> payrollRows = [];
  List<Map<String, dynamic>> bankReconRows = [];

  bool isLoading = true;

  final List<String> allReports = const [
    'VAT Declaration Report',
    'VAT Report',
    'WHT Declaration Report',
    'WHT Report',
    'Income Tax & Pension Declaration Report',
    'VAT Audit Report',
    'WHT Audit Report',
    'General Audit Report',
    'Payroll Registration Sheet',
    'General Ledger Report',
    'Trial Balance',
    'Comprehensive Income Statement',
    'Retained Earnings Statement',
    'Statement of Financial Position',
    'Statement of Cash Flows',
    'Bank Reconciliation Report',
  ];

  @override
  void initState() {
    super.initState();
    selectedReport = (widget.initialReport != null && allReports.contains(widget.initialReport))
        ? widget.initialReport!
        : 'VAT Declaration Report';

    final now = DateTime.now();
    startDateCtrl = TextEditingController(
      text: DateFormat('yyyy-MM-dd').format(DateTime(now.year, now.month, 1)),
    );
    endDateCtrl = TextEditingController(
      text: DateFormat('yyyy-MM-dd').format(DateTime(now.year, now.month + 1, 0)),
    );
    final today = DateFormat('yyyy-MM-dd').format(now);
    adjJournalGrid.add(_ReportAdjJournalRow(defaultDate: today));
    adjJournalGrid.add(_ReportAdjJournalRow(defaultDate: today));
    _loadAllReportData();
  }

  @override
  void dispose() {
    startDateCtrl.dispose();
    endDateCtrl.dispose();
    auditNarrativeCtrl.dispose();
    for (final r in adjJournalGrid) {
      r.dispose();
    }
    super.dispose();
  }

  Future<void> _pickCalendarDate(TextEditingController controller, {bool reloadAfter = true}) async {
    final initial = DateTime.tryParse(controller.text) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000, 1, 1),
      lastDate: DateTime(2050, 12, 31),
    );
    if (picked != null) {
      setState(() => controller.text = DateFormat('yyyy-MM-dd').format(picked));
      if (reloadAfter) _loadAllReportData();
    }
  }

  void _applyPeriodPreset(String mode) {
    final now = DateTime.now();
    setState(() {
      selectedPeriodMode = mode;
      if (mode == 'Monthly') {
        startDateCtrl.text = DateFormat('yyyy-MM-dd').format(DateTime(now.year, now.month, 1));
        endDateCtrl.text = DateFormat('yyyy-MM-dd').format(DateTime(now.year, now.month + 1, 0));
      } else if (mode == 'Annually') {
        startDateCtrl.text = '${now.year}-01-01';
        endDateCtrl.text = '${now.year}-12-31';
      } else {
        startDateCtrl.text = '${now.year - 16}-01-01';
        endDateCtrl.text = '${now.year}-12-31';
      }
    });
    _loadAllReportData();
  }

  Future<void> _loadAllReportData() async {
    setState(() => isLoading = true);
    await dbHelper.runAutoMonthEndDepreciation();

    final start = startDateCtrl.text.trim();
    final end = endDateCtrl.text.trim();

    final comp = await dbHelper.getCompanyProfile();
    final vat = await dbHelper.getMorVatDeclarationData(start, end);
    final wht = await dbHelper.getMorWhtDeclarationData(start, end);
    final tb = await dbHelper.getTrialBalance(start, end);
    final coa = await dbHelper.getChartOfAccounts();
    final docs = await dbHelper.getSourceDocuments(startDate: start, endDate: end);

    final db = await dbHelper.database;
    final compId = await dbHelper.getActiveCompanyId();
    final jRows = await db.query(
      'journal_entries',
      where: 'company_id = ? AND date >= ? AND date <= ?',
      whereArgs: [compId, start, end],
      orderBy: 'date ASC, id ASC',
    );
    final pRows = await db.query(
      'payroll_runs',
      where: 'company_id = ? AND pay_date >= ? AND pay_date <= ?',
      whereArgs: [compId, start, end],
      orderBy: 'pay_date DESC, id ASC',
    );
    final bRows = await db.query(
      'bank_reconciliations',
      where: 'company_id = ? AND statement_date >= ? AND statement_date <= ?',
      whereArgs: [compId, start, end],
      orderBy: 'statement_date DESC, id DESC',
    );

    if (!mounted) return;
    setState(() {
      companyProfile = comp;
      if (comp != null && comp['tax_category'] != null) {
        taxCategory = comp['tax_category'].toString();
      }
      vatData = vat;
      whtData = wht;
      trialBalanceRows = tb;
      chartAccounts = coa;
      sourceDocs = docs;
      journalRows = jRows;
      payrollRows = pRows;
      bankReconRows = bRows;
      isLoading = false;
    });
  }

  String get _companyDisplayName {
    final name = companyProfile?['name']?.toString().trim() ?? '';
    return name.isEmpty ? 'Company Name' : name;
  }

  String get _periodDisplayText => '${startDateCtrl.text} to ${endDateCtrl.text}';

  bool _isContraAccount(Map<String, dynamic> r) {
    final type = r['type']?.toString() ?? '';
    final name = (r['account_name']?.toString() ?? '').toLowerCase();
    return type == 'Accumulated Depreciation' ||
        type == 'Drawings' ||
        type == 'Dividend' ||
        name.contains('accumulated depreciation') ||
        name.contains('allowance for doubtful') ||
        name.contains('discount') ||
        name.contains('return') ||
        name.contains('contra');
  }

  bool _isDebitNormalAccount(Map<String, dynamic> r) {
    final type = r['type']?.toString() ?? '';
    final isContra = _isContraAccount(r);
    final baseDebit = type == 'Fixed Assets' ||
        type == 'Other Assets' ||
        type == 'Other Current Assets' ||
        type == 'Inventory' ||
        type == 'Accounts Receivable' ||
        type == 'Cash' ||
        type == 'Cost of Sales' ||
        type == 'Expenses';
    if (type == 'Accumulated Depreciation' || type == 'Drawings' || type == 'Dividend') {
      return type == 'Drawings' || type == 'Dividend';
    }
    return isContra ? !baseDebit : baseDebit;
  }
    @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Financial, Tax & Audit Reports'),
        actions: [
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            onPressed: isLoading ? null : () => _printOrExportCurrentReportPdf(isExport: false),
            icon: const Icon(Icons.print, size: 18),
            label: const Text('Print / PDF'),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.amber),
            onPressed: isLoading ? null : () => _printOrExportCurrentReportPdf(isExport: true),
            icon: const Icon(Icons.ios_share, size: 18),
            label: const Text('Export'),
          ),
        ],
      ),
      body: Column(
        children: [
          _buildReportFilterBar(),
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Card(
                      elevation: 2,
                      color: Colors.white,
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildCenteredReportHeader(),
                            const Divider(height: 24, thickness: 1.5),
                            _buildSelectedReportBody(),
                            const SizedBox(height: 24),
                            _buildDualSignOffFooter(),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildReportFilterBar() {
    return Container(
      padding: const EdgeInsets.all(12),
      color: const Color(0xFFE9EEF5),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                flex: 3,
                child: DropdownButtonFormField<String>(
                  value: selectedReport,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Select Report (16 Reports)',
                    border: OutlineInputBorder(),
                    fillColor: Colors.white,
                    filled: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                  items: allReports
                      .map((r) => DropdownMenuItem<String>(value: r, child: Text(r, overflow: TextOverflow.ellipsis)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => selectedReport = v);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<String>(
                  value: selectedPeriodMode,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Period Mode',
                    border: OutlineInputBorder(),
                    fillColor: Colors.white,
                    filled: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                  items: const [
                    DropdownMenuItem<String>(value: 'Monthly', child: Text('Monthly')),
                    DropdownMenuItem<String>(value: 'Annually', child: Text('Annually')),
                    DropdownMenuItem<String>(value: 'Multi-Year', child: Text('Multi-Year')),
                  ],
                  onChanged: (v) {
                    if (v != null) _applyPeriodPreset(v);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: startDateCtrl,
                  readOnly: true,
                  onTap: () => _pickCalendarDate(startDateCtrl),
                  decoration: const InputDecoration(
                    labelText: 'From Date',
                    border: OutlineInputBorder(),
                    fillColor: Colors.white,
                    filled: true,
                    suffixIcon: Icon(Icons.calendar_month, size: 18),
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: endDateCtrl,
                  readOnly: true,
                  onTap: () => _pickCalendarDate(endDateCtrl),
                  decoration: const InputDecoration(
                    labelText: 'To Date',
                    border: OutlineInputBorder(),
                    fillColor: Colors.white,
                    filled: true,
                    suffixIcon: Icon(Icons.calendar_month, size: 18),
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                ),
              ),
              if (selectedReport == 'General Ledger Report') ...[
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: selectedLedgerAccountId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Filter Account',
                      border: OutlineInputBorder(),
                      fillColor: Colors.white,
                      filled: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    ),
                    items: [
                      const DropdownMenuItem<String>(value: 'ALL', child: Text('All Accounts')),
                      ...chartAccounts.map((a) {
                        final id = a['account_id'].toString();
                        return DropdownMenuItem<String>(
                          value: id,
                          child: Text('$id - ${a['account_name']}', overflow: TextOverflow.ellipsis),
                        );
                      }),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => selectedLedgerAccountId = v);
                    },
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCenteredReportHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          _companyDisplayName.toUpperCase(),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF17365D)),
        ),
        const SizedBox(height: 4),
        Text(
          selectedReport,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.black87),
        ),
        const SizedBox(height: 3),
        Text(
          _periodDisplayText,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: Colors.black54, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  Widget _buildDualSignOffFooter() {
    return Column(
      children: [
        const Divider(),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text('Prepared By: ______________________', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                SizedBox(height: 6),
                Text('Signature: ________________________', style: TextStyle(fontSize: 12)),
                SizedBox(height: 6),
                Text('Date: ____________________________', style: TextStyle(fontSize: 12)),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text('Authorized By: ____________________', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                SizedBox(height: 6),
                Text('Signature: ________________________', style: TextStyle(fontSize: 12)),
                SizedBox(height: 6),
                Text('Date: ____________________________', style: TextStyle(fontSize: 12)),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSummaryRow(String label, double amount, {bool bold = false, Color? color, bool inBrackets = false}) {
    final formatted = inBrackets ? '(${fmt.format(amount.abs())})' : fmt.format(amount);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
      decoration: BoxDecoration(
        color: bold ? const Color(0xFFF1F5F9) : Colors.transparent,
        border: const Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
                fontSize: bold ? 14 : 13,
                color: color ?? Colors.black87,
              ),
            ),
          ),
          Text(
            formatted,
            style: TextStyle(
                            fontWeight: bold ? FontWeight.bold : FontWeight.w600,
              fontSize: bold ? 14 : 13,
              color: color ?? Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedReportBody() {
    switch (selectedReport) {
      case 'VAT Declaration Report':
        return _buildVatDeclarationView();
      case 'VAT Report':
        return _buildVatReportView();
      case 'WHT Declaration Report':
        return _buildWhtDeclarationView();
      case 'WHT Report':
        return _buildWhtReportView();
      case 'Income Tax & Pension Declaration Report':
        return _buildIncomeTaxAndPensionDeclarationView();
      case 'VAT Audit Report':
        return _buildVatAuditView();
      case 'WHT Audit Report':
        return _buildWhtAuditView();
      case 'General Audit Report':
        return _buildGeneralAuditView();
      case 'Payroll Registration Sheet':
        return _buildPayrollRegistrationSheetView();
      case 'General Ledger Report':
        return _buildGeneralLedgerView();
      case 'Trial Balance':
        return _buildTrialBalanceView();
      case 'Comprehensive Income Statement':
        return _buildComprehensiveIncomeStatementView();
      case 'Retained Earnings Statement':
        return _buildRetainedEarningsStatementView();
      case 'Statement of Financial Position':
        return _buildStatementOfFinancialPositionView();
      case 'Statement of Cash Flows':
        return _buildCashFlowStatementView();
      case 'Bank Reconciliation Report':
        return _buildBankReconciliationReportView();
      default:
        return _buildVatDeclarationView();
    }
  }

  Widget _buildVatDeclarationView() {
    final stdSales = (vatData['std_taxable_sales'] as num?)?.toDouble() ?? 0.0;
    final zeroSales = (vatData['zero_rated_sales'] as num?)?.toDouble() ?? 0.0;
    final exemptSales = (vatData['exempt_sales'] as num?)?.toDouble() ?? 0.0;
    final outputVat = (vatData['output_vat'] as num?)?.toDouble() ?? 0.0;
    final stdPurch = (vatData['std_taxable_purchases'] as num?)?.toDouble() ?? 0.0;
    final zeroPurch = (vatData['zero_rated_purchases'] as num?)?.toDouble() ?? 0.0;
    final exemptPurch = (vatData['exempt_purchases'] as num?)?.toDouble() ?? 0.0;
    final inputVat = (vatData['input_vat'] as num?)?.toDouble() ?? 0.0;
    final netVat = outputVat - inputVat;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('SECTION A: OUTPUT VAT (SALES & SUPPLIES)', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        _buildSummaryRow('10. Standard Taxable Sales (15%)', stdSales),
        _buildSummaryRow('15. Zero-Rated Sales (0%)', zeroSales),
        _buildSummaryRow('20. Exempt Sales', exemptSales),
        _buildSummaryRow('25. Total Sales', stdSales + zeroSales + exemptSales, bold: true),
        _buildSummaryRow('30. Output VAT Collected (15%)', outputVat, bold: true),
        const SizedBox(height: 14),
        const Text('SECTION B: INPUT VAT (PURCHASES & EXPENSES)', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        _buildSummaryRow('40. Standard Taxable Purchases (15%)', stdPurch),
        _buildSummaryRow('45. Zero-Rated Purchases (0%)', zeroPurch),
        _buildSummaryRow('50. Exempt Purchases', exemptPurch),
        _buildSummaryRow('55. Total Purchases', stdPurch + zeroPurch + exemptPurch, bold: true),
        _buildSummaryRow('60. Creditable Input VAT (15%)', inputVat, bold: true),
        const SizedBox(height: 14),
        _buildSummaryRow(
          netVat >= 0 ? '70. Net VAT Payable' : '75. Net VAT Credit Carried Forward',
          netVat.abs(),
          bold: true,
          color: netVat >= 0 ? Colors.red.shade800 : Colors.green.shade800,
        ),
      ],
    );
  }

  Widget _buildVatReportView() {
    final vatDocs = sourceDocs.where((d) => d['doc_type'] == 'Sales Invoice' || d['doc_type'] == 'Purchase Bill').toList();
    if (vatDocs.isEmpty) return const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No VAT transactions found for the selected period.')));

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowColor: WidgetStateProperty.all(const Color(0xFFE9EEF5)),
        columns: const [
          DataColumn(label: Text('Date')),
          DataColumn(label: Text('Type')),
          DataColumn(label: Text('FS / Ref No.')),
          DataColumn(label: Text('Party Name')),
          DataColumn(label: Text('TIN')),
          DataColumn(label: Text('VAT Type')),
          DataColumn(label: Text('Amount'), numeric: true),
          DataColumn(label: Text('VAT'), numeric: true),
        ],
        rows: vatDocs.map((d) => DataRow(cells: [
          DataCell(Text(d['doc_date']?.toString() ?? '')),
          DataCell(Text(d['doc_type']?.toString() ?? '')),
          DataCell(Text('${d['fs_no'] ?? ''} / ${d['reference_no'] ?? ''}')),
          DataCell(Text(d['party_name']?.toString() ?? '')),
          DataCell(Text(d['party_tin']?.toString() ?? '')),
          DataCell(Text(d['supply_category']?.toString() ?? '')),
          DataCell(Text(fmt.format((d['base_amount'] as num?)?.toDouble() ?? 0.0))),
          DataCell(Text(fmt.format((d['vat_amount'] as num?)?.toDouble() ?? 0.0))),
        ])).toList(),
      ),
    );
  }

  Widget _buildWhtDeclarationView() {
    final base3 = (whtData['base_3_pct'] as num?)?.toDouble() ?? 0.0;
    final wht3 = (whtData['wht_3_pct'] as num?)?.toDouble() ?? 0.0;
    final base30 = (whtData['base_30_pct'] as num?)?.toDouble() ?? 0.0;
    final wht30 = (whtData['wht_30_pct'] as num?)?.toDouble() ?? 0.0;
    final totalWht = (whtData['total_wht_payable'] as num?)?.toDouble() ?? 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSummaryRow('10. Gross Payments Subject to 3% WHT', base3),
        _buildSummaryRow('15. Withholding Tax Deducted at 3%', wht3, bold: true),
        _buildSummaryRow('20. Gross Payments Subject to 30% WHT', base30),
        _buildSummaryRow('25. Withholding Tax Deducted at 30%', wht30, bold: true),
        _buildSummaryRow('30. Total Withholding Tax Payable', totalWht, bold: true, color: Colors.red.shade800),
      ],
    );
  }

  Widget _buildWhtReportView() {
    final whtDocs = sourceDocs.where((d) => ((d['wht_amount'] as num?)?.toDouble() ?? 0.0) > 0).toList();
    if (whtDocs.isEmpty) return const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No Withholding Tax transactions found.')));

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowColor: WidgetStateProperty.all(const Color(0xFFE9EEF5)),
        columns: const [
          DataColumn(label: Text('Date')),
          DataColumn(label: Text('Voucher No.')),
          DataColumn(label: Text('Supplier Name')),
          DataColumn(label: Text('TIN')),
          DataColumn(label: Text('Gross Base'), numeric: true),
          DataColumn(label: Text('WHT Rate'), numeric: true),
          DataColumn(label: Text('WHT Amount'), numeric: true),
        ],
        rows: whtDocs.map((d) => DataRow(cells: [
          DataCell(Text(d['doc_date']?.toString() ?? '')),
          DataCell(Text(d['reference_no']?.toString() ?? '')),
          DataCell(Text(d['party_name']?.toString() ?? '')),
          DataCell(Text(d['party_tin']?.toString() ?? '')),
          DataCell(Text(fmt.format((d['base_amount'] as num?)?.toDouble() ?? 0.0))),
          DataCell(Text('${(d['wht_rate'] as num?)?.toDouble() ?? 0.0}%')),
          DataCell(Text(fmt.format((d['wht_amount'] as num?)?.toDouble() ?? 0.0), style: const TextStyle(fontWeight: FontWeight.bold))),
        ])).toList(),
      ),
    );
  }

  Widget _buildIncomeTaxAndPensionDeclarationView() {
    double totalTaxableGross = 0.0, totalEit = 0.0, totalEmpPension = 0.0, totalCompPension = 0.0;
    for (final p in payrollRows) {
      totalTaxableGross += (p['taxable_income'] as num?)?.toDouble() ?? 0.0;
      totalEit += (p['income_tax'] as num?)?.toDouble() ?? 0.0;
      totalEmpPension += (p['employee_pension'] as num?)?.toDouble() ?? 0.0;
      totalCompPension += (p['employer_pension'] as num?)?.toDouble() ?? 0.0;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSummaryRow('Number of Declared Employees', payrollRows.length.toDouble()),
        _buildSummaryRow('Total Taxable Gross Salary', totalTaxableGross, bold: true),
        _buildSummaryRow('Total Employment Income Tax Payable', totalEit, bold: true, color: Colors.red.shade800),
        _buildSummaryRow('Employee Pension Contribution (7%)', totalEmpPension),
        _buildSummaryRow('Employer Pension Contribution (11%)', totalCompPension),
        _buildSummaryRow('Total Pension Contribution Payable (18%)', totalEmpPension + totalCompPension, bold: true),
      ],
    );
  }
    // ===========================================================================
  // 6, 7 & 8. SEPARATE VAT AUDIT, WHT AUDIT & GENERAL AUDIT + NARRATIVE DETAIL
  // ===========================================================================
  Widget _buildAuditNarrativeBox() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        const Text(
          'AUDIT OPINION / NARRATIVE DETAIL (INCLUDED IN PRINT / PDF)',
          style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D)),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: auditNarrativeCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            hintText: 'Enter audit opinion, findings, or narrative detail...',
          ),
        ),
      ],
    );
  }

  Widget _buildVatAuditView() {
    final salesDocs = sourceDocs.where((d) => d['doc_type'] == 'Sales Invoice').toList();
    final purchDocs = sourceDocs.where((d) => d['doc_type'] == 'Purchase Bill').toList();
    final missingFs = salesDocs.where((d) => (d['fs_no']?.toString().trim() ?? '').isEmpty).length;
    final missingTin = purchDocs.where((d) => (d['party_tin']?.toString().trim() ?? '').isEmpty).length;
    final stdSales = (vatData['std_taxable_sales'] as num?)?.toDouble() ?? 0.0;
    final zeroSales = (vatData['zero_rated_sales'] as num?)?.toDouble() ?? 0.0;
    final exemptSales = (vatData['exempt_sales'] as num?)?.toDouble() ?? 0.0;
    final outVat = (vatData['output_vat'] as num?)?.toDouble() ?? 0.0;
    final stdPurch = (vatData['std_taxable_purchases'] as num?)?.toDouble() ?? 0.0;
    final inVat = (vatData['input_vat'] as num?)?.toDouble() ?? 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSummaryRow('Audited Sales Invoices Count', salesDocs.length.toDouble()),
        _buildSummaryRow('Audited Purchase Bills Count', purchDocs.length.toDouble()),
        _buildSummaryRow('Sales Invoices Missing EFD / FS Number', missingFs.toDouble(),
            color: missingFs > 0 ? Colors.red.shade800 : Colors.green.shade800),
        _buildSummaryRow('Purchase Bills Missing Supplier TIN', missingTin.toDouble(),
            color: missingTin > 0 ? Colors.red.shade800 : Colors.green.shade800),
        _buildSummaryRow('Audited Standard Taxable Sales (15%)', stdSales),
        _buildSummaryRow('Audited Zero-Rated & Exempt Sales', zeroSales + exemptSales),
        _buildSummaryRow('Audited Output VAT Collected (15%)', outVat, bold: true),
        _buildSummaryRow('Audited Standard Taxable Purchases (15%)', stdPurch),
        _buildSummaryRow('Audited Creditable Input VAT (15%)', inVat, bold: true),
        _buildSummaryRow('Audited Net VAT Payable / (Credit)', outVat - inVat, bold: true, color: const Color(0xFF17365D)),
        _buildAuditNarrativeBox(),
      ],
    );
  }

  Widget _buildWhtAuditView() {
    final whtDocs = sourceDocs.where((d) => ((d['wht_amount'] as num?)?.toDouble() ?? 0.0) > 0).toList();
    final missingTin = whtDocs.where((d) => (d['party_tin']?.toString().trim() ?? '').isEmpty).length;
    final base3 = (whtData['base_3_pct'] as num?)?.toDouble() ?? 0.0;
    final wht3 = (whtData['wht_3_pct'] as num?)?.toDouble() ?? 0.0;
    final base30 = (whtData['base_30_pct'] as num?)?.toDouble() ?? 0.0;
    final wht30 = (whtData['wht_30_pct'] as num?)?.toDouble() ?? 0.0;
    final totalWht = (whtData['total_wht_payable'] as num?)?.toDouble() ?? 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSummaryRow('Audited WHT Vouchers Count', whtDocs.length.toDouble()),
        _buildSummaryRow('WHT Transactions Missing Supplier TIN', missingTin.toDouble(),
            color: missingTin > 0 ? Colors.red.shade800 : Colors.green.shade800),
        _buildSummaryRow('Audited Gross Payments Subject to 3% WHT', base3),
        _buildSummaryRow('Audited 3% Withholding Tax Deducted', wht3, bold: true),
        _buildSummaryRow('Audited Gross Payments Subject to 30% WHT', base30),
        _buildSummaryRow('Audited 30% Withholding Tax Deducted', wht30, bold: true),
        _buildSummaryRow('Total Audited Withholding Tax Payable', totalWht, bold: true, color: const Color(0xFF17365D)),
        _buildAuditNarrativeBox(),
      ],
    );
  }

  Widget _buildGeneralAuditView() {
    double sumDr = 0.0;
    double sumCr = 0.0;
    for (final j in journalRows) {
      sumDr += (j['debit'] as num?)?.toDouble() ?? 0.0;
      sumCr += (j['credit'] as num?)?.toDouble() ?? 0.0;
    }
    final inc = _computeIncomeStatementTotals();
    final sfp = _computeSfpTotals(inc['netIncome']!, inc['incomeTax']!);
    final sfpBalanced = (sfp['totalAssets']! - sfp['totalCapitalAndLiab']!).abs() < 0.01;
    final tbBalanced = (sumDr - sumCr).abs() < 0.01;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('1. GENERAL LEDGER & TRIAL BALANCE AUDIT', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        _buildSummaryRow('Total General Ledger Debits', sumDr),
        _buildSummaryRow('Total General Ledger Credits', sumCr),
        _buildSummaryRow(
          tbBalanced ? 'Trial Balance Status: BALANCED' : 'Trial Balance Status: VARIANCE DETECTED',
          (sumDr - sumCr).abs(),
          bold: true,
          color: tbBalanced ? Colors.green.shade800 : Colors.red.shade800,
        ),
        const SizedBox(height: 12),
        const Text('2. COMPREHENSIVE INCOME STATEMENT AUDIT', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        _buildSummaryRow('Net Sales Revenues Audited', inc['netRevenue']!),
        _buildSummaryRow('Net Cost of Goods Sold Audited', inc['netCogs']!),
        _buildSummaryRow('Operating Expenses Audited', inc['operatingExp']!),
        _buildSummaryRow('Audited Profit Before Tax', inc['profitBeforeTax']!),
        _buildSummaryRow('Audited Tax Expense ($taxCategory)', inc['incomeTax']!),
        _buildSummaryRow('Audited Net Profit After Tax', inc['netIncome']!, bold: true),
        const SizedBox(height: 12),
        const Text('3. STATEMENT OF FINANCIAL POSITION AUDIT', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        _buildSummaryRow('Audited Total Assets (Net Book Value)', sfp['totalAssets']!),
        _buildSummaryRow('Audited Total Capital & Liabilities', sfp['totalCapitalAndLiab']!),
        _buildSummaryRow(
          sfpBalanced ? 'Statement of Financial Position: BALANCED' : 'Statement of Financial Position: VARIANCE',
          (sfp['totalAssets']! - sfp['totalCapitalAndLiab']!).abs(),
          bold: true,
          color: sfpBalanced ? Colors.green.shade800 : Colors.red.shade800,
        ),
        _buildAuditNarrativeBox(),
      ],
    );
  }

  // ===========================================================================
  // 9. PAYROLL REGISTRATION SHEET (15 COLUMNS + TOTAL ROW)
  // ===========================================================================
  Widget _buildPayrollRegistrationSheetView() {
    if (payrollRows.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: Text('No payroll records found for the selected period.')),
      );
    }

    double sumBasic = 0, sumOte = 0, sumTaxA = 0, sumNonTaxA = 0, sumOtherNonTaxA = 0, sumBonus = 0;
    double sumGross = 0, sumTaxable = 0, sumEit = 0, sumPc7 = 0, sumOtherDed = 0, sumTotDed = 0, sumNet = 0;

    for (final p in payrollRows) {
      final basic = (p['basic_salary'] as num?)?.toDouble() ?? 0.0;
      final ote = (p['overtime'] as num?)?.toDouble() ?? 0.0;
      final taxA = (p['taxable_allowance'] as num?)?.toDouble() ?? 0.0;
      final nonTaxA = (p['non_taxable_allowance'] as num?)?.toDouble() ?? 0.0;
      final otherNonTaxA = (p['other_non_taxable_allowance'] as num?)?.toDouble() ?? 0.0;
      final bonus = (p['bonus'] as num?)?.toDouble() ?? 0.0;
      final gross = (p['gross_pay'] as num?)?.toDouble() ?? 0.0;
      final taxable = (p['taxable_income'] as num?)?.toDouble() ?? 0.0;
      final eit = (p['income_tax'] as num?)?.toDouble() ?? 0.0;
      final pc7 = (p['employee_pension'] as num?)?.toDouble() ?? 0.0;
      final otherDed = (p['other_deductions'] as num?)?.toDouble() ?? 0.0;
      final totDed = eit + pc7 + otherDed;
      final net = (p['net_pay'] as num?)?.toDouble() ?? 0.0;

      sumBasic += basic;
      sumOte += ote;
      sumTaxA += taxA;
      sumNonTaxA += nonTaxA;
      sumOtherNonTaxA += otherNonTaxA;
      sumBonus += bonus;
      sumGross += gross;
      sumTaxable += taxable;
      sumEit += eit;
      sumPc7 += pc7;
      sumOtherDed += otherDed;
      sumTotDed += totDed;
      sumNet += net;
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowColor: WidgetStateProperty.all(const Color(0xFFE9EEF5)),
        columns: const [
          DataColumn(label: Text('Employee ID')),
          DataColumn(label: Text('Name')),
          DataColumn(label: Text('Basic Salary'), numeric: true),
          DataColumn(label: Text('OTE'), numeric: true),
          DataColumn(label: Text('Taxable Allowance'), numeric: true),
          DataColumn(label: Text('Non-Taxable Allowance'), numeric: true),
          DataColumn(label: Text('Other Non-Taxable Allowance'), numeric: true),
          DataColumn(label: Text('Bonus'), numeric: true),
          DataColumn(label: Text('Gross Salary'), numeric: true),
          DataColumn(label: Text('Taxable Gross Salary'), numeric: true),
          DataColumn(label: Text('EIT'), numeric: true),
          DataColumn(label: Text('PC (7%)'), numeric: true),
          DataColumn(label: Text('Other Deduction'), numeric: true),
                    DataColumn(label: Text('Total Deduction'), numeric: true),
          DataColumn(label: Text('Net Pay'), numeric: true),
        ],
        rows: [
          ...payrollRows.map((p) {
            final eit = (p['income_tax'] as num?)?.toDouble() ?? 0.0;
            final pc7 = (p['employee_pension'] as num?)?.toDouble() ?? 0.0;
            final otherDed = (p['other_deductions'] as num?)?.toDouble() ?? 0.0;
            final totalDed = eit + pc7 + otherDed;
            return DataRow(cells: [
              DataCell(Text(p['emp_code']?.toString() ?? '${p['employee_id'] ?? ''}')),
              DataCell(Text(p['employee_name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(fmt.format((p['basic_salary'] as num?)?.toDouble() ?? 0.0))),
              DataCell(Text(fmt.format((p['overtime'] as num?)?.toDouble() ?? 0.0))),
              DataCell(Text(fmt.format((p['taxable_allowance'] as num?)?.toDouble() ?? 0.0))),
              DataCell(Text(fmt.format((p['non_taxable_allowance'] as num?)?.toDouble() ?? 0.0))),
              DataCell(Text(fmt.format((p['other_non_taxable_allowance'] as num?)?.toDouble() ?? 0.0))),
              DataCell(Text(fmt.format((p['bonus'] as num?)?.toDouble() ?? 0.0))),
              DataCell(Text(fmt.format((p['gross_pay'] as num?)?.toDouble() ?? 0.0), style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(fmt.format((p['taxable_income'] as num?)?.toDouble() ?? 0.0), style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(fmt.format(eit))),
              DataCell(Text(fmt.format(pc7))),
              DataCell(Text(fmt.format(otherDed))),
              DataCell(Text(fmt.format(totalDed), style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(fmt.format((p['net_pay'] as num?)?.toDouble() ?? 0.0), style: const TextStyle(fontWeight: FontWeight.bold))),
            ]);
          }),
          DataRow(
            color: WidgetStateProperty.all(const Color(0xFFDCE4F0)),
            cells: [
              const DataCell(Text('TOTAL', style: TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text('${payrollRows.length} Staff', style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(fmt.format(sumBasic), style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(fmt.format(sumOte), style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(fmt.format(sumTaxA), style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(fmt.format(sumNonTaxA), style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(fmt.format(sumOtherNonTaxA), style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(fmt.format(sumBonus), style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(fmt.format(sumGross), style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(fmt.format(sumTaxable), style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(fmt.format(sumEit), style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(fmt.format(sumPc7), style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(fmt.format(sumOtherDed), style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(fmt.format(sumTotDed), style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(fmt.format(sumNet), style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D)))),
            ],
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 10. GENERAL LEDGER REPORT (8 COLUMNS + BEGINNING / CHANGE / ENDING BALANCE)
  // ===========================================================================
  Widget _buildGeneralLedgerView() {
    final targetAccounts = selectedLedgerAccountId == 'ALL'
        ? chartAccounts
        : chartAccounts.where((a) => a['account_id']?.toString() == selectedLedgerAccountId).toList();

    if (targetAccounts.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: Text('No accounts found in Chart of Accounts.')),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: targetAccounts.map((meta) {
        final accId = meta['account_id']?.toString() ?? '';
        final accName = meta['account_name']?.toString() ?? '';
        final isDrNormal = _isDebitNormalAccount(meta);
        final normalLabel = isDrNormal ? 'Debit' : 'Credit';
        final beginningBal = (meta['balance'] as num?)?.toDouble() ?? 0.0;

        final entries = journalRows.where((j) => j['account_id']?.toString() == accId).toList();
        double totalDr = 0.0;
        double totalCr = 0.0;
        for (final e in entries) {
          totalDr += (e['debit'] as num?)?.toDouble() ?? 0.0;
          totalCr += (e['credit'] as num?)?.toDouble() ?? 0.0;
        }
        final currentChange = isDrNormal ? (totalDr - totalCr) : (totalCr - totalDr);
        final endingBal = beginningBal + currentChange;

        if (entries.isEmpty && beginningBal == 0 && selectedLedgerAccountId == 'ALL') {
          return const SizedBox.shrink();
        }

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(8)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                color: const Color(0xFFE9EEF5),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$accId - $accName (Normal Balance: $normalLabel)',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
                    const SizedBox(height: 4),
                    Text(
                      'Beginning Balance: ${fmt.format(beginningBal)}  |  Current Change: ${fmt.format(currentChange)}  |  Ending Balance: ${fmt.format(endingBal)}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: const [
                    DataColumn(label: Text('Date')),
                    DataColumn(label: Text('Reference No')),
                    DataColumn(label: Text('Acc ID')),
                    DataColumn(label: Text('Account')),
                    DataColumn(label: Text('Description')),
                    DataColumn(label: Text('Dr Balance'), numeric: true),
                    DataColumn(label: Text('Cr Balance'), numeric: true),
                    DataColumn(label: Text('Normal Balance')),
                  ],
                  rows: [
                    ...entries.map((e) {
                      final dr = (e['debit'] as num?)?.toDouble() ?? 0.0;
                      final cr = (e['credit'] as num?)?.toDouble() ?? 0.0;
                      return DataRow(cells: [
                        DataCell(Text(e['date']?.toString() ?? '')),
                        DataCell(Text(e['reference_no']?.toString() ?? '-')),
                        DataCell(Text(accId)),
                        DataCell(Text(accName)),
                        DataCell(Text(e['description']?.toString() ?? '')),
                        DataCell(Text(dr > 0 ? fmt.format(dr) : '-')),
                        DataCell(Text(cr > 0 ? fmt.format(cr) : '-')),
                        DataCell(Text(normalLabel)),
                      ]);
                    }),
                    DataRow(
                      color: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                      cells: [
                        const DataCell(Text('')),
                        const DataCell(Text('SUMMARY', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataCell(Text(accId, style: const TextStyle(fontWeight: FontWeight.bold))),
                        DataCell(Text('Beg: ${fmt.format(beginningBal)}', style: const TextStyle(fontWeight: FontWeight.bold))),
                        DataCell(Text('Change: ${fmt.format(currentChange)}', style: const TextStyle(fontWeight: FontWeight.bold))),
                        DataCell(Text(fmt.format(totalDr), style: const TextStyle(fontWeight: FontWeight.bold))),
                        DataCell(Text(fmt.format(totalCr), style: const TextStyle(fontWeight: FontWeight.bold))),
                        DataCell(Text('End: ${fmt.format(endingBal)}', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D)))),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
    // ===========================================================================
  // 11. TRIAL BALANCE (LESS LIQUIDITY -> HIGHER LIQUIDITY + CONTRA FIXED)
  // ===========================================================================
  double _netAccountBalance(Map<String, dynamic> r) {
    final isDrNormal = _isDebitNormalAccount(r);
    final open = (r['opening_balance'] as num?)?.toDouble() ?? 0.0;
    final dr = (r['total_debit'] as num?)?.toDouble() ?? 0.0;
    final cr = (r['total_credit'] as num?)?.toDouble() ?? 0.0;
    return isDrNormal ? (open + dr - cr) : (open + cr - dr);
  }

  Widget _buildTrialBalanceView() {
    if (trialBalanceRows.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: Text('No accounts found in Chart of Accounts.')),
      );
    }

    double sumDebit = 0.0;
    double sumCredit = 0.0;
    final List<DataRow> rows = [];

    for (final r in trialBalanceRows) {
      final isDrNormal = _isDebitNormalAccount(r);
      final net = _netAccountBalance(r);

      final endingDr = isDrNormal ? (net >= 0 ? net : 0.0) : (net < 0 ? net.abs() : 0.0);
      final endingCr = !isDrNormal ? (net >= 0 ? net : 0.0) : (net < 0 ? net.abs() : 0.0);

      sumDebit += endingDr;
      sumCredit += endingCr;

      rows.add(DataRow(cells: [
        DataCell(Text(r['account_id']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.bold))),
        DataCell(Text(r['account_name']?.toString() ?? '')),
        DataCell(Text(r['type']?.toString() ?? '')),
        DataCell(Text(endingDr > 0 ? fmt.format(endingDr) : '-')),
        DataCell(Text(endingCr > 0 ? fmt.format(endingCr) : '-')),
      ]));
    }

    rows.add(DataRow(
      color: WidgetStateProperty.all(const Color(0xFFF1F5F9)),
      cells: [
        const DataCell(Text('')),
        const DataCell(Text('TOTAL TRIAL BALANCE', style: TextStyle(fontWeight: FontWeight.bold))),
        const DataCell(Text('')),
        DataCell(Text(fmt.format(sumDebit), style: const TextStyle(fontWeight: FontWeight.bold))),
        DataCell(Text(fmt.format(sumCredit), style: const TextStyle(fontWeight: FontWeight.bold))),
      ],
    ));

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowColor: WidgetStateProperty.all(const Color(0xFFE9EEF5)),
        columns: const [
          DataColumn(label: Text('Account ID')),
          DataColumn(label: Text('Account Name')),
          DataColumn(label: Text('Account Type')),
          DataColumn(label: Text('Debit Balance'), numeric: true),
          DataColumn(label: Text('Credit Balance'), numeric: true),
        ],
        rows: rows,
      ),
    );
  }

  // ===========================================================================
  // 12. COMPREHENSIVE INCOME STATEMENT (ALL ACCOUNTS + CONTRA DEDUCTIONS)
  // ===========================================================================
  Map<String, double> _computeIncomeStatementTotals() {
    double grossRevenue = 0.0;
    double contraRevenue = 0.0;
    double grossCogs = 0.0;
    double contraCogs = 0.0;
    double totalOperatingExp = 0.0;

    for (final r in trialBalanceRows) {
      final type = r['type']?.toString() ?? '';
      final isContra = _isContraAccount(r);
      final net = _netAccountBalance(r);

      if (type == 'Income') {
        if (isContra) {
          contraRevenue += net;
        } else {
          grossRevenue += net;
        }
      } else if (type == 'Cost of Sales') {
        if (isContra) {
          contraCogs += net;
        } else {
          grossCogs += net;
        }
      } else if (type == 'Expenses') {
        totalOperatingExp += net;
      }
    }

    final netRevenue = grossRevenue - contraRevenue;
    final netCogs = grossCogs - contraCogs;
    final grossProfit = netRevenue - netCogs;
    final profitBeforeTax = grossProfit - totalOperatingExp;
    final incomeTax = DatabaseHelper.calculateBusinessIncomeTax(
      taxCategory: taxCategory,
      grossTurnover: netRevenue,
      profitBeforeTax: profitBeforeTax,
    );
    final netIncome = profitBeforeTax - incomeTax;

    return {
      'grossRevenue': grossRevenue,
      'contraRevenue': contraRevenue,
      'netRevenue': netRevenue,
      'grossCogs': grossCogs,
      'contraCogs': contraCogs,
      'netCogs': netCogs,
      'grossProfit': grossProfit,
      'operatingExp': totalOperatingExp,
      'profitBeforeTax': profitBeforeTax,
      'incomeTax': incomeTax,
      'netIncome': netIncome,
    };
  }

  Widget _buildComprehensiveIncomeStatementView() {
    final totals = _computeIncomeStatementTotals();
    final revRows = trialBalanceRows.where((r) => r['type'] == 'Income').toList();
    final cogsRows = trialBalanceRows.where((r) => r['type'] == 'Cost of Sales').toList();
    final expRows = trialBalanceRows.where((r) => r['type'] == 'Expenses').toList();

    final taxLabel = taxCategory == 'Category B'
        ? 'Business Income Tax (Category B: 2% - 9% of Net Revenues)'
        : 'Business Profit Tax (Category A: 30% of Profit Before Tax)';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('REVENUES', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        ...revRows.map((r) {
          final isContra = _isContraAccount(r);
          final amt = _netAccountBalance(r);
          return _buildSummaryRow(
            '${r['account_id']} - ${r['account_name']}',
            amt,
            inBrackets: isContra,
            color: isContra ? Colors.red.shade800 : null,
          );
        }),
        _buildSummaryRow('Net Sales Revenues', totals['netRevenue']!, bold: true),
        const SizedBox(height: 12),
        const Text('COST OF GOODS SOLD (COGS)', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        ...cogsRows.map((r) {
          final isContra = _isContraAccount(r);
          final amt = _netAccountBalance(r);
          return _buildSummaryRow(
            '${r['account_id']} - ${r['account_name']}',
            amt,
            inBrackets: isContra,
            color: isContra ? Colors.green.shade800 : null,
          );
        }),
        _buildSummaryRow('Net Cost of Goods Sold', totals['netCogs']!, bold: true),
        _buildSummaryRow('Gross Profit', totals['grossProfit']!, bold: true, color: const Color(0xFF17365D)),
        const SizedBox(height: 12),
        const Text('OPERATIONS & ADMINISTRATION EXPENSES', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        ...expRows.map((r) => _buildSummaryRow('${r['account_id']} - ${r['account_name']}', _netAccountBalance(r))),
        _buildSummaryRow('Total Operating Expenses', totals['operatingExp']!, bold: true),
        const SizedBox(height: 12),
        _buildSummaryRow('Profit Before Tax', totals['profitBeforeTax']!, bold: true),
        _buildSummaryRow(taxLabel, totals['incomeTax']!, color: Colors.red.shade800),
        _buildSummaryRow(
          'Net Profit / (Loss) After Tax',
          totals['netIncome']!,
          bold: true,
          color: totals['netIncome']! >= 0 ? Colors.green.shade800 : Colors.red.shade800,
        ),
      ],
    );
  }

  // ===========================================================================
  // 13. RETAINED EARNINGS STATEMENT (MATCHES PRINT/PDF 100%)
  // ===========================================================================
  Widget _buildRetainedEarningsStatementView() {
    final inc = _computeIncomeStatementTotals();
    final netIncome = inc['netIncome']!;
    final reRows = trialBalanceRows.where((r) => r['type'] == 'Equity-Retained Earnings').toList();
    final divRows = trialBalanceRows.where((r) => r['type'] == 'Dividend' || r['type'] == 'Drawings').toList();

    final begRetained = reRows.fold(0.0, (s, r) => s + _netAccountBalance(r));
    final lessDividends = divRows.fold(0.0, (s, r) => s + _netAccountBalance(r));
    final endRetained = begRetained + netIncome - lessDividends;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...reRows.map((r) => _buildSummaryRow('${r['account_id']} - ${r['account_name']} (Beginning)', _netAccountBalance(r))),
        if (reRows.isEmpty) _buildSummaryRow('Beginning Retained Earnings', begRetained),
        _buildSummaryRow('Add: Net Profit / (Loss) After Tax for the Period', netIncome),
        ...divRows.map((r) => _buildSummaryRow('Less: ${r['account_id']} - ${r['account_name']}', _netAccountBalance(r), inBrackets: true)),
        const SizedBox(height: 8),
        _buildSummaryRow('Ending Retained Earnings', endRetained, bold: true, color: const Color(0xFF17365D)),
      ],
    );
  }

  // ===========================================================================
  // 14. STATEMENT OF FINANCIAL POSITION (CAPITAL + BRACKETED CONTRA ASSETS)
  // ===========================================================================
  Map<String, double> _computeSfpTotals(double netIncome, double taxPayable) {
    double nonCurrAssets = 0.0;
    for (final r in trialBalanceRows) {
      final t = r['type']?.toString() ?? '';
      if (t == 'Fixed Assets' || t == 'Other Assets') {
        nonCurrAssets += _netAccountBalance(r);
      } else if (t == 'Accumulated Depreciation') {
        nonCurrAssets -= _netAccountBalance(r);
      }
    }

    double currAssets = 0.0;
    for (final r in trialBalanceRows) {
      final t = r['type']?.toString() ?? '';
      if (t == 'Other Current Assets' || t == 'Inventory' || t == 'Accounts Receivable' || t == 'Cash') {
        if (_isContraAccount(r)) {
          currAssets -= _netAccountBalance(r);
        } else {
          currAssets += _netAccountBalance(r);
        }
      }
    }

    final baseCap = trialBalanceRows
        .where((r) => (r['type']?.toString() ?? '').startsWith('Equity'))
                .fold(0.0, (s, r) => s + _netAccountBalance(r));
    final drawingsAndDiv = trialBalanceRows
        .where((r) => r['type'] == 'Drawings' || r['type'] == 'Dividend')
        .fold(0.0, (s, r) => s + _netAccountBalance(r));
    final totalCap = baseCap + netIncome - drawingsAndDiv;

    final nonCurrLiab = trialBalanceRows
        .where((r) => r['type'] == 'Long Term Liabilities')
        .fold(0.0, (s, r) => s + _netAccountBalance(r));
    final currLiab = trialBalanceRows
            .where((r) => r['type'] == 'Accounts Payable' || r['type'] == 'Other Current Liabilities')
            .fold(0.0, (s, r) => s + _netAccountBalance(r)) +
        taxPayable;
    final totalLiab = nonCurrLiab + currLiab;

    return {
      'nonCurrAssets': nonCurrAssets,
      'currAssets': currAssets,
      'totalAssets': nonCurrAssets + currAssets,
      'totalCapital': totalCap,
      'nonCurrLiab': nonCurrLiab,
      'currLiab': currLiab,
      'totalLiabilities': totalLiab,
      'totalCapitalAndLiab': totalCap + totalLiab,
    };
  }

  Widget _buildStatementOfFinancialPositionView() {
    final inc = _computeIncomeStatementTotals();
    final netIncome = inc['netIncome']!;
    final taxPayable = inc['incomeTax']!;
    final sfp = _computeSfpTotals(netIncome, taxPayable);

    final nonCurrRows = trialBalanceRows
        .where((r) => r['type'] == 'Fixed Assets' || r['type'] == 'Accumulated Depreciation' || r['type'] == 'Other Assets')
        .toList();
    final currRows = trialBalanceRows
        .where((r) =>
            r['type'] == 'Other Current Assets' ||
            r['type'] == 'Inventory' ||
            r['type'] == 'Accounts Receivable' ||
            r['type'] == 'Cash')
        .toList();
    final capitalRows = trialBalanceRows.where((r) => (r['type']?.toString() ?? '').startsWith('Equity')).toList();
    final drawingsRows = trialBalanceRows.where((r) => r['type'] == 'Drawings' || r['type'] == 'Dividend').toList();
    final nonCurrLiab = trialBalanceRows.where((r) => r['type'] == 'Long Term Liabilities').toList();
    final currentLiab = trialBalanceRows
        .where((r) => r['type'] == 'Accounts Payable' || r['type'] == 'Other Current Liabilities')
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Non-Current Assets (Less Liquidity -> Higher Liquidity)',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF17365D))),
        ...nonCurrRows.map((r) {
          final isContra = r['type'] == 'Accumulated Depreciation' || _isContraAccount(r);
          return _buildSummaryRow(
            '${r['account_id']} - ${r['account_name']}',
            _netAccountBalance(r),
            inBrackets: isContra,
            color: isContra ? Colors.red.shade800 : null,
          );
        }),
        _buildSummaryRow('Total Non-Current Assets (Net Book Value)', sfp['nonCurrAssets']!, bold: true),
        const SizedBox(height: 12),

        const Text('Current Assets (Less Liquidity -> Higher Liquidity)',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF17365D))),
        ...currRows.map((r) {
          final isContra = _isContraAccount(r);
          return _buildSummaryRow(
            '${r['account_id']} - ${r['account_name']}',
            _netAccountBalance(r),
            inBrackets: isContra,
            color: isContra ? Colors.red.shade800 : null,
          );
        }),
        _buildSummaryRow('Total Current Assets', sfp['currAssets']!, bold: true),
        const SizedBox(height: 8),
        _buildSummaryRow('Total Assets', sfp['totalAssets']!, bold: true, color: const Color(0xFF17365D)),
        const SizedBox(height: 20),

        const Text('Capital', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF17365D))),
        ...capitalRows.map((r) => _buildSummaryRow('${r['account_id']} - ${r['account_name']}', _netAccountBalance(r))),
        _buildSummaryRow('Net Profit / (Loss) for the Period', netIncome),
        ...drawingsRows.map((r) => _buildSummaryRow('Less: ${r['account_id']} - ${r['account_name']}', _netAccountBalance(r), inBrackets: true)),
        _buildSummaryRow('Total Capital', sfp['totalCapital']!, bold: true),
        const SizedBox(height: 12),

        const Text('Non-Current Liabilities', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF17365D))),
        ...nonCurrLiab.map((r) => _buildSummaryRow('${r['account_id']} - ${r['account_name']}', _netAccountBalance(r))),
        _buildSummaryRow('Total Non-Current Liabilities', sfp['nonCurrLiab']!, bold: true),
        const SizedBox(height: 12),

        const Text('Current Liabilities', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF17365D))),
        ...currentLiab.map((r) => _buildSummaryRow('${r['account_id']} - ${r['account_name']}', _netAccountBalance(r))),
        if (taxPayable > 0) _buildSummaryRow('Business Income Tax Payable ($taxCategory)', taxPayable),
        _buildSummaryRow('Total Current Liabilities', sfp['currLiab']!, bold: true),
        const SizedBox(height: 8),
        _buildSummaryRow('Total Liabilities', sfp['totalLiabilities']!, bold: true),
        const SizedBox(height: 8),
        _buildSummaryRow('Total Capital & Liabilities', sfp['totalCapitalAndLiab']!, bold: true, color: const Color(0xFF17365D)),
      ],
    );
  }
    // ===========================================================================
  // 15. STATEMENT OF CASH FLOWS (ALL ACCOUNTS BREAKDOWN + FULL PDF)
  // ===========================================================================
  Map<String, dynamic> _computeCashFlowData() {
    final inc = _computeIncomeStatementTotals();
    final netIncome = inc['netIncome']!;

    final operatingItems = <Map<String, dynamic>>[];
    final investingItems = <Map<String, dynamic>>[];
    final financingItems = <Map<String, dynamic>>[];

    double operatingAdj = 0.0;
    double investingTotal = 0.0;
    double financingTotal = 0.0;

    for (final r in trialBalanceRows) {
      final type = r['type']?.toString() ?? '';
      final name = '${r['account_id']} - ${r['account_name']}';
      final dr = (r['total_debit'] as num?)?.toDouble() ?? 0.0;
      final cr = (r['total_credit'] as num?)?.toDouble() ?? 0.0;
      final change = dr - cr;

      if (type == 'Accumulated Depreciation') {
        final addBack = cr - dr;
        if (addBack.abs() > 0) {
          operatingItems.add({'label': 'Add: $name', 'amount': addBack});
          operatingAdj += addBack;
        }
      } else if (type == 'Accounts Receivable' || type == 'Inventory' || type == 'Other Current Assets') {
        final effect = -change;
        if (effect.abs() > 0) {
          operatingItems.add({'label': 'Change in $name', 'amount': effect});
          operatingAdj += effect;
        }
      } else if (type == 'Accounts Payable' || type == 'Other Current Liabilities') {
        final effect = cr - dr;
        if (effect.abs() > 0) {
          operatingItems.add({'label': 'Change in $name', 'amount': effect});
          operatingAdj += effect;
        }
      } else if (type == 'Fixed Assets' || type == 'Other Assets') {
        final effect = -change;
        if (effect.abs() > 0) {
          investingItems.add({'label': 'Purchase / Disposal of $name', 'amount': effect});
          investingTotal += effect;
        }
      } else if (type == 'Long Term Liabilities' ||
          type.startsWith('Equity') ||
          type == 'Drawings' ||
          type == 'Dividend') {
        if (type == 'Equity-Retained Earnings' || type == 'Equity-gets closed') continue;
        final effect = cr - dr;
        if (effect.abs() > 0) {
          financingItems.add({'label': 'Financing Activity: $name', 'amount': effect});
          financingTotal += effect;
        }
      }
    }

    double beginningCash = 0.0;
    double endingCash = 0.0;
    for (final r in trialBalanceRows.where((r) => r['type'] == 'Cash')) {
      final open = (r['opening_balance'] as num?)?.toDouble() ?? 0.0;
      beginningCash += open;
      endingCash += _netAccountBalance(r);
    }

    final operatingCash = netIncome + operatingAdj;
    final netCashChange = operatingCash + investingTotal + financingTotal;

    return {
      'netIncome': netIncome,
      'operatingItems': operatingItems,
      'operatingCash': operatingCash,
      'investingItems': investingItems,
      'investingTotal': investingTotal,
      'financingItems': financingItems,
      'financingTotal': financingTotal,
      'netCashChange': netCashChange,
      'beginningCash': beginningCash,
      'endingCash': endingCash,
    };
  }

  Widget _buildCashFlowStatementView() {
    final cf = _computeCashFlowData();
    final opItems = cf['operatingItems'] as List<Map<String, dynamic>>;
    final invItems = cf['investingItems'] as List<Map<String, dynamic>>;
    final finItems = cf['financingItems'] as List<Map<String, dynamic>>;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('CASH FLOWS FROM OPERATING ACTIVITIES', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        _buildSummaryRow('Net Profit / (Loss) After Tax', cf['netIncome'] as double),
        ...opItems.map((it) => _buildSummaryRow(it['label'].toString(), it['amount'] as double)),
        _buildSummaryRow('Net Cash Provided by Operating Activities', cf['operatingCash'] as double, bold: true),
        const SizedBox(height: 12),

        const Text('CASH FLOWS FROM INVESTING ACTIVITIES', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        if (invItems.isEmpty) _buildSummaryRow('No Investing Cash Flows in Period', 0.0),
        ...invItems.map((it) => _buildSummaryRow(it['label'].toString(), it['amount'] as double)),
        _buildSummaryRow('Net Cash Used in Investing Activities', cf['investingTotal'] as double, bold: true),
        const SizedBox(height: 12),

        const Text('CASH FLOWS FROM FINANCING ACTIVITIES', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        if (finItems.isEmpty) _buildSummaryRow('No Financing Cash Flows in Period', 0.0),
        ...finItems.map((it) => _buildSummaryRow(it['label'].toString(), it['amount'] as double)),
        _buildSummaryRow('Net Cash Provided by Financing Activities', cf['financingTotal'] as double, bold: true),
        const SizedBox(height: 12),

        _buildSummaryRow('Net Increase / (Decrease) in Cash & Cash Equivalents', cf['netCashChange'] as double, bold: true),
        _buildSummaryRow('Cash & Cash Equivalents at Beginning of Period', cf['beginningCash'] as double),
        _buildSummaryRow('Cash & Cash Equivalents at End of Period', cf['endingCash'] as double, bold: true, color: const Color(0xFF17365D)),
      ],
    );
  }

  // ===========================================================================
  // 16. BANK RECONCILIATION REPORT + 5-COLUMN AUTO-EXPANDING ADJUSTING ENTRY
  // ===========================================================================
  double get _adjTotalDr => adjJournalGrid.fold(0.0, (s, r) => s + (double.tryParse(r.drCtrl.text) ?? 0.0));
  double get _adjTotalCr => adjJournalGrid.fold(0.0, (s, r) => s + (double.tryParse(r.crCtrl.text) ?? 0.0));

  Widget _buildBankReconciliationReportView() {
    final latest = bankReconRows.isNotEmpty ? bankReconRows.first : null;
    final stmtBal = (latest?['statement_balance'] as num?)?.toDouble() ?? 0.0;
    final depTransit = (latest?['deposits_in_transit'] as num?)?.toDouble() ?? 0.0;
    final outChecks = (latest?['outstanding_checks'] as num?)?.toDouble() ?? 0.0;
    final bErrAdd = (latest?['bank_error_add'] as num?)?.toDouble() ?? 0.0;
    final bErrDed = (latest?['bank_error_deduct'] as num?)?.toDouble() ?? 0.0;
    final adjBank = (latest?['adjusted_bank_balance'] as num?)?.toDouble() ?? 0.0;

    final bookBal = (latest?['book_balance'] as num?)?.toDouble() ?? 0.0;
    final interest = (latest?['interest_earned'] as num?)?.toDouble() ?? 0.0;
    final nsf = (latest?['nsf_amount'] as num?)?.toDouble() ?? 0.0;
    final srvCharge = (latest?['service_charge'] as num?)?.toDouble() ?? 0.0;
    final cErr = (latest?['company_error_adjust'] as num?)?.toDouble() ?? 0.0;
    final adjBook = (latest?['adjusted_book_balance'] as num?)?.toDouble() ?? 0.0;

    final balanced = _adjTotalDr > 0 && (_adjTotalDr - _adjTotalCr).abs() < 0.01;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (latest == null)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('No Bank Reconciliation saved for this period yet. You can record 5-column adjusting entries below.'),
          )
        else ...[
          Text('Bank Account: ${latest['bank_account_id']} - ${latest['bank_name'] ?? ''} (Statement Date: ${latest['statement_date']})',
              style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
          const SizedBox(height: 10),
          const Text('BANK STATEMENT RECONCILIATION', style: TextStyle(fontWeight: FontWeight.bold)),
          _buildSummaryRow('Unadjusted Bank Statement Balance', stmtBal),
          _buildSummaryRow('Add: Deposits in Transit', depTransit),
          _buildSummaryRow('Add: Bank Error (+)', bErrAdd),
          _buildSummaryRow('Deduct: Outstanding Checks', -outChecks),
          _buildSummaryRow('Deduct: Bank Error (-)', -bErrDed),
          _buildSummaryRow('Adjusted Bank Balance', adjBank, bold: true, color: const Color(0xFF17365D)),
          const SizedBox(height: 12),
          const Text('COMPANY BOOK RECONCILIATION', style: TextStyle(fontWeight: FontWeight.bold)),
          _buildSummaryRow('Unadjusted Company Book Balance', bookBal),
          _buildSummaryRow('Add: Bank Interest / Direct Collection', interest),
          _buildSummaryRow('Add / (Deduct): Company Error Adjustment', cErr),
          _buildSummaryRow('Deduct: NSF (Bounced) Checks', -nsf),
          _buildSummaryRow('Deduct: Bank Service Charge', -srvCharge),
          _buildSummaryRow('Adjusted Book Balance', adjBook, bold: true, color: const Color(0xFF17365D)),
          _buildSummaryRow('Reconciliation Variance', (adjBank - adjBook).abs(), bold: true),
        ],
        const Divider(height: 28, thickness: 1.5),
        const Text(
          'Adjusting Journal Entry (5-Column Auto-Expanding Table)',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF17365D)),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowColor: WidgetStateProperty.all(const Color(0xFFE9EEF5)),
            columnSpacing: 10,
            columns: const [
              DataColumn(label: Text('Date')),
              DataColumn(label: Text('Acc ID')),
              DataColumn(label: Text('Account')),
              DataColumn(label: Text('Dr Balance'), numeric: true),
              DataColumn(label: Text('Cr Balance'), numeric: true),
            ],
            rows: List.generate(adjJournalGrid.length, (idx) {
              final row = adjJournalGrid[idx];
              return DataRow(
                cells: [
                                    DataCell(
                    SizedBox(
                      width: 120,
                      child: TextField(
                        controller: row.dateCtrl,
                        readOnly: true,
                        onTap: () => _pickCalendarDate(row.dateCtrl, reloadAfter: false),
                        decoration: const InputDecoration(
                          isDense: true,
                          border: OutlineInputBorder(),
                          suffixIcon: Icon(Icons.calendar_month, size: 15),
                        ),
                      ),
                    ),
                  ),
                  DataCell(
                    SizedBox(
                      width: 105,
                      child: DropdownButtonFormField<String>(
                        value: chartAccounts.any((a) => a['account_id'].toString() == row.accountId) ? row.accountId : null,
                        isExpanded: true,
                        decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                        hint: const Text('ID', style: TextStyle(fontSize: 12)),
                        items: chartAccounts.map((a) {
                          final id = a['account_id'].toString();
                          return DropdownMenuItem<String>(value: id, child: Text(id, style: const TextStyle(fontSize: 12)));
                        }).toList(),
                        onChanged: (val) {
                          if (val == null) return;
                          final m = chartAccounts.firstWhere((a) => a['account_id'].toString() == val);
                          setState(() {
                            row.accountId = val;
                            row.accountName = m['account_name'].toString();
                            if (idx == adjJournalGrid.length - 1) {
                              adjJournalGrid.add(_ReportAdjJournalRow(defaultDate: row.dateCtrl.text));
                            }
                          });
                        },
                      ),
                    ),
                  ),
                  DataCell(
                    SizedBox(
                      width: 195,
                      child: DropdownButtonFormField<String>(
                        value: chartAccounts.any((a) => a['account_id'].toString() == row.accountId) ? row.accountId : null,
                        isExpanded: true,
                        decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                        hint: const Text('Account', style: TextStyle(fontSize: 12)),
                        items: chartAccounts.map((a) {
                          final id = a['account_id'].toString();
                          return DropdownMenuItem<String>(
                            value: id,
                            child: Text(a['account_name'].toString(), overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val == null) return;
                          final m = chartAccounts.firstWhere((a) => a['account_id'].toString() == val);
                          setState(() {
                            row.accountId = val;
                            row.accountName = m['account_name'].toString();
                            if (idx == adjJournalGrid.length - 1) {
                              adjJournalGrid.add(_ReportAdjJournalRow(defaultDate: row.dateCtrl.text));
                            }
                          });
                        },
                      ),
                    ),
                  ),
                  DataCell(
                    SizedBox(
                      width: 105,
                      child: TextField(
                        controller: row.drCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => setState(() {
                          if (idx == adjJournalGrid.length - 1) {
                            adjJournalGrid.add(_ReportAdjJournalRow(defaultDate: row.dateCtrl.text));
                          }
                        }),
                        decoration: const InputDecoration(isDense: true, border: OutlineInputBorder(), hintText: '0.00'),
                      ),
                    ),
                  ),
                  DataCell(
                    SizedBox(
                      width: 105,
                      child: TextField(
                        controller: row.crCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => setState(() {
                          if (idx == adjJournalGrid.length - 1) {
                            adjJournalGrid.add(_ReportAdjJournalRow(defaultDate: row.dateCtrl.text));
                          }
                        }),
                        decoration: const InputDecoration(isDense: true, border: OutlineInputBorder(), hintText: '0.00'),
                      ),
                    ),
                  ),
                ],
              );
            }),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            OutlinedButton.icon(
              onPressed: () => setState(() {
                adjJournalGrid.add(_ReportAdjJournalRow(defaultDate: DateFormat('yyyy-MM-dd').format(DateTime.now())));
              }),
              icon: const Icon(Icons.add),
              label: const Text('Add Row (Enter)'),
            ),
            Text(
              'Dr: ${fmt.format(_adjTotalDr)} | Cr: ${fmt.format(_adjTotalCr)}',
              style: TextStyle(fontWeight: FontWeight.bold, color: balanced ? Colors.green.shade800 : Colors.red.shade800),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF17365D), foregroundColor: Colors.white),
          onPressed: !balanced ? null : _postReportAdjustingJournal,
          icon: const Icon(Icons.check),
          label: const Text('POST ADJUSTING JOURNAL ENTRY TO GENERAL LEDGER'),
        ),
      ],
    );
  }

  Future<void> _postReportAdjustingJournal() async {
    final ref = 'ADJ-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    for (final line in adjJournalGrid) {
      final dr = double.tryParse(line.drCtrl.text) ?? 0.0;
      final cr = double.tryParse(line.crCtrl.text) ?? 0.0;
      if ((line.accountId ?? '').isEmpty || (dr <= 0 && cr <= 0)) continue;
      await dbHelper.postJournalLine(
        date: line.dateCtrl.text.trim(),
        referenceNo: ref,
        accountId: line.accountId!,
        accountName: line.accountName,
        description: 'Bank Reconciliation Adjusting Entry',
        debit: dr,
        credit: cr,
        sourceType: 'AdjustingEntry',
      );
    }

    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    for (final l in adjJournalGrid) {
      l.dispose();
    }
    adjJournalGrid.clear();
    adjJournalGrid.add(_ReportAdjJournalRow(defaultDate: today));
    adjJournalGrid.add(_ReportAdjJournalRow(defaultDate: today));

    await _loadAllReportData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Adjusting Journal Entry Posted to General Ledger!')),
    );
  }

  // ===========================================================================
  // 100% UNIFIED FULL-DATA SCREEN-TO-PDF PRINT & EXPORT FOR ALL 16 REPORTS
  // ===========================================================================
  Future<void> _printOrExportCurrentReportPdf({required bool isExport}) async {
    final pdf = pw.Document();
    final tableSpec = _buildUnifiedPdfDataForCurrentReport();
    final isLandscape = selectedReport == 'Payroll Registration Sheet' || selectedReport == 'General Ledger Report';
    final isAuditReport = selectedReport.contains('Audit Report');

    final adjRowsForPdf = <List<String>>[];
    for (final r in adjJournalGrid) {
      final dr = double.tryParse(r.drCtrl.text) ?? 0.0;
      final cr = double.tryParse(r.crCtrl.text) ?? 0.0;
      if ((r.accountId ?? '').isEmpty && dr == 0 && cr == 0) continue;
      adjRowsForPdf.add([
        r.dateCtrl.text.trim(),
        r.accountId ?? '',
        r.accountName,
        dr > 0 ? fmt.format(dr) : '-',
        cr > 0 ? fmt.format(cr) : '-',
      ]);
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: isLandscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(20),
        build: (context) => [
          pw.Center(
            child: pw.Text(_companyDisplayName.toUpperCase(), style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold)),
          ),
          pw.SizedBox(height: 2),
          pw.Center(
            child: pw.Text(selectedReport, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
          ),
          pw.SizedBox(height: 2),
          pw.Center(
            child: pw.Text(_periodDisplayText, style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
          ),
          pw.Divider(thickness: 1.2),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: tableSpec['headers'] as List<String>,
            data: tableSpec['rows'] as List<List<String>>,
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: isLandscape ? 6.5 : 8.5, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF17365D)),
                        cellStyle: pw.TextStyle(fontSize: isLandscape ? 6.5 : 8.5),
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
          ),
          if (selectedReport == 'Bank Reconciliation Report' && adjRowsForPdf.isNotEmpty) ...[
            pw.SizedBox(height: 12),
            pw.Text('Adjusting Journal Entry', style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 4),
            pw.TableHelper.fromTextArray(
              headers: ['Date', 'Acc ID', 'Account', 'Dr Balance', 'Cr Balance'],
              data: adjRowsForPdf,
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8, color: PdfColors.white),
              headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF17365D)),
              cellStyle: const pw.TextStyle(fontSize: 8),
              border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
            ),
          ],
          if (isAuditReport) ...[
            pw.SizedBox(height: 14),
            pw.Text('AUDIT OPINION / NARRATIVE DETAIL:', style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 4),
            pw.Container(
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey500, width: 0.5)),
              child: pw.Text(auditNarrativeCtrl.text.trim(), style: const pw.TextStyle(fontSize: 9)),
            ),
          ],
          pw.SizedBox(height: 20),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('Prepared By: ______________________', style: const pw.TextStyle(fontSize: 9)),
                  pw.SizedBox(height: 3),
                  pw.Text('Signature: ________________________', style: const pw.TextStyle(fontSize: 9)),
                  pw.SizedBox(height: 3),
                  pw.Text('Date: ____________________________', style: const pw.TextStyle(fontSize: 9)),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('Authorized By: ____________________', style: const pw.TextStyle(fontSize: 9)),
                  pw.SizedBox(height: 3),
                  pw.Text('Signature: ________________________', style: const pw.TextStyle(fontSize: 9)),
                  pw.SizedBox(height: 3),
                  pw.Text('Date: ____________________________', style: const pw.TextStyle(fontSize: 9)),
                ],
              ),
            ],
          ),
        ],
      ),
    );

    final Uint8List bytes = await pdf.save();
    final docsDir = await getApplicationDocumentsDirectory();
    final safeName = selectedReport.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final filePath = p.join(docsDir.path, '${safeName}_${DateTime.now().millisecondsSinceEpoch}.pdf');
    final file = File(filePath);
    await file.writeAsBytes(bytes, flush: true);

    if (isExport || (!kIsWeb && Platform.isWindows)) {
      if (!kIsWeb && Platform.isWindows) {
        await Process.run('cmd', ['/c', 'start', '', filePath]);
      } else {
        await Printing.sharePdf(bytes: bytes, filename: '$safeName.pdf');
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('PDF exported to: $filePath')),
      );
    } else {
      await Printing.layoutPdf(onLayout: (_) async => bytes);
    }
  }

  Map<String, dynamic> _buildUnifiedPdfDataForCurrentReport() {
    switch (selectedReport) {
      case 'VAT Declaration Report':
        final stdS = (vatData['std_taxable_sales'] as num?)?.toDouble() ?? 0.0;
        final zeroS = (vatData['zero_rated_sales'] as num?)?.toDouble() ?? 0.0;
        final exS = (vatData['exempt_sales'] as num?)?.toDouble() ?? 0.0;
        final outV = (vatData['output_vat'] as num?)?.toDouble() ?? 0.0;
        final stdP = (vatData['std_taxable_purchases'] as num?)?.toDouble() ?? 0.0;
        final zeroP = (vatData['zero_rated_purchases'] as num?)?.toDouble() ?? 0.0;
        final exP = (vatData['exempt_purchases'] as num?)?.toDouble() ?? 0.0;
        final inV = (vatData['input_vat'] as num?)?.toDouble() ?? 0.0;
        return {
          'headers': ['Line', 'Description', 'Amount (ETB)'],
          'rows': [
            ['10', 'Standard Taxable Sales (15%)', fmt.format(stdS)],
            ['15', 'Zero-Rated Sales (0%)', fmt.format(zeroS)],
            ['20', 'Exempt Sales', fmt.format(exS)],
            ['25', 'Total Sales', fmt.format(stdS + zeroS + exS)],
            ['30', 'Output VAT Collected (15%)', fmt.format(outV)],
            ['40', 'Standard Taxable Purchases (15%)', fmt.format(stdP)],
            ['45', 'Zero-Rated Purchases (0%)', fmt.format(zeroP)],
            ['50', 'Exempt Purchases', fmt.format(exP)],
            ['55', 'Total Purchases', fmt.format(stdP + zeroP + exP)],
            ['60', 'Creditable Input VAT (15%)', fmt.format(inV)],
            ['70', 'Net VAT Payable / (Credit)', fmt.format(outV - inV)],
          ],
        };

      case 'VAT Report':
        final vatDocs = sourceDocs.where((d) => d['doc_type'] == 'Sales Invoice' || d['doc_type'] == 'Purchase Bill').toList();
        return {
          'headers': ['Date', 'Type', 'FS / Ref', 'Party Name', 'TIN', 'Category', 'Base', 'VAT'],
          'rows': vatDocs.map((d) => [
                d['doc_date']?.toString() ?? '',
                d['doc_type']?.toString() ?? '',
                '${d['fs_no'] ?? ''} / ${d['reference_no'] ?? ''}',
                d['party_name']?.toString() ?? '',
                d['party_tin']?.toString() ?? '',
                d['supply_category']?.toString() ?? '',
                fmt.format((d['base_amount'] as num?)?.toDouble() ?? 0.0),
                fmt.format((d['vat_amount'] as num?)?.toDouble() ?? 0.0),
              ]).toList(),
        };

      case 'WHT Declaration Report':
        final base3 = (whtData['base_3_pct'] as num?)?.toDouble() ?? 0.0;
        final wht3 = (whtData['wht_3_pct'] as num?)?.toDouble() ?? 0.0;
        final base30 = (whtData['base_30_pct'] as num?)?.toDouble() ?? 0.0;
        final wht30 = (whtData['wht_30_pct'] as num?)?.toDouble() ?? 0.0;
        final totalWht = (whtData['total_wht_payable'] as num?)?.toDouble() ?? 0.0;
        return {
          'headers': ['Line', 'Description', 'Amount (ETB)'],
          'rows': [
            ['10', 'Gross Payments Subject to 3% WHT', fmt.format(base3)],
            ['15', 'Withholding Tax Deducted at 3%', fmt.format(wht3)],
            ['20', 'Gross Payments Subject to 30% WHT', fmt.format(base30)],
            ['25', 'Withholding Tax Deducted at 30%', fmt.format(wht30)],
            ['30', 'Total Withholding Tax Payable', fmt.format(totalWht)],
          ],
        };

      case 'WHT Report':
        final whtDocs = sourceDocs.where((d) => ((d['wht_amount'] as num?)?.toDouble() ?? 0.0) > 0).toList();
        return {
          'headers': ['Date', 'Voucher No.', 'Supplier Name', 'TIN', 'Gross Base', 'WHT Rate', 'WHT Amount'],
          'rows': whtDocs.map((d) => [
                d['doc_date']?.toString() ?? '',
                d['reference_no']?.toString() ?? '',
                d['party_name']?.toString() ?? '',
                d['party_tin']?.toString() ?? '',
                fmt.format((d['base_amount'] as num?)?.toDouble() ?? 0.0),
                '${(d['wht_rate'] as num?)?.toDouble() ?? 0.0}%',
                fmt.format((d['wht_amount'] as num?)?.toDouble() ?? 0.0),
              ]).toList(),
        };

      case 'Income Tax & Pension Declaration Report':
        double totTaxable = 0, totEit = 0, totPc7 = 0, totPc11 = 0;
        for (final p in payrollRows) {
          totTaxable += (p['taxable_income'] as num?)?.toDouble() ?? 0.0;
          totEit += (p['income_tax'] as num?)?.toDouble() ?? 0.0;
          totPc7 += (p['employee_pension'] as num?)?.toDouble() ?? 0.0;
          totPc11 += (p['employer_pension'] as num?)?.toDouble() ?? 0.0;
        }
        return {
          'headers': ['Section / Item', 'Value / Amount (ETB)'],
          'rows': [
            ['Number of Declared Employees', '${payrollRows.length}'],
            ['Total Taxable Gross Salary', fmt.format(totTaxable)],
            ['Total Employment Income Tax Payable', fmt.format(totEit)],
            ['Employee Pension Contribution (7%)', fmt.format(totPc7)],
            ['Employer Pension Contribution (11%)', fmt.format(totPc11)],
            ['Total Pension Payable (18%)', fmt.format(totPc7 + totPc11)],
          ],
        };

      case 'VAT Audit Report':
        final salesDocs = sourceDocs.where((d) => d['doc_type'] == 'Sales Invoice').toList();
        final purchDocs = sourceDocs.where((d) => d['doc_type'] == 'Purchase Bill').toList();
        final missingFs = salesDocs.where((d) => (d['fs_no']?.toString().trim() ?? '').isEmpty).length;
        final missingTin = purchDocs.where((d) => (d['party_tin']?.toString().trim() ?? '').isEmpty).length;
        final outV = (vatData['output_vat'] as num?)?.toDouble() ?? 0.0;
        final inV = (vatData['input_vat'] as num?)?.toDouble() ?? 0.0;
        return {
          'headers': ['VAT Audit Check Item', 'Audited Value'],
          'rows': [
            ['Audited Sales Invoices Count', '${salesDocs.length}'],
            ['Audited Purchase Bills Count', '${purchDocs.length}'],
            ['Sales Invoices Missing EFD / FS Number', '$missingFs'],
            ['Purchase Bills Missing Supplier TIN', '$missingTin'],
            ['Audited Output VAT (15%)', fmt.format(outV)],
            ['Audited Input VAT (15%)', fmt.format(inV)],
            ['Audited Net VAT Payable / (Credit)', fmt.format(outV - inV)],
          ],
        };
           case 'WHT Audit Report':
        final whtDocs = sourceDocs.where((d) => ((d['wht_amount'] as num?)?.toDouble() ?? 0.0) > 0).toList();
        final missingTin = whtDocs.where((d) => (d['party_tin']?.toString().trim() ?? '').isEmpty).length;
        final wht3 = (whtData['wht_3_pct'] as num?)?.toDouble() ?? 0.0;
        final wht30 = (whtData['wht_30_pct'] as num?)?.toDouble() ?? 0.0;
        final totalWht = (whtData['total_wht_payable'] as num?)?.toDouble() ?? 0.0;
        return {
          'headers': ['WHT Audit Check Item', 'Audited Value'],
          'rows': [
            ['Audited WHT Vouchers Count', '${whtDocs.length}'],
            ['WHT Transactions Missing Supplier TIN', '$missingTin'],
            ['Audited 3% Withholding Tax', fmt.format(wht3)],
            ['Audited 30% Withholding Tax', fmt.format(wht30)],
            ['Total Audited WHT Payable', fmt.format(totalWht)],
          ],
        };

      case 'Payroll Registration Sheet':
        double sBasic = 0, sOte = 0, sTaxA = 0, sNonTaxA = 0, sOthNonTaxA = 0, sBonus = 0;
        double sGross = 0, sTaxable = 0, sEit = 0, sPc7 = 0, sOthDed = 0, sTotDed = 0, sNet = 0;
        final rows = <List<String>>[];
        for (final p in payrollRows) {
          final basic = (p['basic_salary'] as num?)?.toDouble() ?? 0.0;
          final ote = (p['overtime'] as num?)?.toDouble() ?? 0.0;
          final taxA = (p['taxable_allowance'] as num?)?.toDouble() ?? 0.0;
          final nonTaxA = (p['non_taxable_allowance'] as num?)?.toDouble() ?? 0.0;
          final othNonTaxA = (p['other_non_taxable_allowance'] as num?)?.toDouble() ?? 0.0;
          final bonus = (p['bonus'] as num?)?.toDouble() ?? 0.0;
          final gross = (p['gross_pay'] as num?)?.toDouble() ?? 0.0;
          final taxable = (p['taxable_income'] as num?)?.toDouble() ?? 0.0;
          final eit = (p['income_tax'] as num?)?.toDouble() ?? 0.0;
          final pc7 = (p['employee_pension'] as num?)?.toDouble() ?? 0.0;
          final othDed = (p['other_deductions'] as num?)?.toDouble() ?? 0.0;
          final totDed = eit + pc7 + othDed;
          final net = (p['net_pay'] as num?)?.toDouble() ?? 0.0;

          sBasic += basic;
          sOte += ote;
          sTaxA += taxA;
          sNonTaxA += nonTaxA;
          sOthNonTaxA += othNonTaxA;
          sBonus += bonus;
          sGross += gross;
          sTaxable += taxable;
          sEit += eit;
          sPc7 += pc7;
          sOthDed += othDed;
          sTotDed += totDed;
          sNet += net;

          rows.add([
            p['emp_code']?.toString() ?? '${p['employee_id'] ?? ''}',
            p['employee_name']?.toString() ?? '',
            fmt.format(basic),
            fmt.format(ote),
            fmt.format(taxA),
            fmt.format(nonTaxA),
            fmt.format(othNonTaxA),
            fmt.format(bonus),
            fmt.format(gross),
            fmt.format(taxable),
            fmt.format(eit),
            fmt.format(pc7),
            fmt.format(othDed),
            fmt.format(totDed),
            fmt.format(net),
          ]);
        }
        rows.add([
          'TOTAL',
          '${payrollRows.length} Staff',
          fmt.format(sBasic),
          fmt.format(sOte),
          fmt.format(sTaxA),
          fmt.format(sNonTaxA),
          fmt.format(sOthNonTaxA),
          fmt.format(sBonus),
          fmt.format(sGross),
          fmt.format(sTaxable),
          fmt.format(sEit),
          fmt.format(sPc7),
          fmt.format(sOthDed),
          fmt.format(sTotDed),
          fmt.format(sNet),
        ]);
        return {
          'headers': [
            'ID',
            'Name',
            'Basic',
            'OTE',
            'Tax Allow',
            'Non-Tax',
            'Oth Non-Tax',
            'Bonus',
            'Gross',
            'Taxable',
            'EIT',
            'PC 7%',
            'Oth Ded',
            'Tot Ded',
            'Net Pay',
          ],
          'rows': rows,
        };

      case 'General Ledger Report':
        final targetAccounts = selectedLedgerAccountId == 'ALL'
            ? chartAccounts
            : chartAccounts.where((a) => a['account_id']?.toString() == selectedLedgerAccountId).toList();
        final rows = <List<String>>[];
        for (final meta in targetAccounts) {
          final accId = meta['account_id']?.toString() ?? '';
          final accName = meta['account_name']?.toString() ?? '';
          final isDrNormal = _isDebitNormalAccount(meta);
          final normalLabel = isDrNormal ? 'Debit' : 'Credit';
          final beg = (meta['balance'] as num?)?.toDouble() ?? 0.0;
          final entries = journalRows.where((j) => j['account_id']?.toString() == accId).toList();
          if (entries.isEmpty && beg == 0 && selectedLedgerAccountId == 'ALL') continue;

          double tDr = 0.0, tCr = 0.0;
          for (final e in entries) {
            final dr = (e['debit'] as num?)?.toDouble() ?? 0.0;
            final cr = (e['credit'] as num?)?.toDouble() ?? 0.0;
            tDr += dr;
            tCr += cr;
            rows.add([
              e['date']?.toString() ?? '',
              e['reference_no']?.toString() ?? '-',
              accId,
              accName,
              e['description']?.toString() ?? '',
              dr > 0 ? fmt.format(dr) : '-',
              cr > 0 ? fmt.format(cr) : '-',
              normalLabel,
            ]);
          }
          final change = isDrNormal ? (tDr - tCr) : (tCr - tDr);
          final end = beg + change;
          rows.add([
            '',
            'SUMMARY',
            accId,
            'Beg: ${fmt.format(beg)}',
            'Change: ${fmt.format(change)}',
            fmt.format(tDr),
            fmt.format(tCr),
            'End: ${fmt.format(end)}',
          ]);
        }
        return {
          'headers': ['Date', 'Ref No', 'Acc ID', 'Account', 'Description', 'Dr Balance', 'Cr Balance', 'Normal Bal'],
          'rows': rows,
        };

      case 'Trial Balance':
        double sumDr = 0, sumCr = 0;
        final rows = <List<String>>[];
        for (final r in trialBalanceRows) {
          final isDrNormal = _isDebitNormalAccount(r);
          final net = _netAccountBalance(r);
          final endDr = isDrNormal ? (net >= 0 ? net : 0.0) : (net < 0 ? net.abs() : 0.0);
          final endCr = !isDrNormal ? (net >= 0 ? net : 0.0) : (net < 0 ? net.abs() : 0.0);
          sumDr += endDr;
          sumCr += endCr;
          rows.add([
            r['account_id']?.toString() ?? '',
            r['account_name']?.toString() ?? '',
            r['type']?.toString() ?? '',
            endDr > 0 ? fmt.format(endDr) : '-',
            endCr > 0 ? fmt.format(endCr) : '-',
          ]);
        }
        rows.add(['', 'TOTAL TRIAL BALANCE', '', fmt.format(sumDr), fmt.format(sumCr)]);
        return {'headers': ['Account ID', 'Account Name', 'Account Type', 'Debit Balance', 'Credit Balance'], 'rows': rows};

      case 'Comprehensive Income Statement':
        final inc = _computeIncomeStatementTotals();
        final rows = <List<String>>[];
        rows.add(['REVENUES', '']);
        for (final r in trialBalanceRows.where((r) => r['type'] == 'Income')) {
          final isContra = _isContraAccount(r);
          final amt = _netAccountBalance(r);
          rows.add(['${r['account_id']} - ${r['account_name']}', isContra ? '(${fmt.format(amt.abs())})' : fmt.format(amt)]);
        }
        rows.add(['Net Sales Revenues', fmt.format(inc['netRevenue']!)]);
        rows.add(['COST OF GOODS SOLD (COGS)', '']);
        for (final r in trialBalanceRows.where((r) => r['type'] == 'Cost of Sales')) {
          final isContra = _isContraAccount(r);
          final amt = _netAccountBalance(r);
          rows.add(['${r['account_id']} - ${r['account_name']}', isContra ? '(${fmt.format(amt.abs())})' : fmt.format(amt)]);
        }
        rows.add(['Net Cost of Goods Sold', fmt.format(inc['netCogs']!)]);
        rows.add(['Gross Profit', fmt.format(inc['grossProfit']!)]);
        rows.add(['OPERATING EXPENSES', '']);
        for (final r in trialBalanceRows.where((r) => r['type'] == 'Expenses')) {
          rows.add(['${r['account_id']} - ${r['account_name']}', fmt.format(_netAccountBalance(r))]);
        }
        rows.add(['Total Operating Expenses', fmt.format(inc['operatingExp']!)]);
        rows.add(['Profit Before Tax', fmt.format(inc['profitBeforeTax']!)]);
        rows.add(['Business Income Tax ($taxCategory)', fmt.format(inc['incomeTax']!)]);
        rows.add(['Net Profit / (Loss) After Tax', fmt.format(inc['netIncome']!)]);
        return {'headers': ['Account / Line Item', 'Amount (ETB)'], 'rows': rows};

      case 'Retained Earnings Statement':
        final inc = _computeIncomeStatementTotals();
        final netIncome = inc['netIncome']!;
        final reRows = trialBalanceRows.where((r) => r['type'] == 'Equity-Retained Earnings').toList();
        final divRows = trialBalanceRows.where((r) => r['type'] == 'Dividend' || r['type'] == 'Drawings').toList();
        final begRetained = reRows.fold(0.0, (s, r) => s + _netAccountBalance(r));
        final lessDiv = divRows.fold(0.0, (s, r) => s + _netAccountBalance(r));
        final endRetained = begRetained + netIncome - lessDiv;
        final rows = <List<String>>[
          ...reRows.map((r) => ['${r['account_id']} - ${r['account_name']} (Beginning)', fmt.format(_netAccountBalance(r))]),
          if (reRows.isEmpty) ['Beginning Retained Earnings', fmt.format(begRetained)],
          ['Add: Net Profit / (Loss) After Tax', fmt.format(netIncome)],
          ...divRows.map((r) => ['Less: ${r['account_id']} - ${r['account_name']}', '(${fmt.format(_netAccountBalance(r).abs())})']),
          ['Ending Retained Earnings', fmt.format(endRetained)],
        ];
        return {'headers': ['Retained Earnings Line Item', 'Amount (ETB)'], 'rows': rows};

      case 'Statement of Financial Position':
                final inc = _computeIncomeStatementTotals();
        final sfp = _computeSfpTotals(inc['netIncome']!, inc['incomeTax']!);
        final rows = <List<String>>[];
        rows.add(['NON-CURRENT ASSETS', '']);
        for (final r in trialBalanceRows.where((r) => r['type'] == 'Fixed Assets' || r['type'] == 'Accumulated Depreciation' || r['type'] == 'Other Assets')) {
          final isContra = r['type'] == 'Accumulated Depreciation' || _isContraAccount(r);
          final amt = _netAccountBalance(r);
          rows.add(['${r['account_id']} - ${r['account_name']}', isContra ? '(${fmt.format(amt.abs())})' : fmt.format(amt)]);
        }
        rows.add(['Total Non-Current Assets (Net Book Value)', fmt.format(sfp['nonCurrAssets']!)]);
        rows.add(['CURRENT ASSETS', '']);
        for (final r in trialBalanceRows.where((r) => r['type'] == 'Other Current Assets' || r['type'] == 'Inventory' || r['type'] == 'Accounts Receivable' || r['type'] == 'Cash')) {
          final isContra = _isContraAccount(r);
          final amt = _netAccountBalance(r);
          rows.add(['${r['account_id']} - ${r['account_name']}', isContra ? '(${fmt.format(amt.abs())})' : fmt.format(amt)]);
        }
        rows.add(['Total Current Assets', fmt.format(sfp['currAssets']!)]);
        rows.add(['Total Assets', fmt.format(sfp['totalAssets']!)]);
        rows.add(['CAPITAL', '']);
        for (final r in trialBalanceRows.where((r) => (r['type']?.toString() ?? '').startsWith('Equity'))) {
          rows.add(['${r['account_id']} - ${r['account_name']}', fmt.format(_netAccountBalance(r))]);
        }
        rows.add(['Net Profit / (Loss) for the Period', fmt.format(inc['netIncome']!)]);
        for (final r in trialBalanceRows.where((r) => r['type'] == 'Drawings' || r['type'] == 'Dividend')) {
          rows.add(['Less: ${r['account_id']} - ${r['account_name']}', '(${fmt.format(_netAccountBalance(r).abs())})']);
        }
        rows.add(['Total Capital', fmt.format(sfp['totalCapital']!)]);
        rows.add(['NON-CURRENT LIABILITIES', '']);
        for (final r in trialBalanceRows.where((r) => r['type'] == 'Long Term Liabilities')) {
          rows.add(['${r['account_id']} - ${r['account_name']}', fmt.format(_netAccountBalance(r))]);
        }
        rows.add(['Total Non-Current Liabilities', fmt.format(sfp['nonCurrLiab']!)]);
        rows.add(['CURRENT LIABILITIES', '']);
        for (final r in trialBalanceRows.where((r) => r['type'] == 'Accounts Payable' || r['type'] == 'Other Current Liabilities')) {
          rows.add(['${r['account_id']} - ${r['account_name']}', fmt.format(_netAccountBalance(r))]);
        }
        if (inc['incomeTax']! > 0) rows.add(['Business Income Tax Payable ($taxCategory)', fmt.format(inc['incomeTax']!)]);
        rows.add(['Total Current Liabilities', fmt.format(sfp['currLiab']!)]);
        rows.add(['Total Liabilities', fmt.format(sfp['totalLiabilities']!)]);
        rows.add(['Total Capital & Liabilities', fmt.format(sfp['totalCapitalAndLiab']!)]);
        return {'headers': ['Account / Section', 'Amount (ETB)'], 'rows': rows};

      case 'Statement of Cash Flows':
        final cf = _computeCashFlowData();
        final opItems = cf['operatingItems'] as List<Map<String, dynamic>>;
        final invItems = cf['investingItems'] as List<Map<String, dynamic>>;
        final finItems = cf['financingItems'] as List<Map<String, dynamic>>;
        final rows = <List<String>>[
          ['OPERATING ACTIVITIES', ''],
          ['Net Profit / (Loss) After Tax', fmt.format(cf['netIncome'] as double)],
          ...opItems.map((it) => [it['label'].toString(), fmt.format(it['amount'] as double)]),
          ['Net Cash Provided by Operating Activities', fmt.format(cf['operatingCash'] as double)],
          ['INVESTING ACTIVITIES', ''],
          ...invItems.map((it) => [it['label'].toString(), fmt.format(it['amount'] as double)]),
          ['Net Cash Used in Investing Activities', fmt.format(cf['investingTotal'] as double)],
          ['FINANCING ACTIVITIES', ''],
          ...finItems.map((it) => [it['label'].toString(), fmt.format(it['amount'] as double)]),
          ['Net Cash Provided by Financing Activities', fmt.format(cf['financingTotal'] as double)],
          ['Net Increase / (Decrease) in Cash', fmt.format(cf['netCashChange'] as double)],
          ['Cash at Beginning of Period', fmt.format(cf['beginningCash'] as double)],
          ['Cash at End of Period', fmt.format(cf['endingCash'] as double)],
        ];
        return {'headers': ['Cash Flow Activity / Account', 'Amount (ETB)'], 'rows': rows};

      case 'Bank Reconciliation Report':
        final latest = bankReconRows.isNotEmpty ? bankReconRows.first : null;
        return {
          'headers': ['Reconciliation Item', 'Amount (ETB)'],
          'rows': [
            ['Unadjusted Bank Statement Balance', fmt.format((latest?['statement_balance'] as num?)?.toDouble() ?? 0.0)],
            ['Add: Deposits in Transit', fmt.format((latest?['deposits_in_transit'] as num?)?.toDouble() ?? 0.0)],
            ['Less: Outstanding Checks', fmt.format((latest?['outstanding_checks'] as num?)?.toDouble() ?? 0.0)],
            ['Adjusted Bank Balance', fmt.format((latest?['adjusted_bank_balance'] as num?)?.toDouble() ?? 0.0)],
            ['Unadjusted Company Book Balance', fmt.format((latest?['book_balance'] as num?)?.toDouble() ?? 0.0)],
            ['Add: Bank Interest Earned', fmt.format((latest?['interest_earned'] as num?)?.toDouble() ?? 0.0)],
            ['Less: NSF & Bank Service Charge', fmt.format(((latest?['nsf_amount'] as num?)?.toDouble() ?? 0.0) + ((latest?['service_charge'] as num?)?.toDouble() ?? 0.0))],
            ['Adjusted Book Balance', fmt.format((latest?['adjusted_book_balance'] as num?)?.toDouble() ?? 0.0)],
          ],
        };

      default:
        final inc = _computeIncomeStatementTotals();
        final sfp = _computeSfpTotals(inc['netIncome']!, inc['incomeTax']!);
        return {
          'headers': ['Audit Item', 'Audited Value (ETB)'],
          'rows': [
            ['Net Sales Revenues Audited', fmt.format(inc['netRevenue']!)],
            ['Net COGS & Operating Expenses Audited', fmt.format(inc['netCogs']! + inc['operatingExp']!)],
            ['Audited Profit Before Tax', fmt.format(inc['profitBeforeTax']!)],
            ['Audited Income Tax ($taxCategory)', fmt.format(inc['incomeTax']!)],
            ['Audited Net Profit After Tax', fmt.format(inc['netIncome']!)],
            ['Audited Total Assets (Net Book Value)', fmt.format(sfp['totalAssets']!)],
            ['Audited Total Capital & Liabilities', fmt.format(sfp['totalCapitalAndLiab']!)],
          ],
        };
    }
  }
}

