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

  // Adjusting Journal controllers inside Bank Reconciliation Report
  final adjDateCtrl = TextEditingController(text: DateFormat('yyyy-MM-dd').format(DateTime.now()));
  String? adjDebitAccId;
  String? adjCreditAccId;
  final adjDescCtrl = TextEditingController(text: 'Bank Reconciliation Adjusting Entry');
  final adjAmountCtrl = TextEditingController(text: '0');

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
    'VAT & WHT Audit Report',
    'General Audit Report',
    'Payroll Registration Sheet',
    'General Ledger Report',
    'Trial Balance',
    'Comprehensive Income Statement',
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
    _loadAllReportData();
  }

  @override
  void dispose() {
    startDateCtrl.dispose();
    endDateCtrl.dispose();
    adjDateCtrl.dispose();
    adjDescCtrl.dispose();
    adjAmountCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickCalendarDate(TextEditingController controller) async {
    final initial = DateTime.tryParse(controller.text) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000, 1, 1),
      lastDate: DateTime(2050, 12, 31),
    );
    if (picked != null) {
      setState(() => controller.text = DateFormat('yyyy-MM-dd').format(picked));
      _loadAllReportData();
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
        // Multi-Year: 16+ years back for multi-year audit history
        startDateCtrl.text = '${now.year - 16}-01-01';
        endDateCtrl.text = '${now.year}-12-31';
      }
    });
    _loadAllReportData();
  }

  Future<void> _loadAllReportData() async {
    setState(() => isLoading = true);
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
   @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Financial, Tax & Audit Reports'),
        actions: [
          IconButton(
            tooltip: 'Refresh Data',
            icon: const Icon(Icons.refresh),
            onPressed: _loadAllReportData,
          ),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            onPressed: isLoading ? null : () => _printOrExportCurrentReportPdf(isExport: false),
            icon: const Icon(Icons.print, size: 18),
            label: const Text('Print / PDF', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.amber),
            onPressed: isLoading ? null : () => _printOrExportCurrentReportPdf(isExport: true),
            icon: const Icon(Icons.ios_share, size: 18),
            label: const Text('Export', style: TextStyle(fontWeight: FontWeight.bold)),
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
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildClean3LineHeader(),
                            const Divider(height: 28, thickness: 1.5),
                            _buildSelectedReportBody(),
                            const SizedBox(height: 28),
                            const Divider(thickness: 1.2),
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

  Widget _buildDualSignOffFooter() {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text('Prepared By: __________________________', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                SizedBox(height: 8),
                Text('Signature: ____________________________', style: TextStyle(fontSize: 12)),
                SizedBox(height: 8),
                Text('Date: _________________________________', style: TextStyle(fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(width: 24),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text('Authorized By: ________________________', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                SizedBox(height: 8),
                Text('Signature: ____________________________', style: TextStyle(fontSize: 12)),
                SizedBox(height: 8),
                Text('Date: _________________________________', style: TextStyle(fontSize: 12)),
              ],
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
                    labelText: 'Select Report',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  items: allReports
                      .map((r) => DropdownMenuItem<String>(value: r, child: Text(r, overflow: TextOverflow.ellipsis)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => selectedReport = val);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<String>(
                  value: taxCategory,
                  decoration: const InputDecoration(
                    labelText: 'Taxpayer Category',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  items: const [
                    DropdownMenuItem<String>(value: 'Category A', child: Text('Category A (30%)')),
                    DropdownMenuItem<String>(value: 'Category B', child: Text('Category B (2%-9%)')),
                  ],
                  onChanged: (val) {
                    if (val != null) setState(() => taxCategory = val);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: startDateCtrl,
                  readOnly: true,
                  onTap: () => _pickCalendarDate(startDateCtrl),
                  decoration: InputDecoration(
                    labelText: 'From Date',
                    filled: true,
                    fillColor: Colors.white,
                    border: const OutlineInputBorder(),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.calendar_month, size: 20),
                      onPressed: () => _pickCalendarDate(startDateCtrl),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  controller: endDateCtrl,
                  readOnly: true,
                  onTap: () => _pickCalendarDate(endDateCtrl),
                  decoration: InputDecoration(
                    labelText: 'To Date',
                    filled: true,
                    fillColor: Colors.white,
                    border: const OutlineInputBorder(),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.calendar_month, size: 20),
                      onPressed: () => _pickCalendarDate(endDateCtrl),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'Monthly', label: Text('Monthly', style: TextStyle(fontSize: 12))),
                  ButtonSegment(value: 'Annually', label: Text('Annually', style: TextStyle(fontSize: 12))),
                  ButtonSegment(value: 'Multi-Year', label: Text('Multi-Year (15+ Yrs)', style: TextStyle(fontSize: 11))),
                ],
                selected: {selectedPeriodMode},
                onSelectionChanged: (set) => _applyPeriodPreset(set.first),
              ),
            ],
          ),
          if (selectedReport == 'General Ledger Report') ...[
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: selectedLedgerAccountId,
              decoration: const InputDecoration(
                labelText: 'Filter by Account ID No.',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              items: [
                const DropdownMenuItem<String>(value: 'ALL', child: Text('All Accounts')),
                ...chartAccounts.map((acc) {
                  final id = acc['account_id'].toString();
                  final name = acc['account_name'].toString();
                  return DropdownMenuItem<String>(value: id, child: Text('$id - $name'));
                }),
              ],
              onChanged: (val) {
                if (val != null) setState(() => selectedLedgerAccountId = val);
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildClean3LineHeader() {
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
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.black87),
        ),
        const SizedBox(height: 4),
        Text(
          _periodDisplayText,
          textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, color: Colors.black54, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  Widget _buildSummaryRow(String label, double amount, {bool bold = false, Color? color}) {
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
            fmt.format(amount),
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
      case 'VAT & WHT Audit Report':
        return _buildVatAndWhtAuditView();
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

  // ===========================================================================
  // 1. VAT DECLARATION REPORT (OUTPUT VAT & INPUT VAT FULL BREAKDOWN)
  // ===========================================================================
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
        const SizedBox(height: 6),
        _buildSummaryRow('10. Standard Taxable Sales (15%)', stdSales),
        _buildSummaryRow('15. Zero-Rated Sales (0%)', zeroSales),
        _buildSummaryRow('20. Exempt Sales', exemptSales),
        _buildSummaryRow('25. Total Sales', stdSales + zeroSales + exemptSales, bold: true),
        _buildSummaryRow('30. Output VAT Collected (15%)', outputVat, bold: true),
        const SizedBox(height: 16),
        const Text('SECTION B: INPUT VAT (PURCHASES & EXPENSES)', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        const SizedBox(height: 6),
        _buildSummaryRow('40. Standard Taxable Purchases (15%)', stdPurch),
        _buildSummaryRow('45. Zero-Rated Purchases (0%)', zeroPurch),
        _buildSummaryRow('50. Exempt Purchases', exemptPurch),
        _buildSummaryRow('55. Total Purchases', stdPurch + zeroPurch + exemptPurch, bold: true),
        _buildSummaryRow('60. Creditable Input VAT (15%)', inputVat, bold: true),
        const SizedBox(height: 16),
        const Text('SECTION C: NET VAT SETTLEMENT', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        const SizedBox(height: 6),
        _buildSummaryRow(
          netVat >= 0 ? '70. Net VAT Payable' : '75. Net VAT Credit Carried Forward',
          netVat.abs(),
          bold: true,
          color: netVat >= 0 ? Colors.red.shade800 : Colors.green.shade800,
        ),
      ],
    );
  }
    // ===========================================================================
  // 2. VAT REPORT (MONTHLY, ANNUALLY & MULTI-YEAR)
  // ===========================================================================
  Widget _buildVatReportView() {
    final vatDocs = sourceDocs.where((d) {
      final type = d['doc_type']?.toString() ?? '';
      return type == 'Sales Invoice' || type == 'Purchase Bill';
    }).toList();

    if (vatDocs.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: Text('No VAT transactions found for the selected period.')),
      );
    }

    final isMultiYear = selectedPeriodMode == 'Multi-Year';
    final Map<String, Map<String, double>> grouped = {};
    for (final d in vatDocs) {
      final date = d['doc_date']?.toString() ?? '';
      final key = isMultiYear && date.length >= 4
          ? date.substring(0, 4)
          : (date.length >= 7 ? date.substring(0, 7) : 'Unknown');
      grouped.putIfAbsent(key, () => {'sales': 0.0, 'outVat': 0.0, 'purch': 0.0, 'inVat': 0.0});
      final base = (d['base_amount'] as num?)?.toDouble() ?? 0.0;
      final vat = (d['vat_amount'] as num?)?.toDouble() ?? 0.0;
      if (d['doc_type'] == 'Sales Invoice') {
        grouped[key]!['sales'] = grouped[key]!['sales']! + base;
        grouped[key]!['outVat'] = grouped[key]!['outVat']! + vat;
      } else {
        grouped[key]!['purch'] = grouped[key]!['purch']! + base;
        grouped[key]!['inVat'] = grouped[key]!['inVat']! + vat;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowColor: WidgetStateProperty.all(const Color(0xFFE9EEF5)),
            columns: [
              DataColumn(label: Text(isMultiYear ? 'Year' : 'Month (YYYY-MM)')),
              const DataColumn(label: Text('Total Sales'), numeric: true),
              const DataColumn(label: Text('Output VAT'), numeric: true),
              const DataColumn(label: Text('Total Purchases'), numeric: true),
              const DataColumn(label: Text('Input VAT'), numeric: true),
              const DataColumn(label: Text('Net VAT'), numeric: true),
            ],
            rows: grouped.entries.map((e) {
              final net = e.value['outVat']! - e.value['inVat']!;
              return DataRow(cells: [
                DataCell(Text(e.key, style: const TextStyle(fontWeight: FontWeight.bold))),
                DataCell(Text(fmt.format(e.value['sales']!))),
                DataCell(Text(fmt.format(e.value['outVat']!))),
                DataCell(Text(fmt.format(e.value['purch']!))),
                DataCell(Text(fmt.format(e.value['inVat']!))),
                DataCell(Text(fmt.format(net), style: const TextStyle(fontWeight: FontWeight.bold))),
              ]);
            }).toList(),
          ),
        ),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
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
            rows: vatDocs.map((d) {
              return DataRow(cells: [
                DataCell(Text(d['doc_date']?.toString() ?? '')),
                DataCell(Text(d['doc_type']?.toString() ?? '')),
                DataCell(Text('${d['fs_no'] ?? ''} / ${d['reference_no'] ?? ''}')),
                DataCell(Text(d['party_name']?.toString() ?? '')),
                DataCell(Text(d['party_tin']?.toString() ?? '')),
                DataCell(Text(d['supply_category']?.toString() ?? '')),
                DataCell(Text(fmt.format((d['base_amount'] as num?)?.toDouble() ?? 0.0))),
                DataCell(Text(fmt.format((d['vat_amount'] as num?)?.toDouble() ?? 0.0))),
              ]);
            }).toList(),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // 3. WHT DECLARATION REPORT
  // ===========================================================================
  Widget _buildWhtDeclarationView() {
    final base3 = (whtData['base_3_pct'] as num?)?.toDouble() ?? 0.0;
    final wht3 = (whtData['wht_3_pct'] as num?)?.toDouble() ?? 0.0;
    final base30 = (whtData['base_30_pct'] as num?)?.toDouble() ?? 0.0;
    final wht30 = (whtData['wht_30_pct'] as num?)?.toDouble() ?? 0.0;
    final baseOther = (whtData['base_other_pct'] as num?)?.toDouble() ?? 0.0;
    final whtOther = (whtData['wht_other_pct'] as num?)?.toDouble() ?? 0.0;
    final totalWht = (whtData['total_wht_payable'] as num?)?.toDouble() ?? 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('SECTION A: 3% WITHHOLDING TAX (LICENSED & TIN SUPPLIERS)', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        _buildSummaryRow('10. Gross Payments Subject to 3% WHT', base3),
        _buildSummaryRow('15. Withholding Tax Deducted at 3%', wht3, bold: true),
        const SizedBox(height: 14),
        const Text('SECTION B: 30% WITHHOLDING TAX (UNLICENSED / NO-TIN SUPPLIERS)', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        _buildSummaryRow('20. Gross Payments Subject to 30% WHT', base30),
        _buildSummaryRow('25. Withholding Tax Deducted at 30%', wht30, bold: true),
        if (whtOther > 0) ...[
          const SizedBox(height: 14),
          _buildSummaryRow('28. Other WHT Payments Base', baseOther),
          _buildSummaryRow('29. Other WHT Deducted', whtOther, bold: true),
        ],
        const SizedBox(height: 14),
        _buildSummaryRow('30. Total Withholding Tax Payable', totalWht, bold: true, color: Colors.red.shade800),
      ],
    );
  }

  // ===========================================================================
  // 4. WHT REPORT
  // ===========================================================================
  Widget _buildWhtReportView() {
    final whtDocs = sourceDocs.where((d) => ((d['wht_amount'] as num?)?.toDouble() ?? 0.0) > 0).toList();
    if (whtDocs.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: Text('No Withholding Tax transactions found for the selected period.')),
      );
    }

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
        rows: whtDocs.map((d) {
          return DataRow(cells: [
            DataCell(Text(d['doc_date']?.toString() ?? '')),
            DataCell(Text(d['reference_no']?.toString() ?? '')),
            DataCell(Text(d['party_name']?.toString() ?? '')),
            DataCell(Text(d['party_tin']?.toString() ?? '')),
            DataCell(Text(fmt.format((d['base_amount'] as num?)?.toDouble() ?? 0.0))),
            DataCell(Text('${(d['wht_rate'] as num?)?.toDouble() ?? 0.0}%')),
            DataCell(Text(fmt.format((d['wht_amount'] as num?)?.toDouble() ?? 0.0), style: const TextStyle(fontWeight: FontWeight.bold))),
          ]);
        }).toList(),
      ),
    );
  }

  // ===========================================================================
  // 5. INCOME TAX & PENSION DECLARATION REPORT
  // ===========================================================================
  Widget _buildIncomeTaxAndPensionDeclarationView() {
    double totalTaxableGross = 0.0;
    double totalEit = 0.0;
    double totalEmpPension = 0.0;
    double totalCompPension = 0.0;

    for (final p in payrollRows) {
      totalTaxableGross += (p['taxable_income'] as num?)?.toDouble() ?? 0.0;
      totalEit += (p['income_tax'] as num?)?.toDouble() ?? 0.0;
      totalEmpPension += (p['employee_pension'] as num?)?.toDouble() ?? 0.0;
      totalCompPension += (p['employer_pension'] as num?)?.toDouble() ?? 0.0;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('SECTION A: EMPLOYMENT INCOME TAX DECLARATION', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        const SizedBox(height: 6),
        _buildSummaryRow('Number of Declared Employees', payrollRows.length.toDouble()),
        _buildSummaryRow('Total Taxable Gross Salary', totalTaxableGross, bold: true),
        _buildSummaryRow('Total Employment Income Tax Payable', totalEit, bold: true, color: Colors.red.shade800),
        const SizedBox(height: 16),
        const Text('SECTION B: PENSION CONTRIBUTION DECLARATION', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        const SizedBox(height: 6),
        _buildSummaryRow('Employee Pension Contribution (7%)', totalEmpPension),
        _buildSummaryRow('Employer Pension Contribution (11%)', totalCompPension),
        _buildSummaryRow('Total Pension Contribution Payable (18%)', totalEmpPension + totalCompPension, bold: true, color: const Color(0xFF17365D)),
      ],
    );
  }

  // ===========================================================================
    // 6 & 7. VAT & WHT AUDIT REPORT + GENERAL AUDIT REPORT
  // ===========================================================================
  Widget _buildVatAndWhtAuditView() {
    final salesDocs = sourceDocs.where((d) => d['doc_type'] == 'Sales Invoice').toList();
    final purchDocs = sourceDocs.where((d) => d['doc_type'] == 'Purchase Bill').toList();
    final missingFs = salesDocs.where((d) => (d['fs_no']?.toString().trim() ?? '').isEmpty).length;
    final missingTin = purchDocs.where((d) => (d['party_tin']?.toString().trim() ?? '').isEmpty).length;
    final outVat = (vatData['output_vat'] as num?)?.toDouble() ?? 0.0;
    final inVat = (vatData['input_vat'] as num?)?.toDouble() ?? 0.0;
    final totalWht = (whtData['total_wht_payable'] as num?)?.toDouble() ?? 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSummaryRow('Audited Sales Invoices Count', salesDocs.length.toDouble()),
        _buildSummaryRow('Audited Purchase Bills Count', purchDocs.length.toDouble()),
        _buildSummaryRow('Sales Missing EFD / FS Number', missingFs.toDouble(),
            color: missingFs > 0 ? Colors.red.shade800 : Colors.green.shade800),
        _buildSummaryRow('Purchases Missing Vendor TIN', missingTin.toDouble(),
            color: missingTin > 0 ? Colors.red.shade800 : Colors.green.shade800),
        _buildSummaryRow('Audited Output VAT', outVat, bold: true),
        _buildSummaryRow('Audited Input VAT', inVat, bold: true),
        _buildSummaryRow('Net VAT Payable / (Credit)', outVat - inVat, bold: true),
        _buildSummaryRow('Audited Withholding Tax Payable', totalWht, bold: true),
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
        _buildSummaryRow('Total Revenues Audited', inc['revenue']!),
        _buildSummaryRow('Total COGS & Expenses Audited', inc['cogs']! + inc['operatingExp']!),
        _buildSummaryRow('Audited Profit Before Tax', inc['profitBeforeTax']!),
        _buildSummaryRow('Audited Tax Expense ($taxCategory)', inc['incomeTax']!),
        _buildSummaryRow('Audited Net Profit After Tax', inc['netIncome']!, bold: true),
        const SizedBox(height: 12),
        const Text('3. STATEMENT OF FINANCIAL POSITION AUDIT', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        _buildSummaryRow('Audited Total Assets', sfp['totalAssets']!),
        _buildSummaryRow('Audited Total Capital & Liabilities', sfp['totalCapitalAndLiab']!),
        _buildSummaryRow(
          sfpBalanced ? 'Statement of Financial Position: BALANCED' : 'Statement of Financial Position: VARIANCE',
          (sfp['totalAssets']! - sfp['totalCapitalAndLiab']!).abs(),
          bold: true,
          color: sfpBalanced ? Colors.green.shade800 : Colors.red.shade800,
        ),
      ],
    );
  }
    // ===========================================================================
  // 8. PAYROLL REGISTRATION SHEET (15 COLUMNS + TOTAL ROW)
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
  // 9. GENERAL LEDGER REPORT
  // ===========================================================================
  Widget _buildGeneralLedgerView() {
    final filtered = selectedLedgerAccountId == 'ALL'
        ? journalRows
        : journalRows.where((j) => j['account_id']?.toString() == selectedLedgerAccountId).toList();

    if (filtered.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: Text('No General Ledger entries found for the selected period.')),
      );
    }

    final Map<String, List<Map<String, dynamic>>> grouped = {};
    for (final j in filtered) {
      final id = j['account_id']?.toString() ?? 'Unknown';
      grouped.putIfAbsent(id, () => []).add(j);
    }

    final sortedIds = grouped.keys.toList()..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: sortedIds.map((accId) {
        final entries = grouped[accId]!;
        final meta = chartAccounts.firstWhere(
          (a) => a['account_id']?.toString() == accId,
          orElse: () => {'account_name': entries.first['account_name'] ?? '', 'type': '', 'balance': 0.0},
        );
        final accType = meta['type']?.toString() ?? '';
        final isDebitNormal = accType.contains('Asset') ||
            accType == 'Expense' ||
            accType == 'COGS' ||
            accType == 'Drawings' ||
            accType == 'Dividend';
        double running = (meta['balance'] as num?)?.toDouble() ?? 0.0;

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(8)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                color: const Color(0xFFE9EEF5),
                child: Text('$accId - ${meta['account_name']}', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: const [
                    DataColumn(label: Text('Date')),
                    DataColumn(label: Text('Description')),
                    DataColumn(label: Text('Debit'), numeric: true),
                    DataColumn(label: Text('Credit'), numeric: true),
                    DataColumn(label: Text('Balance'), numeric: true),
                  ],
                  rows: entries.map((e) {
                    final dr = (e['debit'] as num?)?.toDouble() ?? 0.0;
                    final cr = (e['credit'] as num?)?.toDouble() ?? 0.0;
                    running += isDebitNormal ? (dr - cr) : (cr - dr);
                    return DataRow(cells: [
                      DataCell(Text(e['date']?.toString() ?? '')),
                      DataCell(Text(e['description']?.toString() ?? '')),
                      DataCell(Text(dr > 0 ? fmt.format(dr) : '-')),
                      DataCell(Text(cr > 0 ? fmt.format(cr) : '-')),
                                            DataCell(Text(fmt.format(running), style: const TextStyle(fontWeight: FontWeight.bold))),
                    ]);
                  }).toList(),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // ===========================================================================
  // 10. TRIAL BALANCE (4 COLUMNS: ACCOUNT ID, ACCOUNT NAME, DEBIT, CREDIT)
  // ===========================================================================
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
      final type = r['type']?.toString() ?? '';
      final open = (r['opening_balance'] as num?)?.toDouble() ?? 0.0;
      final dr = (r['total_debit'] as num?)?.toDouble() ?? 0.0;
      final cr = (r['total_credit'] as num?)?.toDouble() ?? 0.0;

      final isDebitNormal = type.contains('Asset') ||
          type == 'Expense' ||
          type == 'COGS' ||
          type == 'Drawings' ||
          type == 'Dividend';
      final net = isDebitNormal ? (open + dr - cr) : (open + cr - dr);

      final endingDr = isDebitNormal ? (net >= 0 ? net : 0.0) : (net < 0 ? net.abs() : 0.0);
      final endingCr = !isDebitNormal ? (net >= 0 ? net : 0.0) : (net < 0 ? net.abs() : 0.0);

      sumDebit += endingDr;
      sumCredit += endingCr;

      rows.add(DataRow(cells: [
        DataCell(Text(r['account_id']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.bold))),
        DataCell(Text(r['account_name']?.toString() ?? '')),
        DataCell(Text(endingDr > 0 ? fmt.format(endingDr) : '-')),
        DataCell(Text(endingCr > 0 ? fmt.format(endingCr) : '-')),
      ]));
    }

    rows.add(DataRow(
      color: WidgetStateProperty.all(const Color(0xFFF1F5F9)),
      cells: [
        const DataCell(Text('')),
        const DataCell(Text('TOTAL TRIAL BALANCE', style: TextStyle(fontWeight: FontWeight.bold))),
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
          DataColumn(label: Text('Debit Balance'), numeric: true),
          DataColumn(label: Text('Credit Balance'), numeric: true),
        ],
        rows: rows,
      ),
    );
  }

  // ===========================================================================
  // 11. COMPREHENSIVE INCOME STATEMENT (WITH AUTO COGS & LINKED REVENUES)
  // ===========================================================================
  Map<String, double> _computeIncomeStatementTotals() {
    double totalRevenue = 0.0;
    double totalCogs = 0.0;
    double totalOperatingExp = 0.0;

    for (final r in trialBalanceRows) {
      final type = r['type']?.toString() ?? '';
      final open = (r['opening_balance'] as num?)?.toDouble() ?? 0.0;
      final dr = (r['total_debit'] as num?)?.toDouble() ?? 0.0;
      final cr = (r['total_credit'] as num?)?.toDouble() ?? 0.0;

      if (type == 'Revenue') {
        totalRevenue += (open + cr - dr);
      } else if (type == 'COGS') {
        totalCogs += (open + dr - cr);
      } else if (type == 'Expense') {
        totalOperatingExp += (open + dr - cr);
      }
    }

    final grossProfit = totalRevenue - totalCogs;
    final profitBeforeTax = grossProfit - totalOperatingExp;
    final incomeTax = DatabaseHelper.calculateBusinessIncomeTax(
      taxCategory: taxCategory,
      grossTurnover: totalRevenue,
      profitBeforeTax: profitBeforeTax,
    );
    final netIncome = profitBeforeTax - incomeTax;

    return {
      'revenue': totalRevenue,
      'cogs': totalCogs,
      'grossProfit': grossProfit,
      'operatingExp': totalOperatingExp,
      'profitBeforeTax': profitBeforeTax,
      'incomeTax': incomeTax,
      'netIncome': netIncome,
    };
  }

  Widget _buildComprehensiveIncomeStatementView() {
    final totals = _computeIncomeStatementTotals();
    final revRows = trialBalanceRows.where((r) => r['type'] == 'Revenue').toList();
    final cogsRows = trialBalanceRows.where((r) => r['type'] == 'COGS').toList();
    final expRows = trialBalanceRows.where((r) => r['type'] == 'Expense').toList();

    final taxLabel = taxCategory == 'Category B'
        ? 'Business Income Tax (Category B: 2% - 9% of Total Revenues)'
        : 'Business Profit Tax (Category A: 30% of Profit Before Tax)';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('REVENUES', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        ...revRows.map((r) {
          final amt = ((r['opening_balance'] as num?)?.toDouble() ?? 0.0) +
              ((r['total_credit'] as num?)?.toDouble() ?? 0.0) -
              ((r['total_debit'] as num?)?.toDouble() ?? 0.0);
          return _buildSummaryRow('${r['account_id']} - ${r['account_name']}', amt);
        }),
        _buildSummaryRow('Total Revenues', totals['revenue']!, bold: true),
        const SizedBox(height: 12),
        const Text('COST OF GOODS SOLD (COGS)', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        ...cogsRows.map((r) {
          final amt = ((r['opening_balance'] as num?)?.toDouble() ?? 0.0) +
              ((r['total_debit'] as num?)?.toDouble() ?? 0.0) -
              ((r['total_credit'] as num?)?.toDouble() ?? 0.0);
          return _buildSummaryRow('${r['account_id']} - ${r['account_name']}', amt);
        }),
        _buildSummaryRow('Total Cost of Goods Sold', totals['cogs']!, bold: true),
        _buildSummaryRow('Gross Profit', totals['grossProfit']!, bold: true, color: const Color(0xFF17365D)),
        const SizedBox(height: 12),
        const Text('OPERATIONS & ADMINISTRATION EXPENSES', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        ...expRows.map((r) {
          final amt = ((r['opening_balance'] as num?)?.toDouble() ?? 0.0) +
              ((r['total_debit'] as num?)?.toDouble() ?? 0.0) -
              ((r['total_credit'] as num?)?.toDouble() ?? 0.0);
          return _buildSummaryRow('${r['account_id']} - ${r['account_name']}', amt);
        }),
        _buildSummaryRow('Total Operations & Administration Expenses', totals['operatingExp']!, bold: true),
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
  // 12. STATEMENT OF FINANCIAL POSITION (3 EQUITY TYPES + DIVIDEND)
  // ===========================================================================
  Map<String, double> _computeSfpTotals(double netIncome, double taxPayable) {
    double calcDr(Map<String, dynamic> r) =>
        ((r['opening_balance'] as num?)?.toDouble() ?? 0.0) +
        ((r['total_debit'] as num?)?.toDouble() ?? 0.0) -
        ((r['total_credit'] as num?)?.toDouble() ?? 0.0);
    double calcCr(Map<String, dynamic> r) =>
        ((r['opening_balance'] as num?)?.toDouble() ?? 0.0) +
        ((r['total_credit'] as num?)?.toDouble() ?? 0.0) -
        ((r['total_debit'] as num?)?.toDouble() ?? 0.0);

    final nonCurrAssets = trialBalanceRows.where((r) => r['type'] == 'Non-Current Asset').fold(0.0, (s, r) => s + calcDr(r));
    final currAssets = trialBalanceRows.where((r) => r['type'] == 'Current Asset').fold(0.0, (s, r) => s + calcDr(r));
    final baseCap = trialBalanceRows.where((r) => (r['type']?.toString() ?? '').startsWith('Equity')).fold(0.0, (s, r) => s + calcCr(r));
    final drawingsAndDiv = trialBalanceRows
        .where((r) => r['type'] == 'Drawings' || r['type'] == 'Dividend')
        .fold(0.0, (s, r) => s + calcDr(r));
    final totalCap = baseCap + netIncome - drawingsAndDiv;
    final nonCurrLiab = trialBalanceRows.where((r) => r['type'] == 'Non-Current Liability').fold(0.0, (s, r) => s + calcCr(r));
    final currLiab = trialBalanceRows.where((r) => r['type'] == 'Current Liability').fold(0.0, (s, r) => s + calcCr(r)) + taxPayable;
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

    double calcDr(Map<String, dynamic> r) =>
        ((r['opening_balance'] as num?)?.toDouble() ?? 0.0) +
        ((r['total_debit'] as num?)?.toDouble() ?? 0.0) -
        ((r['total_credit'] as num?)?.toDouble() ?? 0.0);
    double calcCr(Map<String, dynamic> r) =>
        ((r['opening_balance'] as num?)?.toDouble() ?? 0.0) +
        ((r['total_credit'] as num?)?.toDouble() ?? 0.0) -
               ((r['total_debit'] as num?)?.toDouble() ?? 0.0);

    final nonCurrAssets = trialBalanceRows.where((r) => r['type'] == 'Non-Current Asset').toList();
    final currAssets = trialBalanceRows.where((r) => r['type'] == 'Current Asset').toList();
    final equityRows = trialBalanceRows.where((r) => (r['type']?.toString() ?? '').startsWith('Equity')).toList();
    final drawingsRows = trialBalanceRows.where((r) => r['type'] == 'Drawings' || r['type'] == 'Dividend').toList();
    final nonCurrLiab = trialBalanceRows.where((r) => r['type'] == 'Non-Current Liability').toList();
    final currentLiab = trialBalanceRows.where((r) => r['type'] == 'Current Liability').toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Non-Current Assets', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF17365D))),
        ...nonCurrAssets.map((r) => _buildSummaryRow('${r['account_id']} - ${r['account_name']}', calcDr(r))),
        _buildSummaryRow('Total Non-Current Assets', sfp['nonCurrAssets']!, bold: true),
        const SizedBox(height: 12),

        const Text('Current Assets', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF17365D))),
        ...currAssets.map((r) => _buildSummaryRow('${r['account_id']} - ${r['account_name']}', calcDr(r))),
        _buildSummaryRow('Total Current Assets', sfp['currAssets']!, bold: true),
        const SizedBox(height: 8),
        _buildSummaryRow('Total Assets', sfp['totalAssets']!, bold: true, color: const Color(0xFF17365D)),
        const SizedBox(height: 20),

        const Text('Capital & Equity', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF17365D))),
        ...equityRows.map((r) => _buildSummaryRow('${r['account_id']} - ${r['account_name']}', calcCr(r))),
        _buildSummaryRow('Net Profit / (Loss) for the Period', netIncome),
        ...drawingsRows.map((r) => _buildSummaryRow('Less: ${r['account_name']}', -calcDr(r))),
        _buildSummaryRow('Total Capital & Equity', sfp['totalCapital']!, bold: true),
        const SizedBox(height: 12),

        const Text('Non-Current Liabilities', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF17365D))),
        ...nonCurrLiab.map((r) => _buildSummaryRow('${r['account_id']} - ${r['account_name']}', calcCr(r))),
        _buildSummaryRow('Total Non-Current Liabilities', sfp['nonCurrLiab']!, bold: true),
        const SizedBox(height: 12),

        const Text('Current Liabilities', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF17365D))),
        ...currentLiab.map((r) => _buildSummaryRow('${r['account_id']} - ${r['account_name']}', calcCr(r))),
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
  // 13. STATEMENT OF CASH FLOWS
  // ===========================================================================
  Widget _buildCashFlowStatementView() {
    final inc = _computeIncomeStatementTotals();
    final netIncome = inc['netIncome']!;

    double depAddBack = 0.0;
    double investingCash = 0.0;
    double financingCash = 0.0;

    for (final j in journalRows) {
      final src = j['source_type']?.toString() ?? '';
      final dr = (j['debit'] as num?)?.toDouble() ?? 0.0;
      final cr = (j['credit'] as num?)?.toDouble() ?? 0.0;
      final desc = (j['description']?.toString() ?? '').toLowerCase();

      if (src == 'Depreciation' || desc.contains('depreciation')) {
        depAddBack += dr;
      } else if (src == 'FixedAsset' || desc.contains('asset purchase')) {
        investingCash -= dr;
      } else if (src == 'Capital' || src == 'Loan' || desc.contains('capital') || desc.contains('loan')) {
        financingCash += (cr - dr);
      }
    }

    final operatingCash = netIncome + depAddBack;
    final netChange = operatingCash + investingCash + financingCash;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('OPERATING ACTIVITIES', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        _buildSummaryRow('Net Profit / (Loss) After Tax', netIncome),
        _buildSummaryRow('Add: Depreciation Expense', depAddBack),
        _buildSummaryRow('Net Cash Provided by Operating Activities', operatingCash, bold: true),
        const SizedBox(height: 12),
        const Text('INVESTING ACTIVITIES', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        _buildSummaryRow('Acquisition of Fixed Assets', investingCash),
        _buildSummaryRow('Net Cash Used in Investing Activities', investingCash, bold: true),
        const SizedBox(height: 12),
        const Text('FINANCING ACTIVITIES', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        _buildSummaryRow('Capital Contributions & Long-Term Loans', financingCash),
        _buildSummaryRow('Net Cash Provided by Financing Activities', financingCash, bold: true),
        const SizedBox(height: 12),
        _buildSummaryRow('NET INCREASE / (DECREASE) IN CASH', netChange, bold: true, color: const Color(0xFF17365D)),
      ],
    );
  }

  // ===========================================================================
  // 14. BANK RECONCILIATION REPORT + DIRECT ADJUSTING JOURNAL ENTRY
  // ===========================================================================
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (latest == null)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('No Bank Reconciliation saved for this period yet. You can record adjusting entries below.'),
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
          'Record Bank Reconciliation Adjusting Journal Entry',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF17365D)),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: adjDateCtrl,
                readOnly: true,
                onTap: () => _pickCalendarDate(adjDateCtrl),
                decoration: const InputDecoration(
                  labelText: 'Adjustment Date',
                  border: OutlineInputBorder(),
                  suffixIcon: Icon(Icons.calendar_month),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: adjAmountCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Amount (ETB)', border: OutlineInputBorder()),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                value: chartAccounts.any((a) => a['account_id'].toString() == adjDebitAccId) ? adjDebitAccId : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Debit Account ID', border: OutlineInputBorder()),
                items: chartAccounts.map((a) {
                  final id = a['account_id'].toString();
                  return DropdownMenuItem<String>(value: id, child: Text('$id - ${a['account_name']}', overflow: TextOverflow.ellipsis));
                }).toList(),
                onChanged: (v) => setState(() => adjDebitAccId = v),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: DropdownButtonFormField<String>(
                value: chartAccounts.any((a) => a['account_id'].toString() == adjCreditAccId) ? adjCreditAccId : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Credit Account ID', border: OutlineInputBorder()),
                items: chartAccounts.map((a) {
                  final id = a['account_id'].toString();
                  return DropdownMenuItem<String>(value: id, child: Text('$id - ${a['account_name']}', overflow: TextOverflow.ellipsis));
                }).toList(),
                onChanged: (v) => setState(() => adjCreditAccId = v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: adjDescCtrl,
          decoration: const InputDecoration(labelText: 'Adjusting Entry Description', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 10),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF17365D), foregroundColor: Colors.white),
          onPressed: _postBankAdjustingJournal,
          icon: const Icon(Icons.check),
          label: const Text('POST ADJUSTING JOURNAL ENTRY'),
        ),
      ],
    );
  }

  Future<void> _postBankAdjustingJournal() async {
    final amt = double.tryParse(adjAmountCtrl.text) ?? 0.0;
    if (amt <= 0 || (adjDebitAccId ?? '').isEmpty || (adjCreditAccId ?? '').isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select Debit Account, Credit Account and valid Amount.')),
      );
      return;
    }
    final drMeta = chartAccounts.firstWhere((a) => a['account_id'].toString() == adjDebitAccId);
    final crMeta = chartAccounts.firstWhere((a) => a['account_id'].toString() == adjCreditAccId);

    await dbHelper.postJournalLine(
      date: adjDateCtrl.text.trim(),
      accountId: adjDebitAccId!,
      accountName: drMeta['account_name'].toString(),
      description: adjDescCtrl.text.trim(),
      debit: amt,
      sourceType: 'BankAdjustment',
    );
    await dbHelper.postJournalLine(
      date: adjDateCtrl.text.trim(),
      accountId: adjCreditAccId!,
      accountName: crMeta['account_name'].toString(),
      description: adjDescCtrl.text.trim(),
            credit: amt,
      sourceType: 'BankAdjustment',
    );

    adjAmountCtrl.text = '0';
    await _loadAllReportData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Bank Adjusting Journal Entry Posted!')),
    );
  }

  // ===========================================================================
  // 100% UNIFIED SCREEN-TO-PDF PRINT & EXPORT FOR ALL 14 REPORTS
  // ===========================================================================
  Future<void> _printOrExportCurrentReportPdf({required bool isExport}) async {
    final pdf = pw.Document();
    final tableSpec = _buildUnifiedPdfDataForCurrentReport();
    final isLandscape = selectedReport == 'Payroll Registration Sheet';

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
        final filtered = selectedLedgerAccountId == 'ALL'
            ? journalRows
            : journalRows.where((j) => j['account_id']?.toString() == selectedLedgerAccountId).toList();
        return {
          'headers': ['Date', 'Account ID', 'Account Name', 'Description', 'Debit', 'Credit'],
          'rows': filtered.map((e) => [
                e['date']?.toString() ?? '',
                e['account_id']?.toString() ?? '',
                e['account_name']?.toString() ?? '',
                e['description']?.toString() ?? '',
                fmt.format((e['debit'] as num?)?.toDouble() ?? 0.0),
                fmt.format((e['credit'] as num?)?.toDouble() ?? 0.0),
              ]).toList(),
        };

      case 'Trial Balance':
        double sumDr = 0, sumCr = 0;
        final rows = <List<String>>[];
        for (final r in trialBalanceRows) {
          final type = r['type']?.toString() ?? '';
          final open = (r['opening_balance'] as num?)?.toDouble() ?? 0.0;
          final dr = (r['total_debit'] as num?)?.toDouble() ?? 0.0;
          final cr = (r['total_credit'] as num?)?.toDouble() ?? 0.0;
          final isDr = type.contains('Asset') ||
              type == 'Expense' ||
              type == 'COGS' ||
              type == 'Drawings' ||
              type == 'Dividend';
          final net = isDr ? (open + dr - cr) : (open + cr - dr);
          final endDr = isDr ? (net >= 0 ? net : 0.0) : (net < 0 ? net.abs() : 0.0);
          final endCr = !isDr ? (net >= 0 ? net : 0.0) : (net < 0 ? net.abs() : 0.0);
          sumDr += endDr;
          sumCr += endCr;
          rows.add([
            r['account_id']?.toString() ?? '',
            r['account_name']?.toString() ?? '',
            endDr > 0 ? fmt.format(endDr) : '-',
            endCr > 0 ? fmt.format(endCr) : '-',
          ]);
        }
        rows.add(['', 'TOTAL TRIAL BALANCE', fmt.format(sumDr), fmt.format(sumCr)]);
        return {'headers': ['Account ID', 'Account Name', 'Debit Balance', 'Credit Balance'], 'rows': rows};

      case 'Comprehensive Income Statement':
        final inc = _computeIncomeStatementTotals();
        return {
          'headers': ['Account / Line', 'Amount (ETB)'],
          'rows': [
            ['Total Revenues', fmt.format(inc['revenue']!)],
            ['Total Cost of Goods Sold (COGS)', fmt.format(inc['cogs']!)],
            ['Gross Profit', fmt.format(inc['grossProfit']!)],
            ['Operations & Administration Expenses', fmt.format(inc['operatingExp']!)],
            ['Profit Before Tax', fmt.format(inc['profitBeforeTax']!)],
            ['Business Income Tax ($taxCategory)', fmt.format(inc['incomeTax']!)],
            ['Net Profit / (Loss) After Tax', fmt.format(inc['netIncome']!)],
          ],
        };

      case 'Statement of Financial Position':
        final inc = _computeIncomeStatementTotals();
        final sfp = _computeSfpTotals(inc['netIncome']!, inc['incomeTax']!);
        return {
          'headers': ['Section / Account', 'Amount (ETB)'],
          'rows': [
            ['Total Non-Current Assets', fmt.format(sfp['nonCurrAssets']!)],
            ['Total Current Assets', fmt.format(sfp['currAssets']!)],
            ['Total Assets', fmt.format(sfp['totalAssets']!)],
            ['Total Capital & Equity', fmt.format(sfp['totalCapital']!)],
            ['Total Non-Current Liabilities', fmt.format(sfp['nonCurrLiab']!)],
            ['Total Current Liabilities', fmt.format(sfp['currLiab']!)],
            ['Total Liabilities', fmt.format(sfp['totalLiabilities']!)],
            ['Total Capital & Liabilities', fmt.format(sfp['totalCapitalAndLiab']!)],
          ],
        };

      case 'Statement of Cash Flows':
        final inc = _computeIncomeStatementTotals();
        return {
          'headers': ['Cash Flow Section', 'Amount (ETB)'],
          'rows': [
            ['Net Profit / (Loss) After Tax', fmt.format(inc['netIncome']!)],
            ['Operating, Investing & Financing Summary', 'See On-Screen Breakdown'],
          ],
        };

      case 'Bank Reconciliation Report':
        final latest = bankReconRows.isNotEmpty ? bankReconRows.first : null;
        return {
          'headers': ['Reconciliation Item', 'Amount (ETB)'],
          'rows': [
            ['Unadjusted Bank Statement Balance', fmt.format((latest?['statement_balance'] as num?)?.toDouble() ?? 0.0)],
            ['Adjusted Bank Balance', fmt.format((latest?['adjusted_bank_balance'] as num?)?.toDouble() ?? 0.0)],
            ['Unadjusted Company Book Balance', fmt.format((latest?['book_balance'] as num?)?.toDouble() ?? 0.0)],
            ['Adjusted Book Balance', fmt.format((latest?['adjusted_book_balance'] as num?)?.toDouble() ?? 0.0)],
          ],
        };

      default:
        final inc = _computeIncomeStatementTotals();
        final sfp = _computeSfpTotals(inc['netIncome']!, inc['incomeTax']!);
        return {
          'headers': ['Audit Item', 'Audited Value (ETB)'],
          'rows': [
            ['Total Revenues Audited', fmt.format(inc['revenue']!)],
            ['Total COGS & Expenses Audited', fmt.format(inc['cogs']! + inc['operatingExp']!)],
            ['Audited Net Profit After Tax', fmt.format(inc['netIncome']!)],
            ['Audited Total Assets', fmt.format(sfp['totalAssets']!)],
            ['Audited Total Capital & Liabilities', fmt.format(sfp['totalCapitalAndLiab']!)],
          ],
        };
    }
  }
}
