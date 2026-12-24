
import 'package:flutter/material.dart';
import 'database_helper.dart';

class PayrollScreen extends StatefulWidget {
  const PayrollScreen({super.key});

  @override
  State<PayrollScreen> createState() => _PayrollScreenState();
}

class _PayrollScreenState extends State<PayrollScreen> {
  final DatabaseHelper dbHelper = DatabaseHelper.instance;

  final TextEditingController employeeIdController =
      TextEditingController();
  final TextEditingController fullNameController =
      TextEditingController();
  final TextEditingController positionController =
      TextEditingController();
  final TextEditingController basicSalaryController =
      TextEditingController();
  final TextEditingController allowanceController =
      TextEditingController();
  final TextEditingController otherDeductionController =
      TextEditingController();

  bool loading = false;

  List<Map<String, dynamic>> employees = [];

  double basicSalary = 0;
  double allowance = 0;
  double employeePension = 0;
  double employerPension = 0;
  double employmentTax = 0;
  double netSalary = 0;

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    employeeIdController.dispose();
    fullNameController.dispose();
    positionController.dispose();
    basicSalaryController.dispose();
    allowanceController.dispose();
    otherDeductionController.dispose();
    super.dispose();
  }

  double numberValue(TextEditingController controller) {
    return double.tryParse(controller.text.trim()) ?? 0;
  }

  void calculatePayroll() {
    basicSalary = numberValue(basicSalaryController);
    allowance = numberValue(allowanceController);

    employeePension = basicSalary * 0.07;
    employerPension = basicSalary * 0.11;

    double taxableIncome = basicSalary + allowance;

    employmentTax = calculateEmploymentTax(taxableIncome);

    double otherDeduction =
        numberValue(otherDeductionController);

    netSalary = taxableIncome -
        employeePension -
        employmentTax -
        otherDeduction;

    setState(() {});
  }

  // Ethiopian employment income tax calculation.
  // Confirm applicable tax rules before production use.
  double calculateEmploymentTax(double income) {
    if (income <= 0) return 0;
    if (income <= 2000) return 0;
    if (income <= 4000) return income * 0.15 - 300;
    if (income <= 7000) return income * 0.20 - 500;
    if (income <= 10000) return income * 0.25 - 850;
    if (income <= 14000) return income * 0.30 - 1350;
    return income * 0.35 - 2050;
  }

  void clearForm() {
    employeeIdController.clear();
    fullNameController.clear();
    positionController.clear();
    basicSalaryController.clear();
    allowanceController.clear();
    otherDeductionController.clear();

    setState(() {
      basicSalary = 0;
      allowance = 0;
      employeePension = 0;
      employerPension = 0;
      employmentTax = 0;
      netSalary = 0;
    });
  }

  Widget payrollField(
    String label,
    TextEditingController controller, {
    bool numeric = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: TextField(
        controller: controller,
        keyboardType: numeric
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        onChanged: (_) {
          calculatePayroll();
        },
      ),
    );
  }

  Widget resultRow(String title, double amount) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: Text(title)),
          Text(
            amount.toStringAsFixed(2),
            style: const TextStyle(
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  
  Widget sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: Colors.blue,
        ),
      ),
    );
  }

  Widget summaryCard(String title, double amount) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Text(title),
            const SizedBox(height: 8),
            Text(
              amount.toStringAsFixed(2),
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> saveEmployee() async {
    if (fullNameController.text.trim().isEmpty ||
        employeeIdController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Employee ID and Full Name are required.'),
        ),
      );
      return;
    }

    setState(() => loading = true);

    try {
      // Database integration will be connected to the
      // existing DatabaseHelper methods after verification.
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Employee information validated. Database save integration is pending.',
          ),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('AF Training - Payroll'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: clearForm,
            icon: const Icon(Icons.refresh),
            tooltip: 'Clear Form',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            sectionTitle('Employee Registration'),

            payrollField('Employee ID', employeeIdController),
            payrollField('Full Name', fullNameController),
            payrollField('Position', positionController),

            const Divider(height: 30),

            sectionTitle('Monthly Payroll Registration'),

            payrollField(
              'Basic Salary (ETB)',
              basicSalaryController,
              numeric: true,
            ),
            payrollField(
              'Allowances (ETB)',
              allowanceController,
              numeric: true,
            ),
            payrollField(
              'Other Deductions (ETB)',
              otherDeductionController,
              numeric: true,
            ),

            const SizedBox(height: 12),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: calculatePayroll,
                icon: const Icon(Icons.calculate),
                label: const Text('Calculate Payroll'),
              ),
            ),

            const Divider(height: 35),

            sectionTitle('Payroll Calculation Results'),

            summaryCard('Basic Salary', basicSalary),
            summaryCard('Total Allowances', allowance),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    resultRow(
                      'Employee Pension (7%)',
                      employeePension,
                    ),
                    resultRow(
                      'Employer Pension (11%)',
                      employerPension,
                    ),
                    resultRow(
                      'Employment Income Tax',
                      employmentTax,
                    ),
                    resultRow(
                      'Net Salary',
                      netSalary,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: loading ? null : saveEmployee,
                icon: const Icon(Icons.save),
                label: Text(
                  loading ? 'Please Wait...' : 'Save Payroll',
                ),
              ),
            ),

            const SizedBox(height: 15),

            OutlinedButton.icon(
              onPressed: clearForm,
              icon: const Icon(Icons.clear),
              label: const Text('Clear Form'),
            ),

            const SizedBox(height: 25),

            const Center(
              child: Text(
                'AF Training Academy',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.blue,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
