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

class PayrollScreen extends StatefulWidget {
  const PayrollScreen({super.key});

  @override
  State<PayrollScreen> createState() => _PayrollScreenState();
}

class _PayrollScreenState extends State<PayrollScreen> {
  final DatabaseHelper dbHelper = DatabaseHelper.instance;
  final NumberFormat fmt = NumberFormat('#,##0.00');

  List<Map<String, dynamic>> employees = [];
  List<Map<String, dynamic>> accounts = [];
  List<Map<String, dynamic>> activeSheetRows = [];
  Map<String, dynamic>? companyProfile;

  int? selectedSingleEmpId;
  final monthCtrl = TextEditingController(text: DateFormat('yyyy-MM').format(DateTime.now()));
  final payDateCtrl = TextEditingController(text: DateFormat('yyyy-MM-dd').format(DateTime.now()));

  // 2 Debit Accounts
  String? drSalaryExpAccId;
  String? drEmployerPensionExpAccId;

  // 4 Credit Accounts
  String? crNetPayCashAccId;
  String? crEitPayableAccId;
  String? crEmpPension7AccId;
  String? crCompPension11AccId;

  bool isPosting = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    monthCtrl.dispose();
    payDateCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final db = await dbHelper.database;
    final compId = await dbHelper.getActiveCompanyId();
    final comp = await dbHelper.getCompanyProfile();
    final emps = await db.query('employees', where: 'company_id = ?', whereArgs: [compId], orderBy: 'emp_code ASC, full_name ASC');
    final coa = await dbHelper.getChartOfAccounts();

