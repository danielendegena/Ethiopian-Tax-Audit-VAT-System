import 'package:flutter/material.dart';
import 'database_helper.dart';

class PayrollScreen extends StatefulWidget {
  const PayrollScreen({super.key});

  @override
  State<PayrollScreen> createState() => _PayrollScreenState();
}

class _PayrollScreenState extends State<PayrollScreen> {
  int _selectedYear = DateTime.now().year;
  int _selectedMonth = DateTime.now().month;
  bool _isLoading = true;

  List<Map<String, dynamic>> _activeEmployees = [];
  List<Map<String, dynamic>> _monthlyPayrollRuns = [];
  final Map<int, TextEditingController> _overtimeControllers = {};
  final Map<int, TextEditingController> _bonusControllers = {};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    for (final c in _overtimeControllers.values) {
      c.dispose();
    }
    for (final c in _bonusControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final db = await DatabaseHelper.instance.database;

    final emps = await db.query('employees', where: 'is_active = 1', orderBy: 'emp_code ASC');
    final runs = await db.query(
      'payroll_runs',
      where: 'fiscal_year = ? AND fiscal_month = ?',
      whereArgs: [_selectedYear, _selectedMonth],
      orderBy: 'id DESC',
    );

    for (final e in emps) {
      final id = e['id'] as int;
      _overtimeControllers.putIfAbsent(id, () => TextEditingController(text: '0'));
      _bonusControllers.putIfAbsent(id, () => TextEditingController(text: '0'));
    }

    if (mounted) {
      setState(() {
        _activeEmployees = emps;
        _monthlyPayrollRuns = runs;
        _isLoading = false;
      });
    }
  }

