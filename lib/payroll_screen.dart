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

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final db = await _dbHelper.database;
    final emps = await db.query('employees', orderBy: 'emp_id ASC');
    final runs = await db.query('payroll_runs', orderBy: 'id DESC');

    setState(() {
      _employees = emps;
      _payrollRuns = runs;
    });
  }
    Map<String, double> _calculateEthiopianPayroll({
    required double basicSalary,
    required double taxableAllowance,
    required double nonTaxableAllowance,
    required double overtime,
  }) {
    final grossPay = basicSalary + taxableAllowance + nonTaxableAllowance + overtime;
    final taxableIncome = basicSalary + taxableAllowance + overtime;

    double incomeTax = 0.0;
    if (taxableIncome <= 2000) {
      incomeTax = 0.0;
    } else if (taxableIncome <= 4000) {
      incomeTax = (taxableIncome * 0.15) - 300.0;
    } else if (taxableIncome <= 7000) {
      incomeTax = (taxableIncome * 0.20) - 500.0;
    } else if (taxableIncome <= 10000) {
      incomeTax = (taxableIncome * 0.25) - 850.0;
    } else if (taxableIncome <= 14000) {
      incomeTax = (taxableIncome * 0.30) - 1350.0;
    } else {
      incomeTax = (taxableIncome * 0.35) - 2050.0;
    }

    if (incomeTax < 0) incomeTax = 0.0;

    final employeePension = basicSalary * 0.07;
    final employerPension = basicSalary * 0.11;
    final netPay = grossPay - incomeTax - employeePension;

    return {
      'gross_pay': grossPay,
      'income_tax': incomeTax,
      'employee_pension': employeePension,
      'employer_pension': employerPension,
      'net_pay': netPay,
    };
  }
    void _showPayrollDialog([Map<String, dynamic>? existing]) {
    if (_employees.isEmpty && existing == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please register employees in Maintain -> Employees first!'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final now = DateTime.now();
    final defaultPeriod = '${now.year}-${now.month.toString().padLeft(2, '0')}';

    final periodCtrl = TextEditingController(text: existing?['pay_period'] ?? defaultPeriod);
    final empIdCtrl = TextEditingController(text: existing?['emp_id'] ?? '');
    final empNameCtrl = TextEditingController(text: existing?['emp_name'] ?? '');
    final basicCtrl = TextEditingController(text: (existing?['basic_salary'] ?? 0).toString());
    final taxAllowCtrl = TextEditingController(text: (existing?['taxable_allowance'] ?? 0).toString());
    final nonTaxAllowCtrl = TextEditingController(text: (existing?['non_taxable_allowance'] ?? 0).toString());
    final oteCtrl = TextEditingController(text: (existing?['overtime'] ?? 0).toString());

    String selectedEmpId = existing?['emp_id']?.toString() ??
        (_employees.isNotEmpty ? _employees.first['emp_id'].toString() : '');

    if (existing == null && _employees.isNotEmpty) {
      final first = _employees.first;
      empIdCtrl.text = first['emp_id'].toString();
      empNameCtrl.text = first['full_name'].toString();
      basicCtrl.text = (first['basic_salary'] ?? 0).toString();
      nonTaxAllowCtrl.text = (first['transport_allowance'] ?? 0).toString();
      taxAllowCtrl.text = (first['other_allowance'] ?? 0).toString();
      oteCtrl.text = (first['overtime_earnings'] ?? 0).toString();
    }

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final basic = double.tryParse(basicCtrl.text) ?? 0.0;
          final taxAllow = double.tryParse(taxAllowCtrl.text) ?? 0.0;
          final nonTaxAllow = double.tryParse(nonTaxAllowCtrl.text) ?? 0.0;
          final ote = double.tryParse(oteCtrl.text) ?? 0.0;

          final calc = _calculateEthiopianPayroll(
            basicSalary: basic,
            taxableAllowance: taxAllow,
            nonTaxableAllowance: nonTaxAllow,
            overtime: ote,
          );

          return AlertDialog(
            title: Text(existing == null ? 'Process Employee Payroll (OTE)' : 'Edit Payroll Entry'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: periodCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Payroll Month / Period (YYYY-MM) *',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_employees.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: DropdownButtonFormField<String>(
                        value: _employees.any((e) => e['emp_id'].toString() == selectedEmpId)
                            ? selectedEmpId
                            : _employees.first['emp_id'].toString(),
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Select Employee (from Maintain Employees) *',
                          border: OutlineInputBorder(),
                        ),
                        items: _employees.map((emp) {
                          return DropdownMenuItem<String>(
                            value: emp['emp_id'].toString(),
                            child: Text('${emp['emp_id']} - ${emp['full_name']} (${emp['basic_salary']} ETB)'),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            final matched = _employees.firstWhere((e) => e['emp_id'].toString() == val);
                            setDialogState(() {
                              selectedEmpId = val;
                              empIdCtrl.text = matched['emp_id'].toString();
                              empNameCtrl.text = matched['full_name'].toString();
                              basicCtrl.text = (matched['basic_salary'] ?? 0).toString();
                              nonTaxAllowCtrl.text = (matched['transport_allowance'] ?? 0).toString();
                              taxAllowCtrl.text = (matched['other_allowance'] ?? 0).toString();
                              oteCtrl.text = (matched['overtime_earnings'] ?? 0).toString();
                            });
                          }
                        },
                      ),
                    ),
                                    Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: basicCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setDialogState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Basic Salary (ETB)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: oteCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setDialogState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Overtime / OTE (ETB) *',
                            border: OutlineInputBorder(),
                            fillColor: Color(0xFFF3E5F5),
                            filled: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: nonTaxAllowCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setDialogState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Transport (Non-Tax)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: taxAllowCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setDialogState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Taxable Allowance',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.purple.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Gross Pay: ${calc['gross_pay']!.toStringAsFixed(2)} ETB\n'
                      'Income Tax: -${calc['income_tax']!.toStringAsFixed(2)} | Emp Pension (7%): -${calc['employee_pension']!.toStringAsFixed(2)}\n'
                      'Employer Pension (11%): ${calc['employer_pension']!.toStringAsFixed(2)} ETB\n'
                      'Net Pay: ${calc['net_pay']!.toStringAsFixed(2)} ETB',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () async {
                  if (empNameCtrl.text.trim().isEmpty) return;
                  final db = await _dbHelper.database;
                  final data = {
                    'pay_period': periodCtrl.text.trim(),
                    'emp_id': empIdCtrl.text.trim(),
                    'emp_name': empNameCtrl.text.trim(),
                    'basic_salary': basic,
                    'taxable_allowance': taxAllow,
                    'non_taxable_allowance': nonTaxAllow,
                    'overtime': ote,
                    'gross_pay': calc['gross_pay'],
                    'income_tax': calc['income_tax'],
                    'employee_pension': calc['employee_pension'],
                    'employer_pension': calc['employer_pension'],
                    'net_pay': calc['net_pay'],
                  };

                  if (existing == null) {
                    await db.insert('payroll_runs', data);
                  } else {
                    await db.update('payroll_runs', data, where: 'id = ?', whereArgs: [existing['id']]);
                  }

                  if (context.mounted) Navigator.pop(context);
                  _loadData();
                },
                child: const Text('Save Payroll'),
              ),
            ],
          );
        },
      ),
    );
  }
   Future<void> _deletePayroll(int id) async {
    final db = await _dbHelper.database;
    await db.delete('payroll_runs', where: 'id = ?', whereArgs: [id]);
    _loadData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Payroll & Pension (ET Tax Law)')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showPayrollDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Process Employee Payroll'),
      ),
      body: _payrollRuns.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'No payroll processed yet. Tap below to select an employee from Maintain Employees and enter Overtime (OTE).',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _payrollRuns.length,
              itemBuilder: (context, index) {
                final p = _payrollRuns[index];
                return Card(
                  child: ListTile(
                    title: Text(
                      '[${p['pay_period']}] ${p['emp_id']} - ${p['emp_name']}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      'Basic: ${p['basic_salary']} | OTE: ${p['overtime']} | Gross: ${p['gross_pay']} ETB\n'
                      'Tax: ${p['income_tax']} | Pen(7%/11%): ${p['employee_pension']}/${p['employer_pension']} | Net: ${p['net_pay']} ETB',
                    ),
                    isThreeLine: true,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit, color: Colors.blue),
                          onPressed: () => _showPayrollDialog(p),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () => _deletePayroll(p['id']),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}


  
                  
  
  
