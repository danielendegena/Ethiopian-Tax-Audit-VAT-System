import 'package:flutter/material.dart';
import 'database_helper.dart';

class PayrollScreen extends StatefulWidget {
  const PayrollScreen({super.key});

  @override
  State<PayrollScreen> createState() => _PayrollScreenState();
}

class _PayrollScreenState extends State<PayrollScreen> {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;
  List<Map<String, dynamic>> _employees = [];
  List<Map<String, dynamic>> _payrollRuns = [];

  static const List<String> allowanceTypes = [
    'None',
    'Medical Allowance',
    'Desert Allowance',
    'House Allowance',
    'Transport Allowance',
    'Other Allowance',
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final db = await _dbHelper.database;
    final emps = await db.query('employees', orderBy: 'full_name ASC');
    final runs =
        await db.query('payroll_runs', orderBy: 'pay_date DESC, id DESC');
    setState(() {
      _employees = emps;
      _payrollRuns = runs;
    });
  }

  /// New Ethiopian Employment Income Tax Brackets (0 - 2,000 Exempt, >14,000 35%)
  double _calculateIncomeTax(double taxableGross) {
    if (taxableGross <= 2000) return 0.0;
    if (taxableGross <= 4000) return (taxableGross * 0.15) - 300.0;
    if (taxableGross <= 7000) return (taxableGross * 0.20) - 500.0;
    if (taxableGross <= 10000) return (taxableGross * 0.25) - 850.0;
    if (taxableGross <= 14000) return (taxableGross * 0.30) - 1350.0;
    return (taxableGross * 0.35) - 2050.0;
  }
    void _showAddEmployeeDialog([Map<String, dynamic>? existing]) {
    final nameCtrl =
        TextEditingController(text: existing?['full_name'] ?? '');
    final tinCtrl = TextEditingController(text: existing?['tin'] ?? '');
    final posCtrl = TextEditingController(text: existing?['position'] ?? '');
    final basicCtrl = TextEditingController(
        text: (existing?['basic_salary'] ?? '').toString());
    final taxAllowCtrl = TextEditingController(
        text: (existing?['taxable_allowance'] ?? '0').toString());
    final nonTaxAllowCtrl = TextEditingController(
        text: (existing?['non_taxable_allowance'] ?? '0').toString());

    String taxAllowType =
        existing?['taxable_allowance_type'] ?? 'House Allowance';
    String nonTaxAllowType =
        existing?['non_taxable_allowance_type'] ?? 'Transport Allowance';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(existing == null ? 'Register Employee' : 'Edit Employee'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Employee Full Name *',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: tinCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Employee TIN',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: posCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Position / Title',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: basicCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Basic Salary (ETB) *',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: allowanceTypes.contains(taxAllowType)
                      ? taxAllowType
                      : 'None',
                  decoration: const InputDecoration(
                    labelText: 'Taxable Allowance Type',
                    border: OutlineInputBorder(),
                  ),
                  items: allowanceTypes
                      .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                      .toList(),
                  onChanged: (v) => setS(() => taxAllowType = v!),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: taxAllowCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Taxable Allowance Amount (ETB)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: allowanceTypes.contains(nonTaxAllowType)
                      ? nonTaxAllowType
                      : 'None',
                  decoration: const InputDecoration(
                    labelText: 'Non-Taxable Allowance Type',
                    border: OutlineInputBorder(),
                  ),
                  items: allowanceTypes
                      .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                      .toList(),
                  onChanged: (v) => setS(() => nonTaxAllowType = v!),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nonTaxAllowCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Non-Taxable Allowance Amount (ETB)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final db = await _dbHelper.database;
                final data = {
                  'full_name': nameCtrl.text.trim(),
                  'tin': tinCtrl.text.trim(),
                  'position': posCtrl.text.trim(),
                  'basic_salary': double.tryParse(basicCtrl.text) ?? 0.0,
                  'taxable_allowance_type': taxAllowType,
                  'taxable_allowance':
                      double.tryParse(taxAllowCtrl.text) ?? 0.0,
                  'non_taxable_allowance_type': nonTaxAllowType,
                  'non_taxable_allowance':
                      double.tryParse(nonTaxAllowCtrl.text) ?? 0.0,
                };
                if (existing == null) {
                  await db.insert('employees', data);
                } else {
                  await db.update('employees', data,
                      where: 'id = ?', whereArgs: [existing['id']]);
                }
                await _loadData();
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Save Employee'),
            ),
          ],
        ),
      ),
    );
  }
   void _showRunPayrollDialog(Map<String, dynamic> emp) {
    final dateCtrl = TextEditingController(
      text: DateTime.now().toIso8601String().split('T').first,
    );
    final otCtrl = TextEditingController(text: '0');
    final dedCtrl = TextEditingController(text: '0');

    final double basic = (emp['basic_salary'] as num?)?.toDouble() ?? 0.0;
    final double taxAllow =
        (emp['taxable_allowance'] as num?)?.toDouble() ?? 0.0;
    final double nonTaxAllow =
        (emp['non_taxable_allowance'] as num?)?.toDouble() ?? 0.0;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final double ot = double.tryParse(otCtrl.text) ?? 0.0;
          final double otherDed = double.tryParse(dedCtrl.text) ?? 0.0;

          final double taxableGrossPay = basic + taxAllow + ot;
          final double totalGrossPay = taxableGrossPay + nonTaxAllow;
          final double incomeTax = _calculateIncomeTax(taxableGrossPay);
          final double empPension7 = basic * 0.07;
          final double compPension11 = basic * 0.11;
          final double netPay =
              totalGrossPay - (incomeTax + empPension7 + otherDed);

          return AlertDialog(
            title: Text('Process Payroll: ${emp['full_name']}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: dateCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Pay Date (YYYY-MM-DD)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: otCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Overtime (OTE) (ETB)',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => setS(() {}),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: dedCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Other Deductions (ETB)',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => setS(() {}),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.teal.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        _row('Basic Salary:', basic.toStringAsFixed(2)),
                        _row(
                            'Taxable Allowance (${emp['taxable_allowance_type']}):',
                            taxAllow.toStringAsFixed(2)),
                        _row(
                            'Non-Taxable Allowance (${emp['non_taxable_allowance_type']}):',
                            nonTaxAllow.toStringAsFixed(2)),
                        _row('Taxable Gross Pay:',
                            taxableGrossPay.toStringAsFixed(2),
                            bold: true),
                        _row('Income Tax:', '- ${incomeTax.toStringAsFixed(2)}'),
                        _row('Employee Pension (7%):',
                            '- ${empPension7.toStringAsFixed(2)}'),
                        const Divider(),
                        _row('Net Pay:', 'ETB ${netPay.toStringAsFixed(2)}',
                            bold: true),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final db = await _dbHelper.database;
                  final dateStr = dateCtrl.text.trim();
                  final fsNo =
                      'PAY-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';

                  await db.insert('payroll_runs', {
                    'pay_date': dateStr,
                    'period_label': dateStr.substring(0, 7),
                    'emp_name': emp['full_name'],
                    'emp_tin': emp['tin'] ?? '',
                    'basic_salary': basic,
                    'taxable_allowance_type': emp['taxable_allowance_type'],
                    'taxable_allowance': taxAllow,
                    'non_taxable_allowance_type':
                        emp['non_taxable_allowance_type'],
                    'non_taxable_allowance': nonTaxAllow,
                    'overtime': ot,
                    'taxable_gross_pay': taxableGrossPay,
                    'total_gross_pay': totalGrossPay,
                    'income_tax': incomeTax,
                    'emp_pension_7': empPension7,
                    'comp_pension_11': compPension11,
                    'other_deductions': otherDed,
                    'net_pay': netPay,
                  });

                  await _dbHelper.saveSourceDocument(
                    docDate: dateStr,
                    docType: 'Payroll Payment Voucher',
                    fsNo: fsNo,
                    referenceNo: fsNo,
                    partyName: emp['full_name'].toString(),
                    partyTin: emp['tin']?.toString() ?? '',
                    description: 'Monthly Salary & Allowances',
                    hasVat: false,
                    baseAmount: totalGrossPay,
                    vatAmount: 0,
                    whtAmount: incomeTax,
                    netAmount: netPay,
                    paidAmount: netPay,
                    balanceDue: 0,
                    paymentMethod: 'Bank / Cash',
                  );

                  await _dbHelper.postJournalLine(
                    date: dateStr,
                    referenceNo: fsNo,
                    fsNo: fsNo,
                    accountId: '5100',
                    accountName: 'Salaries & Allowances Expense',
                    description: 'Salary Expense - ${emp['full_name']}',
                    debit: totalGrossPay,
                    credit: 0,
                    sourceType: 'Payroll',
                  );
                  await _dbHelper.postJournalLine(
                    date: dateStr,
                    referenceNo: fsNo,
                    fsNo: fsNo,
                    accountId: '5200',
                    accountName: 'Employer Pension Expense (11%)',
                    description: '11% Pension - ${emp['full_name']}',
                    debit: compPension11,
                    credit: 0,
                    sourceType: 'Payroll',
                  );
                  if (incomeTax > 0) {
                    await _dbHelper.postJournalLine(
                      date: dateStr,
                      referenceNo: fsNo,
                      fsNo: fsNo,
                      accountId: '2300',
                      accountName: 'Payroll Income Tax Payable',
                      description: 'Employee Tax - ${emp['full_name']}',
                      debit: 0,
                      credit: incomeTax,
                      sourceType: 'Payroll',
                    );
                  }
                  await _dbHelper.postJournalLine(
                    date: dateStr,
                    referenceNo: fsNo,
                    fsNo: fsNo,
                    accountId: '2400',
                    accountName: 'Pension Payable (7% + 11%)',
                    description: 'Pension Payable - ${emp['full_name']}',
                    debit: 0,
                    credit: empPension7 + compPension11,
                    sourceType: 'Payroll',
                  );
                  await _dbHelper.postJournalLine(
                    date: dateStr,
                    referenceNo: fsNo,
                    fsNo: fsNo,
                    accountId: '1010',
                    accountName: 'Cash at Bank',
                    description: 'Net Salary Paid - ${emp['full_name']}',
                    debit: 0,
                    credit: netPay + otherDed,
                    sourceType: 'Payroll',
                  );

                  await _loadData();
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('Post Payroll'),
              ),
            ],
          );
        },
      ),
    );
  }
   Widget _row(String l, String v, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              l,
              style: TextStyle(
                fontSize: 12,
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          Text(
            v,
            style: TextStyle(
              fontSize: 12,
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Payroll & Allowances')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddEmployeeDialog(),
        icon: const Icon(Icons.person_add),
        label: const Text('Add Employee'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          const Text(
            'Registered Employees (Tap "Pay" to Process)',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (_employees.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('No employees registered yet.'),
              ),
            ),
          ..._employees.map(
            (e) => Card(
              child: ListTile(
                title: Text(
                  '${e['full_name']} (${e['position'] ?? ''})',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  'Basic: ${e['basic_salary']} | Tax Allow (${e['taxable_allowance_type']}): ${e['taxable_allowance']}\n'
                  'Non-Tax Allow (${e['non_taxable_allowance_type']}): ${e['non_taxable_allowance']}',
                ),
                isThreeLine: true,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ElevatedButton(
                      onPressed: () => _showRunPayrollDialog(e),
                      child: const Text('Pay'),
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit, color: Colors.blue),
                      onPressed: () => _showAddEmployeeDialog(e),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Recent Payroll History',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          ..._payrollRuns.map(
            (r) => Card(
              color: Colors.teal.shade50,
              child: ListTile(
                title: Text('${r['emp_name']} • ${r['pay_date']}'),
                subtitle: Text(
                  'Taxable Gross: ${(r['taxable_gross_pay'] as num).toStringAsFixed(2)} | '
                  'Tax: ${(r['income_tax'] as num).toStringAsFixed(2)} | '
                  'Net Pay: ETB ${(r['net_pay'] as num).toStringAsFixed(2)}',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}


  
  
  
