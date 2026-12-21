import 'package:flutter/material.dart';
import 'database_helper.dart';

class PayrollScreen extends StatefulWidget {
  const PayrollScreen({super.key});

  @override
  State<PayrollScreen> createState() => _PayrollScreenState();
}

class _PayrollScreenState extends State<PayrollScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _tinCtrl = TextEditingController();
  final _basicCtrl = TextEditingController();
  final _transportCtrl = TextEditingController(text: '0');
  final _perDiemCtrl = TextEditingController(text: '0');
  final _medUniformCtrl = TextEditingController(text: '0');
  final _housingCtrl = TextEditingController(text: '0');
  final _positionCtrl = TextEditingController(text: '0');
  final _bonusCtrl = TextEditingController(text: '0');
  final _overtimeCtrl = TextEditingController(text: '0');
  final _deductionCtrl = TextEditingController(text: '0');

  List<Map<String, dynamic>> _savedEmployees = [];

  double basic = 0, exemptTrans = 0, taxableTrans = 0, perDiem = 0, medUni = 0;
  double housing = 0, position = 0, bonus = 0, overtime = 0, otherDed = 0;
  double totalNonTaxable = 0, totalTaxableAllow = 0, grossPay = 0, taxableIncome = 0;
  double incomeTax = 0, empPen7 = 0, compPen11 = 0, netPay = 0;

  @override
  void initState() {
    super.initState();
    _loadSavedEmployees();
  }

  Future<void> _loadSavedEmployees() async {
    try {
      final db = await DatabaseHelper.instance.database;
      final list = await db.query('employees', orderBy: 'emp_name ASC');
      setState(() => _savedEmployees = list);
    } catch (_) {}
  }

  void _calculatePayroll() {
    setState(() {
      basic = double.tryParse(_basicCtrl.text) ?? 0.0;
      double rawTrans = double.tryParse(_transportCtrl.text) ?? 0.0;
      perDiem = double.tryParse(_perDiemCtrl.text) ?? 0.0;
      medUni = double.tryParse(_medUniformCtrl.text) ?? 0.0;
      housing = double.tryParse(_housingCtrl.text) ?? 0.0;
      position = double.tryParse(_positionCtrl.text) ?? 0.0;
      bonus = double.tryParse(_bonusCtrl.text) ?? 0.0;
      overtime = double.tryParse(_overtimeCtrl.text) ?? 0.0;
      otherDed = double.tryParse(_deductionCtrl.text) ?? 0.0;

      // Ethiopian Tax Law: Transport exempt up to 2,200 ETB or 25% of basic salary
      double maxExemptTrans = (basic * 0.25) < 2200.0 ? (basic * 0.25) : 2200.0;
      if (basic > 0 && maxExemptTrans < 600.0) maxExemptTrans = 600.0;
      exemptTrans = rawTrans <= maxExemptTrans ? rawTrans : maxExemptTrans;
      taxableTrans = rawTrans > maxExemptTrans ? (rawTrans - maxExemptTrans) : 0.0;

      totalNonTaxable = exemptTrans + perDiem + medUni;
      totalTaxableAllow = taxableTrans + housing + position + bonus + overtime;
      grossPay = basic + totalNonTaxable + totalTaxableAllow;
      taxableIncome = basic + totalTaxableAllow;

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

      empPen7 = basic * 0.07;
      compPen11 = basic * 0.11;
      netPay = grossPay - incomeTax - empPen7 - otherDed;
    });
  }

  Future<void> _savePayroll() async {
    if (!_formKey.currentState!.validate()) return;
    _calculatePayroll();

    final db = await DatabaseHelper.instance.database;
    final now = DateTime.now();
    final dateStr = "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
    final empName = _nameCtrl.text.trim();
    final ref = 'PAY-${now.millisecondsSinceEpoch.toString().substring(7)}';

    await db.insert('payroll_runs', {
      'pay_date': dateStr,
      'fiscal_year': now.year,
      'fiscal_month': now.month,
      'employee_name': empName,
      'employee_tin': _tinCtrl.text.trim(),
      'basic_salary': basic,
      'transport_non_tax': exemptTrans,
      'per_diem_non_tax': perDiem,
      'medical_uniform_non_tax': medUni,
      'housing_allowance': housing,
      'position_allowance': position,
      'bonus_commission': bonus,
      'taxable_allowance': totalTaxableAllow,
      'non_taxable_allowance': totalNonTaxable,
      'overtime': overtime,
      'gross_pay': grossPay,
      'income_tax': incomeTax,
      'employee_pension_7': empPen7,
      'employer_pension_11': compPen11,
      'net_pay': netPay,
    });

    await DatabaseHelper.instance.postJournalLine(date: dateStr, refNo: ref, description: 'Gross Salary & Allow - $empName', accountCode: '5100', debit: grossPay, sourceModule: 'PAYROLL');
    await DatabaseHelper.instance.postJournalLine(date: dateStr, refNo: ref, description: 'Employer Pension 11% - $empName', accountCode: '5110', debit: compPen11, sourceModule: 'PAYROLL');
    if (incomeTax > 0) {
      await DatabaseHelper.instance.postJournalLine(date: dateStr, refNo: ref, description: 'Income Tax Payable - $empName', accountCode: '2120', credit: incomeTax, sourceModule: 'PAYROLL');
    }
    if ((empPen7 + compPen11) > 0) {
      await DatabaseHelper.instance.postJournalLine(date: dateStr, refNo: ref, description: 'Pension Payable 18% - $empName', accountCode: '2130', credit: empPen7 + compPen11, sourceModule: 'PAYROLL');
    }
    await DatabaseHelper.instance.postJournalLine(date: dateStr, refNo: ref, description: 'Net Salary Paid - $empName', accountCode: '1020', credit: netPay + otherDed, sourceModule: 'PAYROLL');

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('የደመወዝ፣ አበል እና ጡረታ ሂሳብ ተመዝግቧል!'), backgroundColor: Colors.green),
    );
  }
    @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Payroll & Ethiopian Allowances'),
        backgroundColor: Colors.teal.shade800,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(14.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_savedEmployees.isNotEmpty)
                DropdownButtonFormField<Map<String, dynamic>>(
                  decoration: const InputDecoration(labelText: 'ከተመዘገቡ ሰራተኞች ምረጥ (Select Saved Staff)', border: OutlineInputBorder()),
                  items: _savedEmployees.map((e) => DropdownMenuItem(value: e, child: Text('${e['emp_name']} (${e['basic_salary']} ETB)'))).toList(),
                  onChanged: (emp) {
                    if (emp != null) {
                      _nameCtrl.text = emp['emp_name'] ?? '';
                      _tinCtrl.text = emp['emp_tin'] ?? '';
                      _basicCtrl.text = '${emp['basic_salary'] ?? 0}';
                      _transportCtrl.text = '${emp['transport_allowance'] ?? 0}';
                      _housingCtrl.text = '${emp['housing_allowance'] ?? 0}';
                      _calculatePayroll();
                    }
                  },
                ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: TextFormField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'የሰራተኛ ስም', border: OutlineInputBorder()), validator: (v) => v == null || v.isEmpty ? 'ስም ያስገቡ' : null)),
                const SizedBox(width: 8),
                Expanded(child: TextFormField(controller: _tinCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'TIN', border: OutlineInputBorder()))),
              ]),
              const SizedBox(height: 10),
              TextFormField(controller: _basicCtrl, keyboardType: TextInputType.number, onChanged: (_) => _calculatePayroll(), decoration: const InputDecoration(labelText: 'መነሻ ደመወዝ (Basic Salary ETB)', border: OutlineInputBorder()), validator: (v) => v == null || v.isEmpty ? 'ደመወዝ ያስገቡ' : null),
              const SizedBox(height: 10),
              const Text('Non-Taxable Allowances (ከግብር ነፃ አበሎች)', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(child: TextFormField(controller: _transportCtrl, keyboardType: TextInputType.number, onChanged: (_) => _calculatePayroll(), decoration: const InputDecoration(labelText: 'Transport (<=2200)', border: OutlineInputBorder()))),
                const SizedBox(width: 8),
                Expanded(child: TextFormField(controller: _perDiemCtrl, keyboardType: TextInputType.number, onChanged: (_) => _calculatePayroll(), decoration: const InputDecoration(labelText: 'Per Diem (ውሎ)', border: OutlineInputBorder()))),
              ]),
              const SizedBox(height: 8),
              TextFormField(controller: _medUniformCtrl, keyboardType: TextInputType.number, onChanged: (_) => _calculatePayroll(), decoration: const InputDecoration(labelText: 'Medical & Uniform Allowance (ህክምና/ዩኒፎርም)', border: OutlineInputBorder())),
              const SizedBox(height: 10),
              const Text('Taxable Allowances (ግብር የሚከፈልባቸው አበሎች)', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.deepOrange)),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(child: TextFormField(controller: _housingCtrl, keyboardType: TextInputType.number, onChanged: (_) => _calculatePayroll(), decoration: const InputDecoration(labelText: 'Housing (የቤት)', border: OutlineInputBorder()))),
                const SizedBox(width: 8),
                Expanded(child: TextFormField(controller: _positionCtrl, keyboardType: TextInputType.number, onChanged: (_) => _calculatePayroll(), decoration: const InputDecoration(labelText: 'Position (ኃላፊነት)', border: OutlineInputBorder()))),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: TextFormField(controller: _bonusCtrl, keyboardType: TextInputType.number, onChanged: (_) => _calculatePayroll(), decoration: const InputDecoration(labelText: 'Bonus / Comm.', border: OutlineInputBorder()))),
                const SizedBox(width: 8),
                Expanded(child: TextFormField(controller: _overtimeCtrl, keyboardType: TextInputType.number, onChanged: (_) => _calculatePayroll(), decoration: const InputDecoration(labelText: 'Overtime (ትርፍ ሰዓት)', border: OutlineInputBorder()))),
              ]),
              const SizedBox(height: 8),
              TextFormField(controller: _deductionCtrl, keyboardType: TextInputType.number, onChanged: (_) => _calculatePayroll(), decoration: const InputDecoration(labelText: 'Other Deductions (ሌላ ተቀናሽ)', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              Card(
                color: Colors.teal.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(children: [
                    _r('Non-Taxable Allowances:', totalNonTaxable),
                    _r('Taxable Allowances:', totalTaxableAllow),
                    _r('Gross Pay (ጠቅላላ ደመወዝ):', grossPay, b: true),
                    _r('Taxable Income:', taxableIncome),
                    _r('Income Tax (የሥራ ግብር):', -incomeTax),
                    _r('Employee Pension (7%):', -empPen7),
                    _r('Employer Pension (11%):', compPen11),
                    const Divider(),
                    _r('Net Pay (የተጣራ ተከፋይ):', netPay, b: true),
                  ]),
                ),
              ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: _savePayroll,
                icon: const Icon(Icons.save),
                label: const Text('ደመወዝ እና አበል መዝግብ'),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.teal.shade800, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _r(String l, double v, {bool b = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(l, style: TextStyle(fontWeight: b ? FontWeight.bold : FontWeight.normal)),
      Text('${v.toStringAsFixed(2)} ETB', style: TextStyle(fontWeight: b ? FontWeight.bold : FontWeight.normal)),
    ]),
  );
}
