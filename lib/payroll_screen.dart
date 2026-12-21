import 'package:flutter/material.dart';
import 'database_helper.dart';

class PayrollScreen extends StatefulWidget {
  const PayrollScreen({super.key});

  @override
  State<PayrollScreen> createState() => _PayrollScreenState();
}

class _PayrollScreenState extends State<PayrollScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _tinController = TextEditingController();
  final _basicSalaryController = TextEditingController();
  final _taxableAllowanceController = TextEditingController(text: '0');
  final _nonTaxableAllowanceController = TextEditingController(text: '0');
  final _otherDeductionController = TextEditingController(text: '0');

  double basicSalary = 0.0;
  double taxableAllowance = 0.0;
  double nonTaxableAllowance = 0.0;
  double grossSalary = 0.0;
  double taxableIncome = 0.0;
  double incomeTax = 0.0;
  double employeePension = 0.0;
  double employerPension = 0.0;
  double otherDeduction = 0.0;
  double netPay = 0.0;

  void _calculatePayroll() {
    setState(() {
      basicSalary = double.tryParse(_basicSalaryController.text) ?? 0.0;
      taxableAllowance = double.tryParse(_taxableAllowanceController.text) ?? 0.0;
      nonTaxableAllowance = double.tryParse(_nonTaxableAllowanceController.text) ?? 0.0;
      otherDeduction = double.tryParse(_otherDeductionController.text) ?? 0.0;

      grossSalary = basicSalary + taxableAllowance + nonTaxableAllowance;
      taxableIncome = basicSalary + taxableAllowance;

      if (taxableIncome <= 2000) {
        incomeTax = 0.0;
      } else if (taxableIncome <= 4000) {
        incomeTax = (taxableIncome * 0.15) - 300;
      } else if (taxableIncome <= 7000) {
        incomeTax = (taxableIncome * 0.20) - 500;
      } else if (taxableIncome <= 10000) {
        incomeTax = (taxableIncome * 0.25) - 850;
      } else if (taxableIncome <= 14000) {
        incomeTax = (taxableIncome * 0.30) - 1350;
      } else {
        incomeTax = (taxableIncome * 0.35) - 2050;
      }

      employeePension = basicSalary * 0.07;
      employerPension = basicSalary * 0.11;
      netPay = grossSalary - incomeTax - employeePension - otherDeduction;
    });
  }

  Future<void> _savePayroll() async {
    if (!_formKey.currentState!.validate()) return;
    _calculatePayroll();

    final db = await DatabaseHelper.instance.database;
    final now = DateTime.now();
    final dateStr = "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
    final empName = _nameController.text.trim();
    final ref = 'PAY-${now.millisecondsSinceEpoch.toString().substring(7)}';

    await db.insert('payroll_runs', {
      'pay_date': dateStr,
      'fiscal_year': now.year,
      'fiscal_month': now.month,
      'employee_name': empName,
      'employee_tin': _tinController.text.trim(),
      'basic_salary': basicSalary,
      'taxable_allowance': taxableAllowance,
      'non_taxable_allowance': nonTaxableAllowance,
      'overtime': 0.0,
      'gross_pay': grossSalary,
      'income_tax': incomeTax,
      'employee_pension_7': employeePension,
      'employer_pension_11': employerPension,
      'net_pay': netPay,
    });

    // Peachtree Double-Entry Auto-Posting
    await DatabaseHelper.instance.postJournalLine(
      date: dateStr,
      refNo: ref,
      description: 'Salary Expense - $empName',
      accountCode: '5100',
      debit: grossSalary,
      sourceModule: 'PAYROLL',
    );
    await DatabaseHelper.instance.postJournalLine(
      date: dateStr,
      refNo: ref,
      description: 'Employer Pension 11% - $empName',
      accountCode: '5110',
      debit: employerPension,
      sourceModule: 'PAYROLL',
    );
    if (incomeTax > 0) {
      await DatabaseHelper.instance.postJournalLine(
        date: dateStr,
        refNo: ref,
        description: 'Income Tax Payable - $empName',
        accountCode: '2120',
        credit: incomeTax,
        sourceModule: 'PAYROLL',
      );
    }
    if ((employeePension + employerPension) > 0) {
      await DatabaseHelper.instance.postJournalLine(
        date: dateStr,
        refNo: ref,
        description: 'Pension Payable 18% - $empName',
        accountCode: '2130',
        credit: employeePension + employerPension,
        sourceModule: 'PAYROLL',
      );
    }
    await DatabaseHelper.instance.postJournalLine(
      date: dateStr,
      refNo: ref,
      description: 'Net Salary Paid - $empName',
      accountCode: '1020',
      credit: netPay + otherDeduction,
      sourceModule: 'PAYROLL',
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('የደመወዝ፣ ጡረታ እና የሂሳብ መዝገብ (Journal) በትክክል ተመዝግቧል!'),
        backgroundColor: Colors.green,
      ),
    );

    _nameController.clear();
    _tinController.clear();
    _basicSalaryController.clear();
    _taxableAllowanceController.text = '0';
    _nonTaxableAllowanceController.text = '0';
    _otherDeductionController.text = '0';
    _calculatePayroll();
  }
    @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('የደመወዝ እና ጡረታ (Payroll & Pension)'),
        backgroundColor: Colors.teal.shade800,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'የሰራተኛ ሙሉ ስም (Employee Name)',
                  border: OutlineInputBorder(),
                ),
                validator: (val) => val == null || val.isEmpty ? 'ስም ያስገቡ' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _tinController,
                decoration: const InputDecoration(
                  labelText: 'የሰራተኛ TIN ቁጥር (አማራጭ)',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _basicSalaryController,
                decoration: const InputDecoration(
                  labelText: 'መነሻ ደመወዝ (Basic Salary ETB)',
                  border: OutlineInputBorder(),
                ),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => _calculatePayroll(),
                validator: (val) => val == null || val.isEmpty ? 'ደመወዝ ያስገቡ' : null,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _taxableAllowanceController,
                      decoration: const InputDecoration(
                        labelText: 'Taxable Allowance',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => _calculatePayroll(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _nonTaxableAllowanceController,
                      decoration: const InputDecoration(
                        labelText: 'Non-Taxable Allow.',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => _calculatePayroll(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _otherDeductionController,
                decoration: const InputDecoration(
                  labelText: 'ሌሎች ተቀናሾች (Other Deductions)',
                  border: OutlineInputBorder(),
                ),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => _calculatePayroll(),
              ),
              const SizedBox(height: 14),
              Card(
                color: Colors.teal.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    children: [
                      _payRow('ጠቅላላ ደመወዝ (Gross Pay):', grossSalary),
                      _payRow('የሥራ ግብር (Income Tax):', -incomeTax),
                      _payRow('የሰራተኛ ጡረታ (7%):', -employeePension),
                      _payRow('የአሰሪ ጡረታ (11% Expense):', employerPension),
                      const Divider(),
                      _payRow('የተጣራ ተከፋይ (Net Pay):', netPay, isBold: true),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: _savePayroll,
                icon: const Icon(Icons.save),
                label: const Text('ደመወዝ መዝግብ (Save Payroll)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal.shade800,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _payRow(String label, double val, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
          Text('${val.toStringAsFixed(2)} ETB', style: TextStyle(fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
        ],
      ),
    );
  }
}

