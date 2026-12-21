import 'package:flutter/material.dart';
import 'database_helper.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;
  String _periodType = 'Monthly';
  int _selectedYear = DateTime.now().year;
  int _selectedMonth = DateTime.now().month;
  int _startYear = DateTime.now().year - 2;
  int _endYear = DateTime.now().year;

  Map<String, dynamic> _reportData = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadReportData();
  }

  Future<void> _loadReportData() async {
    setState(() => _isLoading = true);

    String startDate;
    String endDate;

    if (_periodType == 'Monthly') {
      String m = _selectedMonth.toString().padLeft(2, '0');
      startDate = '$_selectedYear-$m-01';
      endDate = '$_selectedYear-$m-31';
    } else if (_periodType == 'Annual') {
      startDate = '$_selectedYear-01-01';
      endDate = '$_selectedYear-12-31';
    } else {
      startDate = '$_startYear-01-01';
      endDate = '$_endYear-12-31';
    }

    final db = await _dbHelper.database;

    final sales = await db.query(
      'sales',
      where: 'date >= ? AND date <= ?',
      whereArgs: [startDate, endDate],
    );

    double totalTaxableSales = 0;
    double zeroRatedSales = 0;
    double exemptSales = 0;
    double outputVat = 0;
    double whtReceivable = 0;
    double noteReceivable = 0;

    for (var s in sales) {
      double amount = (s['amount'] as num?)?.toDouble() ?? 0.0;
      String vatType = (s['vat_type'] as String?) ?? 'Standard 15%';
      double vat = (s['vat_amount'] as num?)?.toDouble() ?? 0.0;
      double wht = (s['wht_amount'] as num?)?.toDouble() ?? 0.0;
      String paymentMethod = (s['payment_method'] as String?) ?? 'Cash';

      if (vatType == 'Standard 15%') {
        totalTaxableSales += amount;
        outputVat += vat;
      } else if (vatType == 'Zero-Rated 0%') {
        zeroRatedSales += amount;
      } else {
        exemptSales += amount;
      }
      whtReceivable += wht;

      if (paymentMethod.toLowerCase().contains('credit') ||
          paymentMethod.toLowerCase().contains('note')) {
        noteReceivable += (amount + vat - wht);
      }
    }

    final purchases = await db.query(
      'purchases',
      where: 'date >= ? AND date <= ?',
      whereArgs: [startDate, endDate],
    );

    double totalPurchases = 0;
    double operatingExpenses = 0;
    double inputVat = 0;
    double whtPayable = 0;
    double nonCurrentLiabilities = 0;

    for (var p in purchases) {
      double amount = (p['amount'] as num?)?.toDouble() ?? 0.0;
      double vat = (p['vat_amount'] as num?)?.toDouble() ?? 0.0;
      double wht = (p['wht_amount'] as num?)?.toDouble() ?? 0.0;
      String category = (p['category'] as String?) ?? 'Inventory/Purchase';

      if (category == 'Operating Expense') {
        operatingExpenses += amount;
      } else {
        totalPurchases += amount;
      }
      inputVat += vat;
      whtPayable += wht;
    }

    double totalGrossSalary = 0;
    double totalEmployerPension = 0;
    double totalPayrollTaxPayable = 0;
    double totalPensionPayable = 0;

    try {
      final payrolls = await db.query(
        'payroll',
        where: 'date >= ? AND date <= ?',
        whereArgs: [startDate, endDate],
      );
      for (var pay in payrolls) {
        totalGrossSalary += (pay['gross_salary'] as num?)?.toDouble() ?? 0.0;
        totalEmployerPension +=
            (pay['employer_pension'] as num?)?.toDouble() ?? 0.0;
        totalPayrollTaxPayable +=
            (pay['income_tax'] as num?)?.toDouble() ?? 0.0;
        totalPensionPayable +=
            ((pay['employee_pension'] as num?)?.toDouble() ?? 0.0) +
                ((pay['employer_pension'] as num?)?.toDouble() ?? 0.0);
      }
    } catch (_) {}

    double totalFixedAssetsCost = 0;
    double totalDepreciation = 0;

    try {
      final assets = await db.query('fixed_assets');
      int yearsCount = _periodType == 'Multi-Year'
          ? (_endYear - _startYear + 1).clamp(1, 20)
          : 1;
      double fraction =
          _periodType == 'Monthly' ? (1 / 12) : yearsCount.toDouble();

      for (var a in assets) {
        double cost = (a['cost'] as num?)?.toDouble() ?? 0.0;
        double rate = (a['depreciation_rate'] as num?)?.toDouble() ?? 0.20;
        totalFixedAssetsCost += cost;
        totalDepreciation += (cost * rate * fraction);
      }
    } catch (_) {}

    double initialCapital = 0;
    try {
      final comp = await db.query('company', limit: 1);
      if (comp.isNotEmpty) {
        initialCapital = (comp.first['capital'] as num?)?.toDouble() ?? 0.0;
        nonCurrentLiabilities =
            (comp.first['long_term_loan'] as num?)?.toDouble() ?? 0.0;
      }
    } catch (_) {}

    double totalRevenue = totalTaxableSales + zeroRatedSales + exemptSales;
    double netVatPayable = outputVat - inputVat;
    double totalExpenses = operatingExpenses +
        totalGrossSalary +
        totalEmployerPension +
        totalDepreciation;
    double grossProfit = totalRevenue - totalPurchases;
    double netProfit = grossProfit - totalExpenses;

    double netFixedAssets =
        (totalFixedAssetsCost - totalDepreciation).clamp(0.0, double.infinity);
    double cashAndBank = (initialCapital +
            totalRevenue -
            totalPurchases -
            operatingExpenses -
            noteReceivable)
        .clamp(0.0, double.infinity);
    double totalCurrentAssets = cashAndBank + noteReceivable + whtReceivable;
    double totalAssets = netFixedAssets + totalCurrentAssets;

    double vatLiability = netVatPayable > 0 ? netVatPayable : 0.0;
    double totalCurrentLiabilities =
        vatLiability + whtPayable + totalPayrollTaxPayable + totalPensionPayable;
    double totalEquity = initialCapital + netProfit;

    setState(() {
      _reportData = {
        'totalTaxableSales': totalTaxableSales,
        'zeroRatedSales': zeroRatedSales,
        'exemptSales': exemptSales,
        'totalRevenue': totalRevenue,
        'outputVat': outputVat,
        'inputVat': inputVat,
        'netVatPayable': netVatPayable,
        'whtReceivable': whtReceivable,
        'whtPayable': whtPayable,
        'totalPurchases': totalPurchases,
        'grossProfit': grossProfit,
        'operatingExpenses': operatingExpenses,
        'totalGrossSalary': totalGrossSalary,
        'totalEmployerPension': totalEmployerPension,
        'totalDepreciation': totalDepreciation,
        'netProfit': netProfit,
        'netFixedAssets': netFixedAssets,
        'cashAndBank': cashAndBank,
        'noteReceivable': noteReceivable,
        'totalCurrentAssets': totalCurrentAssets,
        'totalAssets': totalAssets,
        'nonCurrentLiabilities': nonCurrentLiabilities,
        'vatLiability': vatLiability,
        'totalPayrollTaxPayable': totalPayrollTaxPayable,
        'totalPensionPayable': totalPensionPayable,
        'totalCurrentLiabilities': totalCurrentLiabilities,
        'initialCapital': initialCapital,
        'totalEquity': totalEquity,
      };
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('የታክስ ኦዲት እና IFRS ሪፖርቶች'),
        backgroundColor: Colors.purple.shade800,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: ['Monthly', 'Annual', 'Multi-Year'].map((period) {
                    return ChoiceChip(
                      label: Text(period),
                      selected: _periodType == period,
                      onSelected: (bool selected) {
                        if (selected) {
                          setState(() => _periodType = period);
                          _loadReportData();
                        }
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
                if (_periodType == 'Monthly')
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      DropdownButton<int>(
                        value: _selectedMonth,
                        items: List.generate(12, (i) => i + 1)
                            .map((m) => DropdownMenuItem(
                                value: m, child: Text('ወር $m (Month $m)')))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _selectedMonth = val);
                            _loadReportData();
                          }
                        },
                      ),
                      const SizedBox(width: 16),
                      DropdownButton<int>(
                        value: _selectedYear,
                        items: List.generate(10, (i) => DateTime.now().year - 5 + i)
                            .map((y) =>
                                DropdownMenuItem(value: y, child: Text('$y')))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _selectedYear = val);
                            _loadReportData();
                          }
                        },
                      ),
                    ],
                  )
                else if (_periodType == 'Annual')
                  DropdownButton<int>(
                    ),
),
);
}
Widget _row(String label, dynamic value, {bool isBold = false}) {
double amount = (value as num?)?.toDouble() ?? 0.0;
return Padding(
padding: const EdgeInsets.symmetric(vertical: 3.0),
child: Row(
mainAxisAlignment: MainAxisAlignment.spaceBetween,
children: [
Expanded(
child: Text(
label,
style: TextStyle(
fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
),
),
),
Text(
'${amount.toStringAsFixed(2)} ETB',
style: TextStyle(
fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
),
),
],
),
);
}
}