  // በአዲሱ የኢትዮጵያ የገቢ ግብር ህግ (ከ 2,000 ብር በላይ) መሰረት የሚሰላ
  double _calculateEthiopianIncomeTax(double taxableIncome) {
    if (taxableIncome <= 2000) {
      return 0.0;
    } else if (taxableIncome <= 4000) {
      return (taxableIncome * 0.15) - 300;
    } else if (taxableIncome <= 7000) {
      return (taxableIncome * 0.20) - 500;
    } else if (taxableIncome <= 10000) {
      return (taxableIncome * 0.25) - 850;
    } else if (taxableIncome <= 14000) {
      return (taxableIncome * 0.30) - 1350;
    } else {
      return (taxableIncome * 0.35) - 2050;
    }
  }
  Future<void> _processBatchPayroll() async {
    if (_activeEmployees.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('መጀመሪያ Maintain -> Employees ውስጥ ሰራተኞችን ይመዝግቡ።')),
      );
      return;
    }

    final db = await DatabaseHelper.instance.database;
    final payDate = '$_selectedYear-${_selectedMonth.toString().padLeft(2, '0')}-28';

    double totalGrossAll = 0;
    double totalIncomeTaxAll = 0;
    double totalEmpPension7All = 0;
    double totalCompPension11All = 0;
    double totalNetPayAll = 0;

    for (final emp in _activeEmployees) {
      final id = emp['id'] as int;
      final empName = emp['full_name'].toString();
      final empTin = emp['tin']?.toString() ?? '';

      final basic = (emp['basic_salary'] as num?)?.toDouble() ?? 0.0;
      final transportNonTax = (emp['transport_non_tax'] as num?)?.toDouble() ?? 0.0;
      final housingAllow = (emp['housing_allowance'] as num?)?.toDouble() ?? 0.0;
      final positionAllow = (emp['position_allowance'] as num?)?.toDouble() ?? 0.0;
      final otherTaxableAllow = (emp['other_taxable_allowance'] as num?)?.toDouble() ?? 0.0;

      final overtime = double.tryParse(_overtimeControllers[id]?.text.trim() ?? '0') ?? 0.0;
      final bonus = double.tryParse(_bonusControllers[id]?.text.trim() ?? '0') ?? 0.0;

      final taxableAllowances = housingAllow + positionAllow + otherTaxableAllow + bonus;
      final grossPay = basic + transportNonTax + taxableAllowances + overtime;
      final taxableIncome = basic + taxableAllowances + overtime;

      final incomeTax = _calculateEthiopianIncomeTax(taxableIncome);
      final empPension7 = basic * 0.07;
      final compPension11 = basic * 0.11;
      final netPay = grossPay - incomeTax - empPension7;

      totalGrossAll += grossPay;
      totalIncomeTaxAll += incomeTax;
      totalEmpPension7All += empPension7;
      totalCompPension11All += compPension11;
      totalNetPayAll += netPay;

      await db.insert('payroll_runs', {
        'pay_date': payDate,
        'fiscal_year': _selectedYear,
        'fiscal_month': _selectedMonth,
        'employee_name': empName,
        'employee_tin': empTin,
        'basic_salary': basic,
        'transport_non_tax': transportNonTax,
        'housing_allowance': housingAllow,
        'position_allowance': positionAllow,
        'bonus_commission': bonus,
        'taxable_allowance': taxableAllowances,
        'non_taxable_allowance': transportNonTax,
        'overtime': overtime,
        'gross_pay': grossPay,
        'income_tax': incomeTax,
        'employee_pension_7': empPension7,
        'employer_pension_11': compPension11,
        'net_pay': netPay,
      });

      _overtimeControllers[id]?.text = '0';
      _bonusControllers[id]?.text = '0';
    }

    // Double-Entry Journal Posting (ከ Chart of Accounts ላይ በ Account Type ፈልጎ ያስገባል)
    final accs = await db.query('chart_of_accounts');
    String findCode(String type, String fallback) {
      final match = accs.where((a) => a['account_type'] == type).toList();
      return match.isNotEmpty ? match.first['account_code'].toString() : fallback;
    }

    final salaryExpCode = findCode('Expenses', '6010');
    final otherCLCode = findCode('Other Current Liabilities', '2120');
    final cashCode = findCode('Cash', '1020');
    final refNo = 'PAY-$_selectedYear-${_selectedMonth.toString().padLeft(2, '0')}';

    // 1. Debit Salaries & Wages Expense
    await DatabaseHelper.instance.postJournalLine(
      date: payDate,
      fiscalYear: _selectedYear,
      fiscalMonth: _selectedMonth,
      referenceNo: refNo,
      description: 'Monthly Salaries & Wages Expense ($_selectedYear-$_selectedMonth)',
      accountCode: salaryExpCode,
      debit: totalGrossAll,
      sourceModule: 'Payroll',
    );

    // 2. Debit Employer Pension Expense (11%)
    await DatabaseHelper.instance.postJournalLine(
      date: payDate,
      fiscalYear: _selectedYear,
      fiscalMonth: _selectedMonth,
      referenceNo: refNo,
      description: 'Employer Pension Contribution 11% ($_selectedYear-$_selectedMonth)',
      accountCode: salaryExpCode,
      debit: totalCompPension11All,
      sourceModule: 'Payroll',
    );

    // 3. Credit Income Tax & Pension Payable (7% + 11%)
    await DatabaseHelper.instance.postJournalLine(
      date: payDate,
      fiscalYear: _selectedYear,
      fiscalMonth: _selectedMonth,
      referenceNo: refNo,
      description: 'Employee Income Tax & Pension Payable (7%+11%)',
      accountCode: otherCLCode,
      credit: totalIncomeTaxAll + totalEmpPension7All + totalCompPension11All,
      sourceModule: 'Payroll',
    );

    // 4. Credit Cash / Bank for Net Pay
    await DatabaseHelper.instance.postJournalLine(
      date: payDate,
      fiscalYear: _selectedYear,
      fiscalMonth: _selectedMonth,
      referenceNo: refNo,
      description: 'Net Salaries Paid to Employees ($_selectedYear-$_selectedMonth)',
      accountCode: cashCode,
      credit: totalNetPayAll,
      sourceModule: 'Payroll',
    );

    await _loadData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('የ ${_activeEmployees.length} ሰራተኞች ደመወዝ በተሳካ ሁኔታ ተሰርቶ ወደ Journal ገብቷል!'),
        backgroundColor: Colors.green.shade800,
      ),
    );
  }
    @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Batch Payroll & Pension (Ethiopia)'),
        backgroundColor: const Color(0xFF1B5E20),
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  color: Colors.grey.shade200,
                  child: Row(
                    children: [
                      const Text('የደመወዝ ወር፡ ', style: TextStyle(fontWeight: FontWeight.bold)),
                      DropdownButton<int>(
                        value: _selectedYear,
                        items: List.generate(10, (i) => 2020 + i)
                            .map((y) => DropdownMenuItem(value: y, child: Text('$y')))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _selectedYear = val);
                            _loadData();
                          }
                        },
                      ),
                      const SizedBox(width: 12),
                      DropdownButton<int>(
                        value: _selectedMonth,
                        items: List.generate(12, (i) => i + 1)
                            .map((m) => DropdownMenuItem(value: m, child: Text('Month $m')))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _selectedMonth = val);
                            _loadData();
                          }
                        },
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      const Text(
                        '1. ንቁ ሰራተኞች (Overtime ወይም Bonus ካለ ብቻ ይሙሉ)',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1B5E20)),
                      ),
                      const SizedBox(height: 8),
                      if (_activeEmployees.isEmpty)
                        const Card(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: Text('በ Maintain -> Employees ውስጥ የተመዘገበ ሰራተኛ የለም። መጀመሪያ ሰራተኞችን እዚያ ይመዝግቡ።'),
                          ),
                        )
                      else
                        ..._activeEmployees.map((emp) {
                          final id = emp['id'] as int;
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${emp['emp_code']} - ${emp['full_name']} (Basic: ${emp['basic_salary']} ETB)',
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller: _overtimeControllers[id],
                                          keyboardType: TextInputType.number,
                                          decoration: const InputDecoration(
                                            labelText: 'Overtime (ETB)',
                                            border: OutlineInputBorder(),
                                            isDense: true,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: TextField(
                                          controller: _bonusControllers[id],
                                          keyboardType: TextInputType.number,
                                          decoration: const InputDecoration(
                                            labelText: 'Bonus / Comm.',
                                            border: OutlineInputBorder(),
                                            isDense: true,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      const SizedBox(height: 10),
                      ElevatedButton.icon(
                        onPressed: _processBatchPayroll,
                        icon: const Icon(Icons.playlist_add_check),
                        label: Text('የሁሉንም (${_activeEmployees.length}) ሰራተኞች ደመወዝ በአንዴ መዝግብ'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1B5E20),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        '2. በዚህ ወር የተከፈሉ የደመወዝ ዝርዝሮች (Processed Payroll)',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1B5E20)),
                      ),
                      const SizedBox(height: 6),
                      if (_monthlyPayrollRuns.isEmpty)
                        const Text('ለዚህ ወር ገና ደመወዝ አልተሰራም።', style: TextStyle(color: Colors.grey))
                      else
                        ..._monthlyPayrollRuns.map((run) => Card(
                              color: Colors.green.shade50,
                              child: ListTile(
                                dense: true,
                                title: Text('${run['employee_name']} (TIN: ${run['employee_tin'] ?? 'N/A'})',
                                    style: const TextStyle(fontWeight: FontWeight.bold)),
                                subtitle: Text(
                                    'Gross: ${(run['gross_pay'] as num).toStringAsFixed(2)} | Tax: ${(run['income_tax'] as num).toStringAsFixed(2)} | Pension (7%/11%): ${(run['employee_pension_7'] as num).toStringAsFixed(2)} / ${(run['employer_pension_11'] as num).toStringAsFixed(2)}'),
                                trailing: Text(
                                  'Net: ${(run['net_pay'] as num).toStringAsFixed(2)}',
                                  style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1B5E20)),
                                ),
                              ),
                            )),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

  
