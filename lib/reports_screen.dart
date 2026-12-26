import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'database_helper.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final DatabaseHelper dbHelper = DatabaseHelper.instance;
  final NumberFormat fmt = NumberFormat('#,##0.00');

  String selectedReport = 'VAT Declaration';
  String selectedPeriodMode = 'Monthly'; // Monthly, Annually, Multi-Year
  String taxCategory = 'Category A'; // Category A (30%) or Category B (2%-9%)
  String selectedLedgerAccountId = 'ALL';

  late TextEditingController startDateCtrl;
  late TextEditingController endDateCtrl;

  Map<String, dynamic>? companyProfile;
  Map<String, dynamic> vatData = {};
  Map<String, dynamic> whtData = {};
  List<Map<String, dynamic>> trialBalanceRows = [];
  List<Map<String, dynamic>> chartAccounts = [];
  List<Map<String, dynamic>> sourceDocs = [];
  List<Map<String, dynamic>> journalRows = [];
  List<Map<String, dynamic>> payrollRows = [];

  bool isLoading = true;

  final List<String> all14Reports = const [
    'VAT Declaration',
    'VAT Report (Monthly)',
    'VAT Report (Annually & Multi-Year)',
    'VAT Audit Report',
    'WHT Declaration',
    'WHT Report',
    'General Audit Report',
    'Payroll Registration Sheet',
    'Trial Balance',
    'Comprehensive Income Statement',
    'Statement of Financial Position',
    'Statement of Retained Earnings',
    'Statement of Cash Flows',
    'General Ledger Report',
  ];

  @override
  void initState() {
    super.initState();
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
    super.dispose();
  }

  Future<void> _pickCalendarDate(TextEditingController controller) async {
    final initial = DateTime.tryParse(controller.text) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2010, 1, 1),
      lastDate: DateTime(2050, 12, 31),
    );
    if (picked != null) {
      setState(() {
        controller.text = DateFormat('yyyy-MM-dd').format(picked);
      });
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
        startDateCtrl.text = '${now.year - 2}-01-01';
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
    final jRows = await db.query(
      'journal_entries',
      where: 'date >= ? AND date <= ?',
      whereArgs: [start, end],
      orderBy: 'date ASC, id ASC',
    );
    final pRows = await db.query(
      'payroll_runs',
      where: 'pay_date >= ? AND pay_date <= ?',
      whereArgs: [start, end],
      orderBy: 'pay_date DESC, id ASC',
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
      isLoading = false;
    });
  }

  String get _companyDisplayName {
    final name = companyProfile?['name']?.toString().trim() ?? '';
    return name.isEmpty ? 'Company Name' : name;
  }

  String get _periodDisplayText {
    return '${startDateCtrl.text} to ${endDateCtrl.text} ($selectedPeriodMode)';
  }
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF17365D),
              ),
              onPressed: isLoading ? null : _printOrExportCurrentReportPdf,
              icon: const Icon(Icons.print, size: 18),
              label: const Text('Print / PDF', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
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
                    labelText: 'Select Report (1 - 14)',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  items: all14Reports
                      .map((r) => DropdownMenuItem(value: r, child: Text(r, overflow: TextOverflow.ellipsis)))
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
                    DropdownMenuItem(value: 'Category A', child: Text('Category A (30%)')),
                    DropdownMenuItem(value: 'Category B', child: Text('Category B (2%-9%)')),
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
              // Calendar From Date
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
              // Calendar To Date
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
              // Period Presets: Monthly, Annually, Multi-Year
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'Monthly', label: Text('Monthly', style: TextStyle(fontSize: 12))),
                  ButtonSegment(value: 'Annually', label: Text('Annually', style: TextStyle(fontSize: 12))),
                  ButtonSegment(value: 'Multi-Year', label: Text('Multi-Year', style: TextStyle(fontSize: 12))),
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
                const DropdownMenuItem(value: 'ALL', child: Text('All Accounts (General Ledger)')),
                ...chartAccounts.map((acc) {
                  final id = acc['account_id'].toString();
                  final name = acc['account_name'].toString();
                  return DropdownMenuItem(value: id, child: Text('$id - $name'));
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

  /// Strict 3-Line Clean Header:
  /// Line 1: Company Name
  /// Line 2: Report's Name
  /// Line 3: Date / Month / Year
  Widget _buildClean3LineHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          _companyDisplayName.toUpperCase(),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF17365D),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          selectedReport,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _periodDisplayText,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 13,
            color: Colors.black54,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildSelectedReportBody() {
    switch (selectedReport) {
      case 'VAT Declaration':
        return _buildVatDeclarationView();
      case 'VAT Report (Monthly)':
        return _buildVatDetailedReportView(isMultiYear: false);
      case 'VAT Report (Annually & Multi-Year)':
        return _buildVatDetailedReportView(isMultiYear: true);
      case 'VAT Audit Report':
        return _buildVatAuditReportView();
      case 'WHT Declaration':
        return _buildWhtDeclarationView();
      case 'WHT Report':
        return _buildWhtDetailedReportView();
      case 'General Audit Report':
        return _buildGeneralAuditReportView();
      case 'Payroll Registration Sheet':
        return _buildPayrollRegistrationSheetView();
      case 'Trial Balance':
        return _buildTrialBalanceView();
      case 'Comprehensive Income Statement':
        return _buildComprehensiveIncomeStatementView();
      case 'Statement of Financial Position':
        return _buildStatementOfFinancialPositionView();
      case 'Statement of Retained Earnings':
        return _buildRetainedEarningsStatementView();
      case 'Statement of Cash Flows':
        return _buildCashFlowStatementView();
      case 'General Ledger Report':
              return _buildGeneralLedgerReportView();
      default:
        return _buildVatDeclarationView();
    }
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

  // ===========================================================================
  // REPORT 1: VAT DECLARATION (MONTHLY - MOR FORMAT STRUCTURE)
  // ===========================================================================
  Widget _buildVatDeclarationView() {
    final stdSales = (vatData['std_taxable_sales'] as num?)?.toDouble() ?? 0.0;
    final zeroSales = (vatData['zero_rated_sales'] as num?)?.toDouble() ?? 0.0;
    final exemptSales = (vatData['exempt_sales'] as num?)?.toDouble() ?? 0.0;
    final outputVat = (vatData['output_vat'] as num?)?.toDouble() ?? 0.0;
    final taxablePurch = (vatData['taxable_purchases'] as num?)?.toDouble() ?? 0.0;
    final inputVat = (vatData['input_vat'] as num?)?.toDouble() ?? 0.0;
    final netVat = outputVat - inputVat;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('SECTION A: OUTPUT TAX (SALES & SERVICES)', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        const SizedBox(height: 6),
        _buildSummaryRow('10. Standard Taxable Supplies (15%)', stdSales),
        _buildSummaryRow('15. Output VAT Collected (15%)', outputVat, bold: true),
        _buildSummaryRow('20. Zero-Rated Supplies / Exports (0%)', zeroSales),
        _buildSummaryRow('25. Exempt Supplies', exemptSales),
        _buildSummaryRow('30. Total Supplies for the Period', stdSales + zeroSales + exemptSales, bold: true),
        const SizedBox(height: 16),
        const Text('SECTION B: INPUT TAX (PURCHASES & EXPENSES)', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        const SizedBox(height: 6),
        _buildSummaryRow('40. Local & Capital Taxable Purchases', taxablePurch),
        _buildSummaryRow('45. Creditable Input VAT (15%)', inputVat, bold: true),
        const SizedBox(height: 16),
        const Text('SECTION C: NET VAT SETTLEMENT', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        const SizedBox(height: 6),
        _buildSummaryRow(
          netVat >= 0 ? '50. Net VAT Payable to Authority' : '55. Net VAT Credit Carried Forward',
          netVat.abs(),
          bold: true,
          color: netVat >= 0 ? Colors.red.shade800 : Colors.green.shade800,
        ),
      ],
    );
  }

  // ===========================================================================
  // REPORT 2 & 3: VAT REPORT (MONTHLY, ANNUALLY & MULTI-YEAR)
  // ===========================================================================
  Widget _buildVatDetailedReportView({required bool isMultiYear}) {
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

    // Group by Year-Month or Year for Multi-Year summary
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
              DataColumn(label: Text(isMultiYear ? 'Fiscal Year' : 'Period (YYYY-MM)')),
              const DataColumn(label: Text('Taxable Sales'), numeric: true),
              const DataColumn(label: Text('Output VAT'), numeric: true),
              const DataColumn(label: Text('Taxable Purchases'), numeric: true),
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
        const Text('Detailed Invoice & Bill Register (FS No. & TIN)', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columns: const [
              DataColumn(label: Text('Date')),
              DataColumn(label: Text('Type')),
              DataColumn(label: Text('FS / Ref No.')),
              DataColumn(label: Text('Party Name')),
              DataColumn(label: Text('TIN')),
              DataColumn(label: Text('Category')),
              DataColumn(label: Text('Taxable'), numeric: true),
              DataColumn(label: Text('VAT (15%)'), numeric: true),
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
  // REPORT 4: VAT AUDIT REPORT (ANNUALLY & MULTI-YEAR)
  // ===========================================================================
  Widget _buildVatAuditReportView() {
    final salesDocs = sourceDocs.where((d) => d['doc_type'] == 'Sales Invoice').toList();
    final purchDocs = sourceDocs.where((d) => d['doc_type'] == 'Purchase Bill').toList();
    final missingFsCount = salesDocs.where((d) => (d['fs_no']?.toString().trim() ?? '').isEmpty).length;
    final missingVendorTinCount = purchDocs.where((d) => (d['party_tin']?.toString().trim() ?? '').isEmpty).length;

    final outputVat = (vatData['output_vat'] as num?)?.toDouble() ?? 0.0;
    final inputVat = (vatData['input_vat'] as num?)?.toDouble() ?? 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSummaryRow('Total Sales Invoices Audited', salesDocs.length.toDouble()),
        _buildSummaryRow('Total Purchase Bills Audited', purchDocs.length.toDouble()),
        _buildSummaryRow('Sales Invoices Missing EFD / FS Number', missingFsCount.toDouble(),
            color: missingFsCount > 0 ? Colors.red.shade800 : Colors.green.shade800),
        _buildSummaryRow('Purchase Bills Missing Supplier TIN', missingVendorTinCount.toDouble(),
            color: missingVendorTinCount > 0 ? Colors.red.shade800 : Colors.green.shade800),
        _buildSummaryRow('Audited Output VAT Total', outputVat, bold: true),
        _buildSummaryRow('Audited Input VAT Claimed', inputVat, bold: true),
        _buildSummaryRow('Net VAT Variance (Payable / Credit)', outputVat - inputVat, bold: true),
      ],
    );
  }

    // ===========================================================================
  // REPORT 5: WHT DECLARATION (MONTHLY - 3% & 30%)
  // ===========================================================================
  Widget _buildWhtDeclarationView() {
    final base3 = (whtData['base_3_pct'] as num?)?.toDouble() ?? 0.0;
    final wht3 = (whtData['wht_3_pct'] as num?)?.toDouble() ?? 0.0;
    final base30 = (whtData['base_30_pct'] as num?)?.toDouble() ?? 0.0;
    final wht30 = (whtData['wht_30_pct'] as num?)?.toDouble() ?? 0.0;
    final totalWht = (whtData['total_wht_payable'] as num?)?.toDouble() ?? 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('SECTION A: 3% WITHHOLDING TAX (LICENSED & TIN SUPPLIERS)', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        const SizedBox(height: 6),
        _buildSummaryRow('10. Gross Payments Subject to 3% WHT', base3),
        _buildSummaryRow('15. Withholding Tax Deducted at 3%', wht3, bold: true),
        const SizedBox(height: 16),
        const Text('SECTION B: 30% WITHHOLDING TAX (UNLICENSED / NO-TIN SUPPLIERS)', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        const SizedBox(height: 6),
        _buildSummaryRow('20. Gross Payments Subject to 30% WHT', base30),
        _buildSummaryRow('25. Withholding Tax Deducted at 30%', wht30, bold: true),
        const SizedBox(height: 16),
        const Text('SECTION C: TOTAL WITHHOLDING TAX PAYABLE', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        const SizedBox(height: 6),
        _buildSummaryRow('30. Total Withholding Tax Payable (3% + 30%)', totalWht, bold: true, color: Colors.red.shade800),
      ],
    );
  }

  // ===========================================================================
  // REPORT 6: WHT REPORT (MONTHLY, ANNUALLY & MULTI-YEAR)
  // ===========================================================================
  Widget _buildWhtDetailedReportView() {
    final whtDocs = sourceDocs.where((d) {
      final wht = (d['wht_amount'] as num?)?.toDouble() ?? 0.0;
      return wht > 0;
    }).toList();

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
          DataColumn(label: Text('Voucher / Ref No.')),
          DataColumn(label: Text('Supplier / Party Name')),
          DataColumn(label: Text('TIN')),
          DataColumn(label: Text('Gross Base'), numeric: true),
          DataColumn(label: Text('WHT Rate %'), numeric: true),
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
            DataCell(Text(
              fmt.format((d['wht_amount'] as num?)?.toDouble() ?? 0.0),
              style: const TextStyle(fontWeight: FontWeight.bold),
            )),
          ]);
        }).toList(),
      ),
    );
  }

  // ===========================================================================
  // REPORT 7: GENERAL AUDIT REPORT (MONTHLY, ANNUALLY & MULTI-YEAR)
  // ===========================================================================
  Widget _buildGeneralAuditReportView() {
    double totalDebit = 0.0;
    double totalCredit = 0.0;
    for (final j in journalRows) {
      totalDebit += (j['debit'] as num?)?.toDouble() ?? 0.0;
      totalCredit += (j['credit'] as num?)?.toDouble() ?? 0.0;
    }
    final isBalanced = (totalDebit - totalCredit).abs() < 0.01;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSummaryRow('Total Source Documents Recorded', sourceDocs.length.toDouble()),
        _buildSummaryRow('Total General Journal Lines Posted', journalRows.length.toDouble()),
        _buildSummaryRow('Total General Ledger Debits', totalDebit, bold: true),
        _buildSummaryRow('Total General Ledger Credits', totalCredit, bold: true),
        _buildSummaryRow(
          isBalanced ? 'Double-Entry Ledger Variance (BALANCED)' : 'Double-Entry Ledger Variance (OUT OF BALANCE)',
          (totalDebit - totalCredit).abs(),
          bold: true,
          color: isBalanced ? Colors.green.shade800 : Colors.red.shade800,
        ),
        const SizedBox(height: 16),
        const Text('Audit Trail Register (Source Documents & Journal References)', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columns: const [
              DataColumn(label: Text('Date')),
              DataColumn(label: Text('Doc Type')),
              DataColumn(label: Text('FS / Ref No.')),
              DataColumn(label: Text('Party & TIN')),
              DataColumn(label: Text('Net Amount'), numeric: true),
              DataColumn(label: Text('Paid'), numeric: true),
              DataColumn(label: Text('Balance Due'), numeric: true),
            ],
            rows: sourceDocs.map((d) {
              return DataRow(cells: [
                DataCell(Text(d['doc_date']?.toString() ?? '')),
                DataCell(Text(d['doc_type']?.toString() ?? '')),
                DataCell(Text('${d['fs_no'] ?? ''} / ${d['reference_no'] ?? ''}')),
                DataCell(Text('${d['party_name'] ?? ''} (${d['party_tin'] ?? ''})')),
                DataCell(Text(fmt.format((d['net_amount'] as num?)?.toDouble() ?? 0.0))),
                DataCell(Text(fmt.format((d['paid_amount'] as num?)?.toDouble() ?? 0.0))),
                DataCell(Text(fmt.format((d['balance_due'] as num?)?.toDouble() ?? 0.0))),
              ]);
            }).toList(),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // REPORT 8: PAYROLL REGISTRATION SHEET (PROC. 1395/2025 & 7%/11% PENSION)
  // ===========================================================================
  Widget _buildPayrollRegistrationSheetView() {
    if (payrollRows.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: Text('No payroll records found for the selected period.')),
      );
    }

    double sumBasic = 0, sumOt = 0, sumAllow = 0, sumGross = 0, sumTax = 0, sumPen7 = 0, sumPen11 = 0, sumNet = 0;
    for (final p in payrollRows) {
      sumBasic += (p['basic_salary'] as num?)?.toDouble() ?? 0.0;
      sumOt += (p['overtime'] as num?)?.toDouble() ?? 0.0;
      sumAllow += ((p['taxable_allowance'] as num?)?.toDouble() ?? 0.0) + ((p['non_taxable_allowance'] as num?)?.toDouble() ?? 0.0);
      sumGross += (p['gross_pay'] as num?)?.toDouble() ?? 0.0;
      sumTax += (p['income_tax'] as num?)?.toDouble() ?? 0.0;
      sumPen7 += (p['employee_pension'] as num?)?.toDouble() ?? 0.0;
      sumPen11 += (p['employer_pension'] as num?)?.toDouble() ?? 0.0;
      sumNet += (p['net_pay'] as num?)?.toDouble() ?? 0.0;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowColor: WidgetStateProperty.all(const Color(0xFFE9EEF5)),
            columns: const [
              DataColumn(label: Text('No.')),
              DataColumn(label: Text('Employee Name')),
              DataColumn(label: Text('TIN')),
              DataColumn(label: Text('Basic Salary'), numeric: true),
              DataColumn(label: Text('Overtime'), numeric: true),
              DataColumn(label: Text('Allowances'), numeric: true),
              DataColumn(label: Text('Gross Pay'), numeric: true),
              DataColumn(label: Text('Income Tax'), numeric: true),
              DataColumn(label: Text('Emp Pension (7%)'), numeric: true),
              DataColumn(label: Text('Comp Pension (11%)'), numeric: true),
              DataColumn(label: Text('Net Pay'), numeric: true),
              DataColumn(label: Text('Signature')),
            ],
            rows: [
              ...List.generate(payrollRows.length, (index) {
                final p = payrollRows[index];
                final allow = ((p['taxable_allowance'] as num?)?.toDouble() ?? 0.0) +
                    ((p['non_taxable_allowance'] as num?)?.toDouble() ?? 0.0);
                return DataRow(cells: [
                  DataCell(Text('${index + 1}')),
                  DataCell(Text(p['employee_name']?.toString() ?? '')),
                  DataCell(Text(p['employee_tin']?.toString() ?? '')),
                  DataCell(Text(fmt.format((p['basic_salary'] as num?)?.toDouble() ?? 0.0))),
                  DataCell(Text(fmt.format((p['overtime'] as num?)?.toDouble() ?? 0.0))),
                  DataCell(Text(fmt.format(allow))),
                  DataCell(Text(fmt.format((p['gross_pay'] as num?)?.toDouble() ?? 0.0))),
                  DataCell(Text(fmt.format((p['income_tax'] as num?)?.toDouble() ?? 0.0))),
                  DataCell(Text(fmt.format((p['employee_pension'] as num?)?.toDouble() ?? 0.0))),
                  DataCell(Text(fmt.format((p['employer_pension'] as num?)?.toDouble() ?? 0.0))),
                                    DataCell(Text(
                    fmt.format((p['net_pay'] as num?)?.toDouble() ?? 0.0),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  )),
                  const DataCell(Text('____________')),
                ]);
              }),
              DataRow(
                color: WidgetStateProperty.all(const Color(0xFFF1F5F9)),
                cells: [
                  const DataCell(Text('')),
                  const DataCell(Text('TOTAL', style: TextStyle(fontWeight: FontWeight.bold))),
                  const DataCell(Text('')),
                  DataCell(Text(fmt.format(sumBasic), style: const TextStyle(fontWeight: FontWeight.bold))),
                  DataCell(Text(fmt.format(sumOt), style: const TextStyle(fontWeight: FontWeight.bold))),
                  DataCell(Text(fmt.format(sumAllow), style: const TextStyle(fontWeight: FontWeight.bold))),
                  DataCell(Text(fmt.format(sumGross), style: const TextStyle(fontWeight: FontWeight.bold))),
                  DataCell(Text(fmt.format(sumTax), style: const TextStyle(fontWeight: FontWeight.bold))),
                  DataCell(Text(fmt.format(sumPen7), style: const TextStyle(fontWeight: FontWeight.bold))),
                  DataCell(Text(fmt.format(sumPen11), style: const TextStyle(fontWeight: FontWeight.bold))),
                  DataCell(Text(fmt.format(sumNet), style: const TextStyle(fontWeight: FontWeight.bold))),
                  const DataCell(Text('')),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // REPORT 9: TRIAL BALANCE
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

      final isDebitNormal = type.contains('Asset') || type == 'Expense' || type == 'COGS' || type == 'Drawings';
      final net = isDebitNormal ? (open + dr - cr) : (open + cr - dr);

      final endingDr = isDebitNormal ? (net >= 0 ? net : 0.0) : (net < 0 ? net.abs() : 0.0);
      final endingCr = !isDebitNormal ? (net >= 0 ? net : 0.0) : (net < 0 ? net.abs() : 0.0);

      sumDebit += endingDr;
      sumCredit += endingCr;

      rows.add(DataRow(cells: [
        DataCell(Text(r['account_id']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.bold))),
        DataCell(Text(r['account_name']?.toString() ?? '')),
        DataCell(Text(type)),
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
  // REPORT 10: COMPREHENSIVE INCOME STATEMENT (CAT A 30% / CAT B 2%-9%)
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
        ? 'Business Income Tax (Category B: 2% - 9% Turnover Rate)'
        : 'Business Profit Tax (Category A: 30% Corporate/Business Rate)';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('REVENUE', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        ...revRows.map((r) {
          final amt = ((r['opening_balance'] as num?)?.toDouble() ?? 0.0) +
              ((r['total_credit'] as num?)?.toDouble() ?? 0.0) -
              ((r['total_debit'] as num?)?.toDouble() ?? 0.0);
          return _buildSummaryRow('${r['account_id']} - ${r['account_name']}', amt);
        }),
        _buildSummaryRow('Total Revenue', totals['revenue']!, bold: true),
        const SizedBox(height: 12),
        if (cogsRows.isNotEmpty) ...[
          const Text('COST OF GOODS SOLD', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
          ...cogsRows.map((r) {
            final amt = ((r['opening_balance'] as num?)?.toDouble() ?? 0.0) +
                ((r['total_debit'] as num?)?.toDouble() ?? 0.0) -
                ((r['total_credit'] as num?)?.toDouble() ?? 0.0);
            return _buildSummaryRow('${r['account_id']} - ${r['account_name']}', amt);
          }),
          _buildSummaryRow('Gross Profit', totals['grossProfit']!, bold: true),
          const SizedBox(height: 12),
        ],
        const Text('OPERATING EXPENSES', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        ...expRows.map((r) {
          final amt = ((r['opening_balance'] as num?)?.toDouble() ?? 0.0) +
              ((r['total_debit'] as num?)?.toDouble() ?? 0.0) -
              ((r['total_credit'] as num?)?.toDouble() ?? 0.0);
          return _buildSummaryRow('${r['account_id']} - ${r['account_name']}', amt);
        }),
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
  // REPORT 11: STATEMENT OF FINANCIAL POSITION (NON-CURRENT -> CURRENT)
  // ===========================================================================
  Widget _buildStatementOfFinancialPositionView() {
    final incomeTotals = _computeIncomeStatementTotals();
    final netIncome = incomeTotals['netIncome']!;

    final nonCurrentAssets = trialBalanceRows.where((r) => r['type'] == 'Non-Current Asset').toList();
    final currentAssets = trialBalanceRows.where((r) => r['type'] == 'Current Asset').toList();
    final equityRows = trialBalanceRows.where((r) => r['type'] == 'Equity').toList();
    final drawingsRows = trialBalanceRows.where((r) => r['type'] == 'Drawings').toList();
    final nonCurrentLiab = trialBalanceRows.where((r) => r['type'] == 'Non-Current Liability').toList();
    final currentLiab = trialBalanceRows.where((r) => r['type'] == 'Current Liability').toList();

    double calcAsset(Map<String, dynamic> r) =>
        ((r['opening_balance'] as num?)?.toDouble() ?? 0.0) +
        ((r['total_debit'] as num?)?.toDouble() ?? 0.0) -
        ((r['total_credit'] as num?)?.toDouble() ?? 0.0);

    double calcCreditNormal(Map<String, dynamic> r) =>
        ((r['opening_balance'] as num?)?.toDouble() ?? 0.0) +
        ((r['total_credit'] as num?)?.toDouble() ?? 0.0) -
        ((r['total_debit'] as num?)?.toDouble() ?? 0.0);

    double totalNonCurrAssets = 0.0;
    for (final r in nonCurrentAssets) {
      totalNonCurrAssets += calcAsset(r);
    }

    double totalCurrAssets = 0.0;
    for (final r in currentAssets) {
      totalCurrAssets += calcAsset(r);
    }
    final totalAssets = totalNonCurrAssets + totalCurrAssets;

    double totalDrawings = 0.0;
    for (final r in drawingsRows) {
      totalDrawings += calcAsset(r);
    }

    double baseEquity = 0.0;
    for (final r in equityRows) {
      baseEquity += calcCreditNormal(r);
    }
    final endingCapital = baseEquity + netIncome - totalDrawings;

    double totalNonCurrLiab = 0.0;
    for (final r in nonCurrentLiab) {
      totalNonCurrLiab += calcCreditNormal(r);
    }

    double totalCurrLiab = 0.0;
    for (final r in currentLiab) {
      totalCurrLiab += calcCreditNormal(r);
    }

    // Include computed business income tax payable for the period
    final taxPayable = incomeTotals['incomeTax']!;
    totalCurrLiab += taxPayable;

    final totalCapitalAndLiab = endingCapital + totalNonCurrLiab + totalCurrLiab;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('ASSETS', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        const SizedBox(height: 8),
        const Text('Non-Current Assets', style: TextStyle(fontWeight: FontWeight.bold)),
        ...nonCurrentAssets.map((r) => _buildSummaryRow('${r['account_id']} - ${r['account_name']}', calcAsset(r))),
        _buildSummaryRow('Total Non-Current Assets', totalNonCurrAssets, bold: true),
        const SizedBox(height: 10),
        const Text('Current Assets', style: TextStyle(fontWeight: FontWeight.bold)),
        ...currentAssets.map((r) => _buildSummaryRow('${r['account_id']} - ${r['account_name']}', calcAsset(r))),
        _buildSummaryRow('Total Current Assets', totalCurrAssets, bold: true),
        const SizedBox(height: 8),
        _buildSummaryRow('TOTAL ASSETS', totalAssets, bold: true, color: const Color(0xFF17365D)),
        const SizedBox(height: 20),

        const Text('CAPITAL & LIABILITIES', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        const SizedBox(height: 8),
        const Text('Capital & Equity', style: TextStyle(fontWeight: FontWeight.bold)),
        ...equityRows.map((r) => _buildSummaryRow('${r['account_id']} - ${r['account_name']}', calcCreditNormal(r))),
        _buildSummaryRow('Net Profit / (Loss) for the Period', netIncome),
        if (totalDrawings > 0) _buildSummaryRow('Less: Owner Drawings / Dividends', -totalDrawings),
        _buildSummaryRow('Total Capital & Equity', endingCapital, bold: true),
        const SizedBox(height: 10),

        const Text('Non-Current Liabilities', style: TextStyle(fontWeight: FontWeight.bold)),
        ...nonCurrentLiab.map((r) => _buildSummaryRow('${r['account_id']} - ${r['account_name']}', calcCreditNormal(r))),
        _buildSummaryRow('Total Non-Current Liabilities', totalNonCurrLiab, bold: true),
        const SizedBox(height: 10),

        const Text('Current Liabilities', style: TextStyle(fontWeight: FontWeight.bold)),
        ...currentLiab.map((r) => _buildSummaryRow('${r['account_id']} - ${r['account_name']}', calcCreditNormal(r))),
        if (taxPayable > 0) _buildSummaryRow('Business Income Tax Payable ($taxCategory)', taxPayable),
        _buildSummaryRow('Total Current Liabilities', totalCurrLiab, bold: true),
        const SizedBox(height: 8),
        _buildSummaryRow('TOTAL CAPITAL & LIABILITIES', totalCapitalAndLiab, bold: true, color: const Color(0xFF17365D)),
      ],
    );
  }

  // ===========================================================================
  // REPORT 12: STATEMENT OF RETAINED EARNINGS
  // ===========================================================================
  Widget _buildRetainedEarningsStatementView() {
    final incomeTotals = _computeIncomeStatementTotals();
    final netIncome = incomeTotals['netIncome']!;

    final equityRows = trialBalanceRows.where((r) => r['type'] == 'Equity').toList();
    final drawingsRows = trialBalanceRows.where((r) => r['type'] == 'Drawings').toList();

    double beginningRetained = 0.0;
    for (final r in equityRows) {
      beginningRetained += ((r['opening_balance'] as num?)?.toDouble() ?? 0.0) +
          ((r['total_credit'] as num?)?.toDouble() ?? 0.0) -
          ((r['total_debit'] as num?)?.toDouble() ?? 0.0);
    }

    double drawings = 0.0;
    for (final r in drawingsRows) {
      drawings += ((r['opening_balance'] as num?)?.toDouble() ?? 0.0) +
          ((r['total_debit'] as num?)?.toDouble() ?? 0.0) -
          ((r['total_credit'] as num?)?.toDouble() ?? 0.0);
    }

    final endingRetained = beginningRetained + netIncome - drawings;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSummaryRow('Beginning Capital / Retained Earnings', beginningRetained, bold: true),
        _buildSummaryRow('Add: Net Profit / (Loss) After Tax', netIncome),
        _buildSummaryRow('Less: Dividends / Owner Drawings', drawings),
        _buildSummaryRow(
          'Ending Capital / Retained Earnings',
          endingRetained,
          bold: true,
          color: const Color(0xFF17365D),
        ),
      ],
    );
  }

    // ===========================================================================
  // REPORT 13: STATEMENT OF CASH FLOWS
  // ===========================================================================
  Widget _buildCashFlowStatementView() {
    final incomeTotals = _computeIncomeStatementTotals();
    final netIncome = incomeTotals['netIncome']!;

    double depreciationAddBack = 0.0;
    double investingCashFlow = 0.0;
    double financingCashFlow = 0.0;

    for (final j in journalRows) {
      final src = j['source_type']?.toString() ?? '';
      final dr = (j['debit'] as num?)?.toDouble() ?? 0.0;
      final cr = (j['credit'] as num?)?.toDouble() ?? 0.0;
      final desc = (j['description']?.toString() ?? '').toLowerCase();

      if (src == 'Depreciation' || desc.contains('depreciation')) {
        depreciationAddBack += dr;
      } else if (src == 'FixedAsset' || desc.contains('equipment') || desc.contains('asset purchase')) {
        investingCashFlow -= dr;
      } else if (src == 'Capital' || src == 'Loan' || desc.contains('capital') || desc.contains('loan')) {
        financingCashFlow += (cr - dr);
      }
    }

    final operatingCashFlow = netIncome + depreciationAddBack;
    final netCashChange = operatingCashFlow + investingCashFlow + financingCashFlow;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('OPERATING ACTIVITIES', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        _buildSummaryRow('Net Profit / (Loss) After Tax', netIncome),
        _buildSummaryRow('Add: Non-Cash Depreciation Expense', depreciationAddBack),
        _buildSummaryRow('Net Cash Provided by Operating Activities', operatingCashFlow, bold: true),
        const SizedBox(height: 12),
        const Text('INVESTING ACTIVITIES', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        _buildSummaryRow('Acquisition of Property, Plant & Equipment', investingCashFlow),
        _buildSummaryRow('Net Cash Used in Investing Activities', investingCashFlow, bold: true),
        const SizedBox(height: 12),
        const Text('FINANCING ACTIVITIES', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        _buildSummaryRow('Capital Contributions & Long-Term Borrowings', financingCashFlow),
        _buildSummaryRow('Net Cash Provided by Financing Activities', financingCashFlow, bold: true),
        const SizedBox(height: 12),
        _buildSummaryRow(
          'NET INCREASE / (DECREASE) IN CASH',
          netCashChange,
          bold: true,
          color: const Color(0xFF17365D),
        ),
      ],
    );
  }

  // ===========================================================================
  // REPORT 14: GENERAL LEDGER REPORT (FILTERABLE BY ACCOUNT ID + RUNNING BAL)
  // ===========================================================================
  Widget _buildGeneralLedgerReportView() {
    final filteredEntries = selectedLedgerAccountId == 'ALL'
        ? journalRows
        : journalRows.where((j) => j['account_id']?.toString() == selectedLedgerAccountId).toList();

    if (filteredEntries.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: Text('No General Ledger entries found for the selected account/period.')),
      );
    }

    // Group entries by Account ID for clean Peachtree-style General Ledger sections
    final Map<String, List<Map<String, dynamic>>> byAccount = {};
    for (final entry in filteredEntries) {
      final accId = entry['account_id']?.toString() ?? 'Unknown';
      byAccount.putIfAbsent(accId, () => []).add(entry);
    }

    final sortedIds = byAccount.keys.toList()..sort();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: sortedIds.map((accId) {
        final entries = byAccount[accId]!;
        final accMeta = chartAccounts.firstWhere(
          (a) => a['account_id']?.toString() == accId,
          orElse: () => {'account_name': entries.first['account_name'] ?? '', 'type': '', 'balance': 0.0},
        );
        final accName = accMeta['account_name']?.toString() ?? '';
        final accType = accMeta['type']?.toString() ?? '';
        final opening = (accMeta['balance'] as num?)?.toDouble() ?? 0.0;
        final isDebitNormal = accType.contains('Asset') || accType == 'Expense' || accType == 'COGS' || accType == 'Drawings';

        double running = opening;
        double sumDr = 0.0;
        double sumCr = 0.0;

        return Container(
          margin: const EdgeInsets.only(bottom: 20),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFCBD5E1)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                color: const Color(0xFFE9EEF5),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '$accId - $accName ($accType)',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D)),
                    ),
                    Text(
                      'Beginning Balance: ${fmt.format(opening)}',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                    ),
                  ],
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: const [
                    DataColumn(label: Text('Date')),
                    DataColumn(label: Text('Ref / FS No.')),
                    DataColumn(label: Text('Source')),
                    DataColumn(label: Text('Description')),
                    DataColumn(label: Text('Debit'), numeric: true),
                    DataColumn(label: Text('Credit'), numeric: true),
                    DataColumn(label: Text('Running Balance'), numeric: true),
                  ],
                  rows: [
                    ...entries.map((e) {
                      final dr = (e['debit'] as num?)?.toDouble() ?? 0.0;
                      final cr = (e['credit'] as num?)?.toDouble() ?? 0.0;
                      sumDr += dr;
                      sumCr += cr;
                      running += isDebitNormal ? (dr - cr) : (cr - dr);
                      return DataRow(cells: [
                        DataCell(Text(e['date']?.toString() ?? '')),
                        DataCell(Text('${e['reference_no'] ?? ''} ${e['fs_no'] ?? ''}'.trim())),
                        DataCell(Text(e['source_type']?.toString() ?? '')),
                        DataCell(Text(e['description']?.toString() ?? '')),
                        DataCell(Text(dr > 0 ? fmt.format(dr) : '-')),
                        DataCell(Text(cr > 0 ? fmt.format(cr) : '-')),
                        DataCell(Text(fmt.format(running), style: const TextStyle(fontWeight: FontWeight.bold))),
                      ]);
                    }),
                    DataRow(
                      color: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                      cells: [
                        const DataCell(Text('')),
                        const DataCell(Text('')),
                        const DataCell(Text('')),
                        const DataCell(Text('Account Total & Ending Balance', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataCell(Text(fmt.format(sumDr), style: const TextStyle(fontWeight: FontWeight.bold))),
                        DataCell(Text(fmt.format(sumCr), style: const TextStyle(fontWeight: FontWeight.bold))),
                        DataCell(Text(fmt.format(running), style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D)))),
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
  // PRINT / PDF EXPORT WITH STRICT 3-LINE CLEAN HEADER
  // ===========================================================================
  Future<void> _printOrExportCurrentReportPdf() async {
    final pdf = pw.Document();
    final rowsData = _buildPdfRowsForCurrentReport();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          // Line 1: Company Name
          pw.Center(
            child: pw.Text(
              _companyDisplayName.toUpperCase(),
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 3),
          // Line 2: Report's Name
          pw.Center(
            child: pw.Text(
              selectedReport,
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 3),
          // Line 3: Date / Month / Year
          pw.Center(
            child: pw.Text(
              _periodDisplayText,
              style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
            ),
          ),
          pw.Divider(thickness: 1.2),
          pw.SizedBox(height: 8),
          pw.TableHelper.fromTextArray(
            headers: rowsData['headers'] as List<String>,
            data: rowsData['rows'] as List<List<String>>,
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF17365D)),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellAlignment: pw.Alignment.centerLeft,
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
          ),
        ],
      ),
    );

    final Uint8List bytes = await pdf.save();
    await Printing.layoutPdf(onLayout: (_) async => bytes);
  }

  Map<String, dynamic> _buildPdfRowsForCurrentReport() {
    switch (selectedReport) {
      case 'VAT Declaration':
        final stdSales = (vatData['std_taxable_sales'] as num?)?.toDouble() ?? 0.0;
        final zeroSales = (vatData['zero_rated_sales'] as num?)?.toDouble() ?? 0.0;
        final exemptSales = (vatData['exempt_sales'] as num?)?.toDouble() ?? 0.0;
        final outputVat = (vatData['output_vat'] as num?)?.toDouble() ?? 0.0;
        final taxablePurch = (vatData['taxable_purchases'] as num?)?.toDouble() ?? 0.0;
        final inputVat = (vatData['input_vat'] as num?)?.toDouble() ?? 0.0;
        return {
          'headers': ['Line', 'Description', 'Amount (ETB)'],
          'rows': [
            ['10', 'Standard Taxable Supplies (15%)', fmt.format(stdSales)],
            ['15', 'Output VAT Collected (15%)', fmt.format(outputVat)],
            ['20', 'Zero-Rated Supplies / Exports (0%)', fmt.format(zeroSales)],
            ['25', 'Exempt Supplies', fmt.format(exemptSales)],
            ['30', 'Total Supplies', fmt.format(stdSales + zeroSales + exemptSales)],
            ['40', 'Taxable Purchases & Expenses', fmt.format(taxablePurch)],
            ['45', 'Creditable Input VAT (15%)', fmt.format(inputVat)],
            ['50', 'Net VAT Payable / (Credit)', fmt.format(outputVat - inputVat)],
          ],
        };

      case 'WHT Declaration':
        final base3 = (whtData['base_3_pct'] as num?)?.toDouble() ?? 0.0;
        final wht3 = (whtData['wht_3_pct'] as num?)?.toDouble() ?? 0.0;
        final base30 = (whtData['base_30_pct'] as num?)?.toDouble() ?? 0.0;
        final wht30 = (whtData['wht_30_pct'] as num?)?.toDouble() ?? 0.0;
        final totalWht = (whtData['total_wht_payable'] as num?)?.toDouble() ?? 0.0;
        return {
          'headers': ['Line', 'Withholding Tax Category', 'Base Amount', 'WHT Amount'],
          'rows': [
            ['10', '3% Withholding Tax (Licensed & TIN Suppliers)', fmt.format(base3), fmt.format(wht3)],
            ['20', '30% Withholding Tax (Unlicensed / No-TIN Suppliers)', fmt.format(base30), fmt.format(wht30)],
            ['30', 'Total Withholding Tax Payable', fmt.format(base3 + base30), fmt.format(totalWht)],
          ],
        };

      case 'Payroll Registration Sheet':
        return {
          'headers': ['No.', 'Employee Name', 'TIN', 'Basic', 'OT', 'Allow.', 'Gross', 'Tax', 'Pen 7%', 'Pen 11%', 'Net Pay', 'Sign'],
          'rows': List.generate(payrollRows.length, (i) {
            final p = payrollRows[i];
            final allow = ((p['taxable_allowance'] as num?)?.toDouble() ?? 0.0) +
                ((p['non_taxable_allowance'] as num?)?.toDouble() ?? 0.0);
            return [
              '${i + 1}',
              p['employee_name']?.toString() ?? '',
              p['employee_tin']?.toString() ?? '',
              fmt.format((p['basic_salary'] as num?)?.toDouble() ?? 0.0),
              fmt.format((p['overtime'] as num?)?.toDouble() ?? 0.0),
              fmt.format(allow),
              fmt.format((p['gross_pay'] as num?)?.toDouble() ?? 0.0),
              fmt.format((p['income_tax'] as num?)?.toDouble() ?? 0.0),
              fmt.format((p['employee_pension'] as num?)?.toDouble() ?? 0.0),
              fmt.format((p['employer_pension'] as num?)?.toDouble() ?? 0.0),
              fmt.format((p['net_pay'] as num?)?.toDouble() ?? 0.0),
              '',
            ];
          }),
        };

              case 'Trial Balance':
        return {
          'headers': ['Account ID', 'Account Name', 'Type', 'Debit', 'Credit'],
          'rows': trialBalanceRows.map((r) {
            final type = r['type']?.toString() ?? '';
            final open = (r['opening_balance'] as num?)?.toDouble() ?? 0.0;
            final dr = (r['total_debit'] as num?)?.toDouble() ?? 0.0;
            final cr = (r['total_credit'] as num?)?.toDouble() ?? 0.0;
            final isDebitNormal = type.contains('Asset') || type == 'Expense' || type == 'COGS' || type == 'Drawings';
            final net = isDebitNormal ? (open + dr - cr) : (open + cr - dr);
            final endDr = isDebitNormal ? (net >= 0 ? net : 0.0) : (net < 0 ? net.abs() : 0.0);
            final endCr = !isDebitNormal ? (net >= 0 ? net : 0.0) : (net < 0 ? net.abs() : 0.0);
            return [
              r['account_id']?.toString() ?? '',
              r['account_name']?.toString() ?? '',
              type,
              endDr > 0 ? fmt.format(endDr) : '-',
              endCr > 0 ? fmt.format(endCr) : '-',
            ];
          }).toList(),
        };

      case 'Comprehensive Income Statement':
        final inc = _computeIncomeStatementTotals();
        return {
          'headers': ['Statement Line', 'Amount (ETB)'],
          'rows': [
            ['Total Revenue', fmt.format(inc['revenue']!)],
            ['Cost of Goods Sold', fmt.format(inc['cogs']!)],
            ['Gross Profit', fmt.format(inc['grossProfit']!)],
            ['Operating Expenses', fmt.format(inc['operatingExp']!)],
            ['Profit Before Tax', fmt.format(inc['profitBeforeTax']!)],
            ['Business Income Tax ($taxCategory)', fmt.format(inc['incomeTax']!)],
            ['Net Profit / (Loss) After Tax', fmt.format(inc['netIncome']!)],
          ],
        };

      case 'Statement of Financial Position':
        final inc = _computeIncomeStatementTotals();
        final nonCurrAssets = trialBalanceRows.where((r) => r['type'] == 'Non-Current Asset').toList();
        final currAssets = trialBalanceRows.where((r) => r['type'] == 'Current Asset').toList();
        final equityRows = trialBalanceRows.where((r) => r['type'] == 'Equity').toList();
        final nonCurrLiab = trialBalanceRows.where((r) => r['type'] == 'Non-Current Liability').toList();
        final currLiab = trialBalanceRows.where((r) => r['type'] == 'Current Liability').toList();

        double calcDr(Map<String, dynamic> r) =>
            ((r['opening_balance'] as num?)?.toDouble() ?? 0.0) +
            ((r['total_debit'] as num?)?.toDouble() ?? 0.0) -
            ((r['total_credit'] as num?)?.toDouble() ?? 0.0);
        double calcCr(Map<String, dynamic> r) =>
            ((r['opening_balance'] as num?)?.toDouble() ?? 0.0) +
            ((r['total_credit'] as num?)?.toDouble() ?? 0.0) -
            ((r['total_debit'] as num?)?.toDouble() ?? 0.0);

        final List<List<String>> sfpRows = [];
        sfpRows.add(['NON-CURRENT ASSETS', '']);
        for (final r in nonCurrAssets) {
          sfpRows.add(['${r['account_id']} - ${r['account_name']}', fmt.format(calcDr(r))]);
        }
        sfpRows.add(['CURRENT ASSETS', '']);
        for (final r in currAssets) {
          sfpRows.add(['${r['account_id']} - ${r['account_name']}', fmt.format(calcDr(r))]);
        }
        sfpRows.add(['CAPITAL & EQUITY', '']);
        for (final r in equityRows) {
          sfpRows.add(['${r['account_id']} - ${r['account_name']}', fmt.format(calcCr(r))]);
        }
        sfpRows.add(['Net Profit / (Loss) for the Period', fmt.format(inc['netIncome']!)]);
        sfpRows.add(['NON-CURRENT LIABILITIES', '']);
        for (final r in nonCurrLiab) {
          sfpRows.add(['${r['account_id']} - ${r['account_name']}', fmt.format(calcCr(r))]);
        }
        sfpRows.add(['CURRENT LIABILITIES', '']);
        for (final r in currLiab) {
          sfpRows.add(['${r['account_id']} - ${r['account_name']}', fmt.format(calcCr(r))]);
        }
        if (inc['incomeTax']! > 0) {
          sfpRows.add(['Business Income Tax Payable ($taxCategory)', fmt.format(inc['incomeTax']!)]);
        }
        return {
          'headers': ['Account / Section', 'Amount (ETB)'],
          'rows': sfpRows,
        };

      case 'General Ledger Report':
        final filtered = selectedLedgerAccountId == 'ALL'
            ? journalRows
            : journalRows.where((j) => j['account_id']?.toString() == selectedLedgerAccountId).toList();
        return {
          'headers': ['Date', 'Account ID', 'Ref / FS No.', 'Description', 'Debit', 'Credit'],
          'rows': filtered.map((e) {
            return [
              e['date']?.toString() ?? '',
              e['account_id']?.toString() ?? '',
              '${e['reference_no'] ?? ''} ${e['fs_no'] ?? ''}'.trim(),
              e['description']?.toString() ?? '',
              fmt.format((e['debit'] as num?)?.toDouble() ?? 0.0),
              fmt.format((e['credit'] as num?)?.toDouble() ?? 0.0),
            ];
          }).toList(),
        };

      default:
        return {
          'headers': ['Date', 'Doc Type', 'Ref / FS No.', 'Party Name', 'TIN', 'Net Amount'],
          'rows': sourceDocs.map((d) {
            return [
              d['doc_date']?.toString() ?? '',
              d['doc_type']?.toString() ?? '',
              '${d['reference_no'] ?? ''} ${d['fs_no'] ?? ''}'.trim(),
              d['party_name']?.toString() ?? '',
              d['party_tin']?.toString() ?? '',
              fmt.format((d['net_amount'] as num?)?.toDouble() ?? 0.0),
            ];
          }).toList(),
        };
    }
  }
}