    if (!mounted) return;
    setState(() {
      companyProfile = comp;
      employees = emps;
      accounts = coa;
      if (drSalaryExpAccId == null && coa.any((a) => a['account_id'].toString() == '6000')) drSalaryExpAccId = '6000';
      if (drEmployerPensionExpAccId == null && coa.any((a) => a['account_id'].toString() == '6003')) drEmployerPensionExpAccId = '6003';
      if (crNetPayCashAccId == null && coa.any((a) => a['account_id'].toString() == '1121')) crNetPayCashAccId = '1121';
      if (crEitPayableAccId == null && coa.any((a) => a['account_id'].toString() == '2109')) crEitPayableAccId = '2109';
      if (crEmpPension7AccId == null && coa.any((a) => a['account_id'].toString() == '2112')) crEmpPension7AccId = '2112';
      if (crCompPension11AccId == null && coa.any((a) => a['account_id'].toString() == '2115')) crCompPension11AccId = '2115';
    });
  }

  String _accName(String? id) {
    if (id == null || id.isEmpty) return '';
    final m = accounts.where((a) => a['account_id'].toString() == id).toList();
    return m.isNotEmpty ? m.first['account_name'].toString() : '';
  }

  Map<String, dynamic> _buildComputedRow(
    Map<String, dynamic> emp, {
    double ote = 0.0,
    double? overrideBonus,
    double otherDeduction = 0.0,
  }) {
    final basic = (emp['basic_salary'] as num?)?.toDouble() ?? 0.0;
    final taxAllow = (emp['taxable_allowance'] as num?)?.toDouble() ?? 0.0;
    final nonTaxAllow = (emp['non_taxable_allowance'] as num?)?.toDouble() ?? 0.0;
    final otherNonTaxAllow = (emp['other_non_taxable_allowance'] as num?)?.toDouble() ?? 0.0;
    final bonus = overrideBonus ?? ((emp['other_amount'] as num?)?.toDouble() ?? 0.0);
    final isPerm = (emp['is_permanent'] ?? 1) == 1;

    final grossSalary = basic + ote + taxAllow + nonTaxAllow + otherNonTaxAllow + bonus;
    final taxableGrossSalary = (grossSalary - (nonTaxAllow + otherNonTaxAllow + bonus)).clamp(0.0, double.infinity);
    final eit = DatabaseHelper.calculateEthiopianEmploymentTax(taxableGrossSalary);
    final pc7 = isPerm ? (basic * 0.07) : 0.0;
    final pc11 = isPerm ? (basic * 0.11) : 0.0;
    final totalDeduction = eit + pc7 + otherDeduction;
    final netPay = (grossSalary - totalDeduction).clamp(0.0, double.infinity);

    return {
      'employee_id': emp['id'],
      'emp_code': emp['emp_code']?.toString() ?? '${emp['id']}',
      'full_name': emp['full_name']?.toString() ?? '',
      'tin': emp['tin']?.toString() ?? '',
      'is_permanent': isPerm,
      'basic_salary': basic,
      'ote': ote,
      'taxable_allowance': taxAllow,
      'non_taxable_allowance': nonTaxAllow,
      'other_non_taxable_allowance': otherNonTaxAllow,
      'bonus': bonus,
      'gross_salary': grossSalary,
      'taxable_gross_salary': taxableGrossSalary,
      'eit': eit,
      'pc_7': pc7,
      'pc_11': pc11,
      'other_deduction': otherDeduction,
      'total_deduction': totalDeduction,
      'net_pay': netPay,
    };
  }

  Map<String, double> get _sheetTotals {
    double basic = 0, ote = 0, taxA = 0, nonTaxA = 0, otherNonTaxA = 0, bonus = 0;
    double gross = 0, taxableGross = 0, eit = 0, pc7 = 0, pc11 = 0, otherDed = 0, totDed = 0, net = 0;

    for (final r in activeSheetRows) {
      basic += r['basic_salary'] as double;
      ote += r['ote'] as double;
      taxA += r['taxable_allowance'] as double;
      nonTaxA += r['non_taxable_allowance'] as double;
      otherNonTaxA += r['other_non_taxable_allowance'] as double;
      bonus += r['bonus'] as double;
      gross += r['gross_salary'] as double;
      taxableGross += r['taxable_gross_salary'] as double;
      eit += r['eit'] as double;
      pc7 += r['pc_7'] as double;
      pc11 += r['pc_11'] as double;
      otherDed += r['other_deduction'] as double;
      totDed += r['total_deduction'] as double;
      net += r['net_pay'] as double;
    }

    return {
      'basic': basic,
      'ote': ote,
      'taxAllow': taxA,
      'nonTaxAllow': nonTaxA,
      'otherNonTaxAllow': otherNonTaxA,
      'bonus': bonus,
      'gross': gross,
      'taxableGross': taxableGross,
      'eit': eit,
      'pc7': pc7,
      'pc11': pc11,
      'otherDed': otherDed,
      'totDed': totDed,
      'net': net,
    };
  }

  void _selectAllEmployeesFromMaintain() {
    if (employees.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No employees found in Maintain -> Employees.')),
      );
      return;
    }
    setState(() {
      activeSheetRows = employees.map((e) => _buildComputedRow(e)).toList();
    });
  }

  void _addSingleEmployee(int empId) {
    if (activeSheetRows.any((r) => r['employee_id'] == empId)) return;
    final emp = employees.firstWhere((e) => e['id'] == empId);
    setState(() {
      activeSheetRows.add(_buildComputedRow(emp));
    });
  }
    List<List<String>> _buildPayrollJournalRows() {
    final totals = _sheetTotals;
    final pDate = payDateCtrl.text.trim();
    final rows = <List<String>>[];

    if (totals['gross']! > 0 && (drSalaryExpAccId ?? '').isNotEmpty) {
      rows.add([pDate, drSalaryExpAccId!, _accName(drSalaryExpAccId), fmt.format(totals['gross']!), '-']);
    }
    if (totals['pc11']! > 0 && (drEmployerPensionExpAccId ?? '').isNotEmpty) {
      rows.add([pDate, drEmployerPensionExpAccId!, _accName(drEmployerPensionExpAccId), fmt.format(totals['pc11']!), '-']);
    }
    if (totals['net']! > 0 && (crNetPayCashAccId ?? '').isNotEmpty) {
      rows.add([pDate, crNetPayCashAccId!, _accName(crNetPayCashAccId), '-', fmt.format(totals['net']!)]);
    }
    if (totals['eit']! > 0 && (crEitPayableAccId ?? '').isNotEmpty) {
      rows.add([pDate, crEitPayableAccId!, _accName(crEitPayableAccId), '-', fmt.format(totals['eit']!)]);
    }
    if (totals['pc7']! > 0 && (crEmpPension7AccId ?? '').isNotEmpty) {
      rows.add([pDate, crEmpPension7AccId!, _accName(crEmpPension7AccId), '-', fmt.format(totals['pc7']!)]);
    }
    if (totals['pc11']! > 0 && (crCompPension11AccId ?? '').isNotEmpty) {
      rows.add([pDate, crCompPension11AccId!, _accName(crCompPension11AccId), '-', fmt.format(totals['pc11']!)]);
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final totals = _sheetTotals;
    final journalPreviewRows = _buildPayrollJournalRows();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Payroll Registration Sheet'),
        actions: [
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            onPressed: activeSheetRows.isEmpty ? null : () => _printOrExportPayrollPdf(isExport: false),
            icon: const Icon(Icons.print, size: 18),
            label: const Text('Print / PDF'),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.amber),
            onPressed: activeSheetRows.isEmpty ? null : () => _printOrExportPayrollPdf(isExport: true),
            icon: const Icon(Icons.ios_share, size: 18),
            label: const Text('Export'),
          ),
        ],
      ),
      body: SingleChildScrollView(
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
                      'Prepare Monthly Payroll Registration Sheet',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF17365D)),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: monthCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Payroll Month (YYYY-MM)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: payDateCtrl,
                            readOnly: true,
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: DateTime.tryParse(payDateCtrl.text) ?? DateTime.now(),
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2050),
                              );
                              if (picked != null) {
                                setState(() => payDateCtrl.text = DateFormat('yyyy-MM-dd').format(picked));
                              }
                            },
                            decoration: const InputDecoration(
                              labelText: 'Payment Date',
                              border: OutlineInputBorder(),
                              suffixIcon: Icon(Icons.calendar_month),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: DropdownButtonFormField<int>(
                            value: selectedSingleEmpId,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Select Single Employee',
                              border: OutlineInputBorder(),
                            ),
                            items: employees.map((e) {
                              return DropdownMenuItem<int>(
                                value: e['id'] as int,
                                child: Text('${e['emp_code'] ?? e['id']} - ${e['full_name']}'),
                              );
                            }).toList(),
                            onChanged: (id) {
                              if (id != null) {
                                setState(() => selectedSingleEmpId = id);
                                _addSingleEmployee(id);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SizedBox(
                            height: 54,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.teal.shade700,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: _selectAllEmployeesFromMaintain,
                              icon: const Icon(Icons.group_add),
                              label: const Text('Select All Employees'),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'General Ledger Posting Accounts (2 Debits & 4 Credits)',
                      style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D)),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: _buildAccDropdown('Dr 1: Salaries & Wages Expense', drSalaryExpAccId, (v) => setState(() => drSalaryExpAccId = v))),
                        const SizedBox(width: 8),
                        Expanded(child: _buildAccDropdown('Dr 2: Employer Pension Exp (11%)', drEmployerPensionExpAccId, (v) => setState(() => drEmployerPensionExpAccId = v))),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: _buildAccDropdown('Cr 1: Net Pay Cash / Bank', crNetPayCashAccId, (v) => setState(() => crNetPayCashAccId = v))),
                        const SizedBox(width: 8),
                        Expanded(child: _buildAccDropdown('Cr 2: EIT Payable', crEitPayableAccId, (v) => setState(() => crEitPayableAccId = v))),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: _buildAccDropdown('Cr 3: Employee Pension Payable (7%)', crEmpPension7AccId, (v) => setState(() => crEmpPension7AccId = v))),
                        const SizedBox(width: 8),
                        Expanded(child: _buildAccDropdown('Cr 4: Employer Pension Payable (11%)', crCompPension11AccId, (v) => setState(() => crCompPension11AccId = v))),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (activeSheetRows.isNotEmpty) ...[
              Card(
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Payroll Registration Sheet (Tap Row to Edit OTE / Bonus / Other Deduction)',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF17365D)),
                      ),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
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
                            ...List.generate(activeSheetRows.length, (idx) {
                              final r = activeSheetRows[idx];
                              return DataRow(
                                onSelectChanged: (_) => _editRowValues(idx),
                                cells: [
                                  DataCell(Text(r['emp_code'].toString())),
                                  DataCell(Text(r['full_name'].toString(), style: const TextStyle(fontWeight: FontWeight.bold))),
                                  DataCell(Text(fmt.format(r['basic_salary']))),
                                  DataCell(Text(fmt.format(r['ote']), style: const TextStyle(color: Colors.indigo, fontWeight: FontWeight.w600))),
                                  DataCell(Text(fmt.format(r['taxable_allowance']))),
                                  DataCell(Text(fmt.format(r['non_taxable_allowance']))),
                                  DataCell(Text(fmt.format(r['other_non_taxable_allowance']))),
                                  DataCell(Text(fmt.format(r['bonus']))),
                                  DataCell(Text(fmt.format(r['gross_salary']), style: const TextStyle(fontWeight: FontWeight.bold))),
                                  DataCell(Text(fmt.format(r['taxable_gross_salary']), style: const TextStyle(fontWeight: FontWeight.bold))),
                                  DataCell(Text(fmt.format(r['eit']))),
                                  DataCell(Text(fmt.format(r['pc_7']))),
                                  DataCell(Text(fmt.format(r['other_deduction']), style: const TextStyle(color: Colors.red))),
                                  DataCell(Text(fmt.format(r['total_deduction']), style: const TextStyle(fontWeight: FontWeight.bold))),
                                  DataCell(Text(fmt.format(r['net_pay']), style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green))),
                                ],
                              );
                            }),
                            DataRow(
                              color: WidgetStateProperty.all(const Color(0xFFDCE4F0)),
                              cells: [
                                const DataCell(Text('TOTAL', style: TextStyle(fontWeight: FontWeight.bold))),
                                DataCell(Text('${activeSheetRows.length} Staff', style: const TextStyle(fontWeight: FontWeight.bold))),
                                DataCell(Text(fmt.format(totals['basic']!), style: const TextStyle(fontWeight: FontWeight.bold))),
                                DataCell(Text(fmt.format(totals['ote']!), style: const TextStyle(fontWeight: FontWeight.bold))),
                                DataCell(Text(fmt.format(totals['taxAllow']!), style: const TextStyle(fontWeight: FontWeight.bold))),
                                DataCell(Text(fmt.format(totals['nonTaxAllow']!), style: const TextStyle(fontWeight: FontWeight.bold))),
                                DataCell(Text(fmt.format(totals['otherNonTaxAllow']!), style: const TextStyle(fontWeight: FontWeight.bold))),
                                DataCell(Text(fmt.format(totals['bonus']!), style: const TextStyle(fontWeight: FontWeight.bold))),
                                DataCell(Text(fmt.format(totals['gross']!), style: const TextStyle(fontWeight: FontWeight.bold))),
                                DataCell(Text(fmt.format(totals['taxableGross']!), style: const TextStyle(fontWeight: FontWeight.bold))),
                                DataCell(Text(fmt.format(totals['eit']!), style: const TextStyle(fontWeight: FontWeight.bold))),
                                DataCell(Text(fmt.format(totals['pc7']!), style: const TextStyle(fontWeight: FontWeight.bold))),
                                DataCell(Text(fmt.format(totals['otherDed']!), style: const TextStyle(fontWeight: FontWeight.bold))),
                                DataCell(Text(fmt.format(totals['totDed']!), style: const TextStyle(fontWeight: FontWeight.bold))),
                                DataCell(Text(fmt.format(totals['net']!), style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D)))),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (journalPreviewRows.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        const Text(
                          'Payroll General Ledger Journal Entry (2 Debits & 4 Credits)',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF17365D)),
                        ),
                        const SizedBox(height: 6),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            headingRowColor: WidgetStateProperty.all(const Color(0xFFF1F5F9)),
                            columns: const [
                              DataColumn(label: Text('Date')),
                              DataColumn(label: Text('Acc ID')),
                              DataColumn(label: Text('Account')),
                              DataColumn(label: Text('Dr Balance'), numeric: true),
                              DataColumn(label: Text('Cr Balance'), numeric: true),
                            ],
                            rows: journalPreviewRows
                                .map((jr) => DataRow(cells: jr.map((cell) => DataCell(Text(cell))).toList()))
                                .toList(),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF17365D),
                            foregroundColor: Colors.white,
                          ),
                          onPressed: isPosting ? null : _postPayrollToLedger,
                          icon: const Icon(Icons.check_circle),
                          label: Text(isPosting ? 'Posting Payroll...' : 'POST TO GL LEDGER & SAVE PAYROLL SHEET'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
    Widget _buildAccDropdown(String label, String? currentVal, ValueChanged<String?> onChanged) {
    return DropdownButtonFormField<String>(
      value: accounts.any((a) => a['account_id'].toString() == currentVal) ? currentVal : null,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
      items: accounts.map((a) {
        final id = a['account_id'].toString();
        final name = a['account_name'].toString();
        return DropdownMenuItem<String>(
          value: id,
          child: Text('$id - $name', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
        );
      }).toList(),
      onChanged: onChanged,
    );
  }

  void _editRowValues(int index) {
    final row = activeSheetRows[index];
    final oteCtrl = TextEditingController(text: row['ote'].toString());
    final bonusCtrl = TextEditingController(text: row['bonus'].toString());
    final dedCtrl = TextEditingController(text: row['other_deduction'].toString());

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Edit OTE, Bonus & Deduction — ${row['full_name']}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: oteCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Overtime Earnings (OTE)', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: bonusCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Bonus / Other Income', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: dedCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Other Deduction (Loan / Penalty)', border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final emp = employees.firstWhere((e) => e['id'] == row['employee_id']);
              final newOte = double.tryParse(oteCtrl.text) ?? 0.0;
              final newBonus = double.tryParse(bonusCtrl.text) ?? 0.0;
              final newDed = double.tryParse(dedCtrl.text) ?? 0.0;
              setState(() {
                activeSheetRows[index] = _buildComputedRow(
                  emp,
                  ote: newOte,
                  overrideBonus: newBonus,
                  otherDeduction: newDed,
                );
              });
              Navigator.pop(ctx);
            },
            child: const Text('Update Row'),
          ),
        ],
      ),
    );
  }

  Future<void> _postPayrollToLedger() async {
    if (activeSheetRows.isEmpty) return;
    setState(() => isPosting = true);

    try {
      final db = await dbHelper.database;
      final compId = await dbHelper.getActiveCompanyId();
      final totals = _sheetTotals;

      for (final r in activeSheetRows) {
        await db.insert('payroll_runs', {
          'company_id': compId,
          'month_year': monthCtrl.text.trim(),
          'pay_date': payDateCtrl.text.trim(),
          'employee_id': r['employee_id'],
          'emp_code': r['emp_code'],
          'employee_name': r['full_name'],
          'employee_tin': r['tin'],
          'basic_salary': r['basic_salary'],
          'overtime': r['ote'],
          'taxable_allowance': r['taxable_allowance'],
          'non_taxable_allowance': r['non_taxable_allowance'],
          'other_non_taxable_allowance': r['other_non_taxable_allowance'],
          'bonus': r['bonus'],
          'gross_pay': r['gross_salary'],
          'taxable_income': r['taxable_gross_salary'],
          'income_tax': r['eit'],
          'employee_pension': r['pc_7'],
          'employer_pension': r['pc_11'],
          'other_deductions': r['other_deduction'],
          'net_pay': r['net_pay'],
        });
      }

      final ref = 'PAY-${monthCtrl.text.trim()}';
      final pDate = payDateCtrl.text.trim();

      // Debit 1: Salaries, OTE, Allowances & Bonus Expense
      if (totals['gross']! > 0 && (drSalaryExpAccId ?? '').isNotEmpty) {
        await dbHelper.postJournalLine(
          date: pDate,
          referenceNo: ref,
          accountId: drSalaryExpAccId!,
          description: 'Salaries, OTE, Allowances & Bonus (${monthCtrl.text})',
          debit: totals['gross']!,
          sourceType: 'Payroll',
        );
      }

      // Debit 2: Employer Pension Expense (11%)
      if (totals['pc11']! > 0 && (drEmployerPensionExpAccId ?? '').isNotEmpty) {
        await dbHelper.postJournalLine(
          date: pDate,
          referenceNo: ref,
          accountId: drEmployerPensionExpAccId!,
          description: 'Employer Pension Expense 11% (${monthCtrl.text})',
          debit: totals['pc11']!,
          sourceType: 'Payroll',
        );
      }

      // Credit 1: Net Pay Cash / Bank
      if (totals['net']! > 0 && (crNetPayCashAccId ?? '').isNotEmpty) {
        await dbHelper.postJournalLine(
          date: pDate,
          referenceNo: ref,
          accountId: crNetPayCashAccId!,
          description: 'Net Payroll Cash/Bank Payment (${monthCtrl.text})',
          credit: totals['net']!,
          sourceType: 'Payroll',
        );
      }

      // Credit 2: Employment Income Tax (EIT) Payable
      if (totals['eit']! > 0 && (crEitPayableAccId ?? '').isNotEmpty) {
        await dbHelper.postJournalLine(
          date: pDate,
          referenceNo: ref,
          accountId: crEitPayableAccId!,
          description: 'Employment Income Tax Payable (${monthCtrl.text})',
          credit: totals['eit']!,
          sourceType: 'Payroll',
        );
      }

      // Credit 3: Employee Pension Payable (7%)
      if (totals['pc7']! > 0 && (crEmpPension7AccId ?? '').isNotEmpty) {
        await dbHelper.postJournalLine(
          date: pDate,
          referenceNo: ref,
          accountId: crEmpPension7AccId!,
          description: 'Employee Pension Contribution Payable 7% (${monthCtrl.text})',
          credit: totals['pc7']!,
          sourceType: 'Payroll',
        );
      }

      // Credit 4: Employer Pension Payable (11%)
      if (totals['pc11']! > 0 && (crCompPension11AccId ?? '').isNotEmpty) {
        await dbHelper.postJournalLine(
          date: pDate,
          referenceNo: ref,
          accountId: crCompPension11AccId!,
          description: 'Employer Pension Contribution Payable 11% (${monthCtrl.text})',
          credit: totals['pc11']!,
          sourceType: 'Payroll',
        );
      }

      await _printOrExportPayrollPdf(isExport: false);
      await _loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Payroll Registration Sheet Saved & Posted (2 Dr / 4 Cr)!')),
      );
    } finally {
      if (mounted) setState(() => isPosting = false);
    }
  }

  Future<void> _printOrExportPayrollPdf({required bool isExport}) async {
    final pdf = pw.Document();
    final compName = companyProfile?['name']?.toString() ?? 'Company Name';
    final totals = _sheetTotals;
    final journalRows = _buildPayrollJournalRows();

    final tableRows = <List<String>>[
      ...activeSheetRows.map((r) => [
            r['emp_code'].toString(),
            r['full_name'].toString(),
            fmt.format(r['basic_salary']),
            fmt.format(r['ote']),
            fmt.format(r['taxable_allowance']),
            fmt.format(r['non_taxable_allowance']),
            fmt.format(r['other_non_taxable_allowance']),
            fmt.format(r['bonus']),
            fmt.format(r['gross_salary']),
            fmt.format(r['taxable_gross_salary']),
            fmt.format(r['eit']),
            fmt.format(r['pc_7']),
            fmt.format(r['other_deduction']),
            fmt.format(r['total_deduction']),
            fmt.format(r['net_pay']),
          ]),
      [
        'TOTAL',
        '${activeSheetRows.length} Staff',
        fmt.format(totals['basic']!),
        fmt.format(totals['ote']!),
        fmt.format(totals['taxAllow']!),
        fmt.format(totals['nonTaxAllow']!),
        fmt.format(totals['otherNonTaxAllow']!),
        fmt.format(totals['bonus']!),
        fmt.format(totals['gross']!),
        fmt.format(totals['taxableGross']!),
        fmt.format(totals['eit']!),
        fmt.format(totals['pc7']!),
        fmt.format(totals['otherDed']!),
        fmt.format(totals['totDed']!),
        fmt.format(totals['net']!),
      ],
    ];

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(16),
        build: (context) => [
          pw.Center(
            child: pw.Text(compName.toUpperCase(), style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold)),
          ),
          pw.Center(
            child: pw.Text('Payroll Registration Sheet', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
          ),
          pw.Center(
            child: pw.Text('Period: ${monthCtrl.text} | Pay Date: ${payDateCtrl.text}', style: const pw.TextStyle(fontSize: 10)),
          ),
          pw.SizedBox(height: 8),
          pw.TableHelper.fromTextArray(
            headers: [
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
            data: tableRows,
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 6.5, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF17365D)),
            cellStyle: const pw.TextStyle(fontSize: 6.5),
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
          ),
          if (journalRows.isNotEmpty) ...[
            pw.SizedBox(height: 12),
            pw.Text('Payroll Journal Entry (2 Debits & 4 Credits)', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 4),
            pw.TableHelper.fromTextArray(
              headers: ['Date', 'Acc ID', 'Account', 'Dr Balance', 'Cr Balance'],
              data: journalRows,
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 7.5, color: PdfColors.white),
              headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF17365D)),
              cellStyle: const pw.TextStyle(fontSize: 7.5),
              border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
            ),
          ],
          pw.SizedBox(height: 16),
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
    final filePath = p.join(docsDir.path, 'Payroll_Sheet_${monthCtrl.text}_${DateTime.now().millisecondsSinceEpoch}.pdf');
    final file = File(filePath);
    await file.writeAsBytes(bytes, flush: true);

    if (isExport || (!kIsWeb && Platform.isWindows)) {
      if (!kIsWeb && Platform.isWindows) {
        await Process.run('cmd', ['/c', 'start', '', filePath]);
      } else {
        await Printing.sharePdf(bytes: bytes, filename: 'Payroll_Sheet_${monthCtrl.text}.pdf');
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Payroll PDF exported to: $filePath')),
      );
    } else {
      await Printing.layoutPdf(onLayout: (_) async => bytes);
    }
  }
}

