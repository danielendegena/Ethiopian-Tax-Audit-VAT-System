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
        totalEmployerPension += (pay['employer_pension'] as num?)?.toDouble() ?? 0.0;
        totalPayrollTaxPayable += (pay['income_tax'] as num?)?.toDouble() ?? 0.0;
        totalPensionPayable += ((pay['employee_pension'] as num?)?.toDouble() ?? 0.0) +
            ((pay['employer_pension'] as num?)?.toDouble() ?? 0.0);
      }
    } catch (_) {}

    double totalFixedAssetsCost = 0;
    double totalDepreciation = 0;

    try {
      final assets = await db.query('fixed_assets');
      int yearsCount = _periodType == 'Multi-Year' ? (_endYear - _startYear + 1).clamp(1, 20) : 1;
      double fraction = _periodType == 'Monthly' ? (1 / 12) : yearsCount.toDouble();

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
        nonCurrentLiabilities = (comp.first['long_term_loan'] as num?)?.toDouble() ?? 0.0;
      }
    } catch (_) {}

    double totalRevenue = totalTaxableSales + zeroRatedSales + exemptSales;
    double netVatPayable = outputVat - inputVat;
    double endingInventory = 0.0;
    double costOfGoodsSold = (totalPurchases - endingInventory).clamp(0, double.infinity);
    double grossProfit = totalRevenue - costOfGoodsSold;
    double totalExpenses = operatingExpenses + totalGrossSalary + totalEmployerPension + totalDepreciation;
    double profitBeforeTax = grossProfit - totalExpenses;
    double businessProfitTax = profitBeforeTax > 0 ? profitBeforeTax * 0.30 : 0.0;
    double netIncome = profitBeforeTax - businessProfitTax;

    double netFixedAssets = (totalFixedAssetsCost - totalDepreciation).clamp(0, double.infinity);
    double totalReceivables = noteReceivable + whtReceivable;
    double currentLiabilities = (netVatPayable > 0 ? netVatPayable : 0) +
        whtPayable +
        totalPayrollTaxPayable +
        totalPensionPayable +
        businessProfitTax;

    double endingEquity = initialCapital + netIncome;
    double totalLiabilitiesAndEquity = nonCurrentLiabilities + currentLiabilities + endingEquity;
    double cashBalance = totalLiabilitiesAndEquity - netFixedAssets - totalReceivables - endingInventory;
    double totalCurrentAssets = totalReceivables + endingInventory + cashBalance;
    double totalAssets = netFixedAssets + totalCurrentAssets;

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
        'costOfGoodsSold': costOfGoodsSold,
        'grossProfit': grossProfit,
        'operatingExpenses': operatingExpenses,
        'salaryAndPension': totalGrossSalary + totalEmployerPension,
        'depreciation': totalDepreciation,
        'profitBeforeTax': profitBeforeTax,
        'businessProfitTax': businessProfitTax,
        'netIncome': netIncome,
        'initialCapital': initialCapital,
        'endingEquity': endingEquity,
        'netFixedAssets': netFixedAssets,
        'totalReceivables': totalReceivables,
        'endingInventory': endingInventory,
        'cashBalance': cashBalance,
        'totalCurrentAssets': totalCurrentAssets,
        'totalAssets': totalAssets,
        'nonCurrentLiabilities': nonCurrentLiabilities,
        'currentLiabilities': currentLiabilities,
        'totalLiabilitiesAndEquity': totalLiabilitiesAndEquity,
      };
      _isLoading = false;
    });
  }

  Widget _buildRow(String label, double amount, {bool isBold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                fontSize: isBold ? 14.5 : 13.5,
                color: color,
              ),
            ),
          ),
          Text(
            '${amount.toStringAsFixed(2)} ETB',
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
              fontSize: isBold ? 14.5 : 13.5,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 8.0, bottom: 4.0),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          color: Colors.indigo.shade700,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('የግብር ኦዲት እና IFRS ሪፖርቶች'),
          backgroundColor: Colors.teal.shade800,
          foregroundColor: Colors.white,
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.amber,
            tabs: [
              Tab(text: 'VAT & 3% WHT Audit'),
              Tab(text: '4ቱ IFRS Statements'),
            ],
          ),
        ),
        body: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              color: Colors.teal.shade50,
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: ['Monthly', 'Annual', 'Multi-Year'].map((type) {
                      final isSelected = _periodType == type;
                      return ChoiceChip(
                        label: Text(
                          type == 'Monthly'
                              ? 'ወርሃዊ (Monthly)'
                        children: [
const Text(
'4. Statement of Cash Flows',
style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.indigo),
),
const Divider(),
_buildRow('ከስራ እንቅስቃሴ (Operating Activities)', (_reportData['netIncome'] ?? 0) + (_reportData['depreciation'] ?? 0)),
_buildRow('ከኢንቨስትመንት እንቅስቃሴ (Investing - Fixed Assets)', -(_reportData['netFixedAssets'] ?? 0)),
_buildRow('ከፋይናንስ እንቅስቃሴ (Financing - Capital & Loans)', (_reportData['initialCapital'] ?? 0) + (_reportData['nonCurrentLiabilities'] ?? 0)),
const Divider(),
_buildRow('የመጨረሻ የጥሬ ገንዘብ ሚዛን (Ending Cash Balance)', _reportData['cashBalance'] ?? 0, isBold: true, color: Colors.teal.shade800),
],
),
),
),
],
),
],
),
),
],
),
),
);
}
                                                                      }
