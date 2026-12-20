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
  double employeePension = 0.0; // 7%
  double employerPension = 0.0; // 11%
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

      // Updated Ethiopian Employment Income Tax Brackets (Above 2,000 ETB)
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

      // Pension is calculated on Basic Salary (7% Employee, 11% Employer)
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

    // Record in transactions / payroll journal
    await db.insert('transactions', {
      'date': dateStr,
      'type': 'PAYROLL',
      'reference': 'PAY-${now.millisecondsSinceEpoch.toString().substring(7)}',
      'party_name': _nameController.text.trim(),
      'tin': _tinController.text.trim(),
      'description': 'Monthly Salary & Pension - ${_nameController.text.trim()}',
      'subtotal': grossSalary,
      'vat_type': 'EXEMPT',
      'vat_amount': 0.0,
      'wht_rate': 0.0,
      'wht_amount': incomeTax, // Storing Employment Income Tax here for tax audit tracking
      'total_amount': netPay,
      'payment_method': 'Bank/Cash',
    });

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('የደመወዝ እና ጡረታ መረጃ በትክክል ተመዝግቧል! (Payroll Saved)'),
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
              const SizedBox(height: 12),
              TextFormField(
                controller: _tinController,
                decoration: const InputDecoration(
                  labelText: 'የሰራተኛ TIN ቁጥር (አማራጭ)',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _basicSalaryController,
                decoration: const InputDecoration(
                  labelText: 'መሰረታዊ ደመወዝ (Basic Salary - ETB)',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                onChanged: (_) => _calculatePayroll(),
                validator: (val) => (double.tryParse(val ?? '') ?? 0) <= 0 ? 'ትክክለኛ ደመወዝ ያስገቡ' : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _taxableAllowanceController,
                      decoration: const InputDecoration(
                        labelText: 'ታክስ የሚከፈልበት አበል',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                      onChanged: (_) => _calculatePayroll(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _nonTaxableAllowanceController,
                      decoration: const InputDecoration(
                        labelText: 'ከታክስ ነጻ አበል (Transport)',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                      onChanged: (_) => _calculatePayroll(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _otherDeductionController,
                decoration: const InputDecoration(
                  labelText: 'ሌሎች ተቀናሾች (ብድር/ቅጣት - Other Deductions)',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                onChanged: (_) => _calculatePayroll(),
              ),
              const SizedBox(height: 20),
              Card(
                color: Colors.teal.shade50,
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'የደመወዝ ስሌት ማጠቃለያ (Payroll Summary)',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      const Divider(),
                      _summaryRow('ጠቅላላ ደመወዝ (Gross Salary):', grossSalary),
                      _summaryRow('ታክስ የሚከፈልበት (Taxable):', taxableIncome),
                      _summaryRow('የስራ ግብር (Income Tax):', incomeTax, isDeduction: true),
                      _summaryRow('የሰራተኛ ጡረታ (7% Pension):', employeePension, isDeduction: true),
                      _summaryRow('የአሰሪ ጡረታ (11% Employer):', employerPension),
                      const Divider(),
                      _summaryRow('የተጣራ ተከፋይ (Net Pay):', netPay, isTotal: true),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: _savePayroll,
                icon: const Icon(Icons.save),
                label: const Text('ደመወዝ መዝግብ (Save Payroll)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal.shade800,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summaryRow(String label, double amount, {bool isDeduction = false, bool isTotal = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
              fontSize: isTotal ? 16 : 14,
            ),
          ),
          Text(
            '${isDeduction ? "-" : ""}${amount.toStringAsFixed(2)} ETB',
            style: TextStyle(
              fontWeight: isTotal ? FontWeight.bold : FontWeight.w600,
              fontSize: isTotal ? 16 : 14,
              color: isTotal
                  ? Colors.teal.shade900
                  : (isDeduction ? Colors.red.shade700 : Colors.black87),
            ),
          ),
        ],
      ),
    );
  }
}
