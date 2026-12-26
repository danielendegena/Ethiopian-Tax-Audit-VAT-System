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
  List<Map<String, dynamic>> payrollHistory = [];
  List<Map<String, dynamic>> activeSheetRows = [];
  Map<String, dynamic>? companyProfile;

  int? selectedSingleEmpId;
  final monthCtrl = TextEditingController(text: DateFormat('yyyy-MM').format(DateTime.now()));
  final payDateCtrl = TextEditingController(text: DateFormat('yyyy-MM-dd').format(DateTime.now()));

  String? salaryExpAccId;
  String? pensionExpAccId;
  String? eitPayAccId;
  String? pensionPayAccId;
  String? netPayCashAccId;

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
    final comp = await dbHelper.getCompanyProfile();
    final emps = await db.query('employees', orderBy: 'emp_code ASC, full_name ASC');
    final coa = await dbHelper.getChartOfAccounts();
    final hist = await db.query('payroll_runs', orderBy: 'pay_date DESC, id ASC');

    if (!mounted) return;
    setState(() {
      companyProfile = comp;
      employees = emps;
      accounts = coa;
      payrollHistory = hist;
    });
  }

  Map<String, dynamic> _buildComputedRow(
    Map<String, dynamic> emp, {
    double ote = 0.0,
    double otherDeduction = 0.0,
  }) {
    final basic = (emp['basic_salary'] as num?)?.toDouble() ?? 0.0;
    final taxAllow = (emp['taxable_allowance'] as num?)?.toDouble() ?? 0.0;
    final nonTaxAllow = (emp['non_taxable_allowance'] as num?)?.toDouble() ?? 0.0;
    final isPerm = (emp['is_permanent'] ?? 1) == 1;

    final grossSalary = basic + ote + taxAllow + nonTaxAllow;
    final taxableGrossSalary = (grossSalary - nonTaxAllow).clamp(0.0, double.infinity);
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
    final exists = activeSheetRows.any((r) => r['employee_id'] == empId);
    if (exists) return;
    final emp = employees.firstWhere((e) => e['id'] == empId);
    setState(() {
      activeSheetRows.add(_buildComputedRow(emp));
    });
  }
    @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Payroll Registration Sheet'),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF17365D),
              ),
              onPressed: activeSheetRows.isEmpty ? null : _printPayrollSheetPdf,
              icon: const Icon(Icons.print, size: 18),
              label: const Text('Print / PDF', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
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
                                firstDate: DateTime(2015),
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
                    const SizedBox(height: 12),
                    const Text(
                      'General Ledger Account ID Mapping',
                      style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D)),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: _buildAccDropdown('Salaries & Wages Expense', salaryExpAccId, (v) => setState(() => salaryExpAccId = v))),
                        const SizedBox(width: 8),
                        Expanded(child: _buildAccDropdown('Employer Pension Exp (11%)', pensionExpAccId, (v) => setState(() => pensionExpAccId = v))),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: _buildAccDropdown('Employment Income Tax Payable', eitPayAccId, (v) => setState(() => eitPayAccId = v))),
                        const SizedBox(width: 8),
                        Expanded(child: _buildAccDropdown('Pension Payable (7%+11%)', pensionPayAccId, (v) => setState(() => pensionPayAccId = v))),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _buildAccDropdown('Net Pay Cash / Bank Account', netPayCashAccId, (v) => setState(() => netPayCashAccId = v)),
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
                        'Payroll Registration Sheet (Tap Row to Edit OTE / Other Deduction)',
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
                            DataColumn(label: Text('Gross Salary'), numeric: true),
                            DataColumn(label: Text('Taxable Gross Salary'), numeric: true),
                            DataColumn(label: Text('EIT'), numeric: true),
                            DataColumn(label: Text('PC (7%)'), numeric: true),
                            DataColumn(label: Text('Other Deduction'), numeric: true),
                            DataColumn(label: Text('Total Deduction'), numeric: true),
                            DataColumn(label: Text('Net Pay'), numeric: true),
                          ],
                          rows: List.generate(activeSheetRows.length, (idx) {
                            final r = activeSheetRows[idx];
                            return DataRow(
                              onSelectChanged: (_) => _editRowOteAndDeduction(idx),
                              cells: [
                                DataCell(Text(r['emp_code'].toString())),
                                DataCell(Text(r['full_name'].toString(), style: const TextStyle(fontWeight: FontWeight.bold))),
                                DataCell(Text(fmt.format(r['basic_salary']))),
                                DataCell(Text(fmt.format(r['ote']), style: const TextStyle(color: Colors.indigo, fontWeight: FontWeight.w600))),
                                DataCell(Text(fmt.format(r['taxable_allowance']))),
                                DataCell(Text(fmt.format(r['non_taxable_allowance']))),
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
                        ),
                      ),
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
                          label: Text(isPosting ? 'Posting Payroll...' : 'POST PAYROLL & SAVE REGISTRATION SHEET'),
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

  void _editRowOteAndDeduction(int index) {
    final row = activeSheetRows[index];
    final oteCtrl = TextEditingController(text: row['ote'].toString());
    final dedCtrl = TextEditingController(text: row['other_deduction'].toString());

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Edit OTE & Deductions — ${row['full_name']}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: oteCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Overtime Earnings (OTE)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: dedCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Other Deductions (Loan / Penalty)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final emp = employees.firstWhere((e) => e['id'] == row['employee_id']);
              final newOte = double.tryParse(oteCtrl.text) ?? 0.0;
              final newDed = double.tryParse(dedCtrl.text) ?? 0.0;
              setState(() {
                activeSheetRows[index] = _buildComputedRow(emp, ote: newOte, otherDeduction: newDed);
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
      double totalGross = 0.0;
      double totalEit = 0.0;
      double totalPc7 = 0.0;
      double totalPc11 = 0.0;
      double totalOtherDed = 0.0;
      double totalNetPay = 0.0;

      for (final r in activeSheetRows) {
        totalGross += (r['gross_salary'] as double);
        totalEit += (r['eit'] as double);
        totalPc7 += (r['pc_7'] as double);
        totalPc11 += (r['pc_11'] as double);
        totalOtherDed += (r['other_deduction'] as double);
        totalNetPay += (r['net_pay'] as double);

        await db.insert('payroll_runs', {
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

      if (totalGross > 0 && (salaryExpAccId ?? '').isNotEmpty) {
        await dbHelper.postJournalLine(
          date: pDate,
          referenceNo: ref,
          accountId: salaryExpAccId!,
          description: 'Salaries, OTE & Allowances (${monthCtrl.text})',
          debit: totalGross,
          sourceType: 'Payroll',
        );
      }

      if (totalPc11 > 0 && (pensionExpAccId ?? '').isNotEmpty) {
        await dbHelper.postJournalLine(
          date: pDate,
          referenceNo: ref,
          accountId: pensionExpAccId!,
          description: 'Employer Pension Contribution 11% (${monthCtrl.text})',
          debit: totalPc11,
          sourceType: 'Payroll',
        );
      }

      if (totalEit > 0 && (eitPayAccId ?? '').isNotEmpty) {
        await dbHelper.postJournalLine(
          date: pDate,
          referenceNo: ref,
          accountId: eitPayAccId!,
          description: 'Employment Income Tax Payable (${monthCtrl.text})',
          credit: totalEit,
          sourceType: 'Payroll',
        );
      }

      if ((totalPc7 + totalPc11) > 0 && (pensionPayAccId ?? '').isNotEmpty) {
        await dbHelper.postJournalLine(
          date: pDate,
          referenceNo: ref,
          accountId: pensionPayAccId!,
          description: 'Pension Contribution Payable 7% + 11% (${monthCtrl.text})',
          credit: totalPc7 + totalPc11,
          sourceType: 'Payroll',
        );
      }

      final netDisbursed = totalNetPay + totalOtherDed;
      if (netDisbursed > 0 && (netPayCashAccId ?? '').isNotEmpty) {
        await dbHelper.postJournalLine(
          date: pDate,
          referenceNo: ref,
          accountId: netPayCashAccId!,
          description: 'Net Payroll Disbursement (${monthCtrl.text})',
          credit: totalNetPay,
          sourceType: 'Payroll',
        );
      }

      await _loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Payroll Registration Sheet Saved & Posted to General Ledger!')),
      );
    } finally {
      if (mounted) setState(() => isPosting = false);
    }
  }

  Future<void> _printPayrollSheetPdf() async {
    final pdf = pw.Document();
    final compName = companyProfile?['name']?.toString() ?? 'Company Name';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(20),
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
          pw.SizedBox(height: 10),
          pw.TableHelper.fromTextArray(
            headers: [
              'ID',
              'Name',
              'Basic',
              'OTE',
              'Tax Allow',
              'Non-Tax',
              'Gross',
              'Taxable',
              'EIT',
              'PC (7%)',
              'Other Ded',
              'Tot Ded',
              'Net Pay',
            ],
            data: activeSheetRows.map((r) {
              return [
                r['emp_code'].toString(),
                r['full_name'].toString(),
                fmt.format(r['basic_salary']),
                fmt.format(r['ote']),
                fmt.format(r['taxable_allowance']),
                fmt.format(r['non_taxable_allowance']),
                fmt.format(r['gross_salary']),
                fmt.format(r['taxable_gross_salary']),
                fmt.format(r['eit']),
                fmt.format(r['pc_7']),
                fmt.format(r['other_deduction']),
                fmt.format(r['total_deduction']),
                fmt.format(r['net_pay']),
              ];
            }).toList(),
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF17365D)),
            cellStyle: const pw.TextStyle(fontSize: 8),
          ),
        ],
      ),
    );

    final Uint8List bytes = await pdf.save();
    if (!kIsWeb && Platform.isWindows) {
      final docsDir = await getApplicationDocumentsDirectory();
      final filePath = p.join(docsDir.path, 'Payroll_Sheet_${monthCtrl.text}_${DateTime.now().millisecondsSinceEpoch}.pdf');
      final file = File(filePath);
      await file.writeAsBytes(bytes, flush: true);
      await Process.run('cmd', ['/c', 'start', '', filePath]);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('PDF saved & opened: $filePath')),
      );
    } else {
      await Printing.layoutPdf(onLayout: (_) async => bytes);
    }
  }
}
