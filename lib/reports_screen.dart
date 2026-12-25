import 'package:flutter/material.dart';
import 'database_helper.dart';
import 'export_service.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final DatabaseHelper _dbHelper = DatabaseHelper();

  String _periodType = 'Monthly';
  int _selectedYear = DateTime.now().year;
  int _selectedMonth = DateTime.now().month;
  int _startYear = DateTime.now().year - 2;
  int _endYear = DateTime.now().year;

  Map<String, dynamic>? _company;
  Map<String, dynamic> _data = {};
  List<Map<String, dynamic>> _salesRows = [];
  List<Map<String, dynamic>> _purchaseRows = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  String _getPeriodLabel() {
    if (_periodType == 'Monthly') {
      String m = _selectedMonth.toString().padLeft(2, '0');
      return 'Month: $m / Year: $_selectedYear (01-$m-$_selectedYear to 30-$m-$_selectedYear)';
    } else if (_periodType == 'Annual') {
      return 'Fiscal Year: $_selectedYear (01-01-$_selectedYear to 31-12-$_selectedYear)';
    } else {
      return 'Multi-Year Audit Period: $_startYear to $_endYear';
    }
  }

  double _calculateCategoryBTaxRate(double totalRevenue) {
    if (totalRevenue <= 1000000) return 0.02;
    if (totalRevenue <= 2000000) return 0.03;
    if (totalRevenue <= 5000000) return 0.05;
    if (totalRevenue <= 10000000) return 0.07;
    return 0.09;
  }

    Future<void> _loadReports() async {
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

    final compList = await db.query('company', limit: 1);
    _company = compList.isNotEmpty ? compList.first : null;
    String taxCategory = (_company?['category'] as String?) ?? 'Category A';
    double paidInCapital = (_company?['capital'] as num?)?.toDouble() ?? 0.0;
    double longTermLoan = (_company?['long_term_loan'] as num?)?.toDouble() ?? 0.0;

    _salesRows = await db.query(
      'sales',
      where: 'date >= ? AND date <= ?',
      whereArgs: [startDate, endDate],
      orderBy: 'date ASC',
    );

    double taxableSales = 0.0;
    double zeroRatedSales = 0.0;
    double exemptSales = 0.0;
    double outputVat = 0.0;
    double whtReceivable = 0.0;
    double noteAndAcctsReceivable = 0.0;

    for (var s in _salesRows) {
      double amt = (s['amount'] as num?)?.toDouble() ?? 0.0;
      String vType = (s['vat_type'] as String?) ?? 'Standard 15%';
      double vat = (s['vat_amount'] as num?)?.toDouble() ?? 0.0;
      double wht = (s['wht_amount'] as num?)?.toDouble() ?? 0.0;
      String pay = (s['payment_method'] as String?) ?? 'Cash';

      if (vType == 'Standard 15%') {
        taxableSales += amt;
        outputVat += vat;
      } else if (vType == 'Zero-Rated 0%') {
        zeroRatedSales += amt;
      } else {
        exemptSales += amt;
      }
      whtReceivable += wht;

      if (pay.toLowerCase().contains('credit') || pay.toLowerCase().contains('note')) {
        noteAndAcctsReceivable += (amt + vat - wht);
      }
    }

    _purchaseRows = await db.query(
      'purchases',
      where: 'date >= ? AND date <= ?',
      whereArgs: [startDate, endDate],
      orderBy: 'date ASC',
    );

    double merchandisePurchases = 0.0;
    double operatingExpenses = 0.0;
    double inputVat = 0.0;
    double whtPayable3 = 0.0;
    double whtPayable30 = 0.0;
    double accountsPayable = 0.0;

    for (var p in _purchaseRows) {
      double amt = (p['amount'] as num?)?.toDouble() ?? 0.0;
      double vat = (p['vat_amount'] as num?)?.toDouble() ?? 0.0;
      double wht = (p['wht_amount'] as num?)?.toDouble() ?? 0.0;
      double wRate = (p['wht_rate'] as num?)?.toDouble() ?? 0.03;
      String cat = (p['category'] as String?) ?? 'Inventory/Purchase';
      String pay = (p['payment_method'] as String?) ?? 'Cash';

      if (cat == 'Operating Expense') {
        operatingExpenses += amt;
      } else {
        merchandisePurchases += amt;
      }
      inputVat += vat;
      if (wRate >= 0.25) {
        whtPayable30 += wht;
      } else {
        whtPayable3 += wht;
      }

      if (pay.toLowerCase().contains('credit')) {
        accountsPayable += (amt + vat - wht);
      }
    }

        double grossPayroll = 0.0;
    double employerPension = 0.0;
    double payrollTaxPayable = 0.0;
    double pensionPayable = 0.0;

    final payrolls = await db.query(
      'payroll',
      where: 'date >= ? AND date <= ?',
      whereArgs: [startDate, endDate],
    );
    for (var pay in payrolls) {
      grossPayroll += (pay['gross_salary'] as num?)?.toDouble() ?? 0.0;
      employerPension += (pay['employer_pension'] as num?)?.toDouble() ?? 0.0;
      payrollTaxPayable += (pay['income_tax'] as num?)?.toDouble() ?? 0.0;
      pensionPayable += ((pay['employee_pension'] as num?)?.toDouble() ?? 0.0) +
          ((pay['employer_pension'] as num?)?.toDouble() ?? 0.0);
    }

    double endingInventory = 0.0;
    final invItems = await db.query('inventory');
    for (var item in invItems) {
      double cost = (item['unit_cost'] as num?)?.toDouble() ?? 0.0;
      double qty = (item['qty_on_hand'] as num?)?.toDouble() ?? 0.0;
      endingInventory += (cost * qty);
    }

    double buildingsNet = 0.0;
    double machineryVehiclesNet = 0.0;
    double furnitureComputersNet = 0.0;
    double totalDepreciation = 0.0;

    int yearsMultiplier = _periodType == 'Multi-Year' ? (_endYear - _startYear + 1).clamp(1, 20) : 1;
    double periodFraction = _periodType == 'Monthly' ? (1 / 12) : yearsMultiplier.toDouble();

    final assets = await db.query('fixed_assets');
    for (var a in assets) {
      double cost = (a['cost'] as num?)?.toDouble() ?? 0.0;
      double rate = (a['depreciation_rate'] as num?)?.toDouble() ?? 0.20;
      String pool = (a['pool_category'] as String?) ?? '';
      double dep = cost * rate * periodFraction;
      double netVal = (cost - dep).clamp(0, double.infinity);
      totalDepreciation += dep;

      if (pool.contains('Buildings')) {
        buildingsNet += netVal;
      } else if (pool.contains('Computers')) {
        furnitureComputersNet += netVal;
      } else {
        machineryVehiclesNet += netVal;
      }
    }

    double totalRevenue = taxableSales + zeroRatedSales + exemptSales;
    double cogs = (merchandisePurchases - endingInventory).clamp(0, double.infinity);
    double grossProfit = totalRevenue - cogs;
    double totalOpEx = operatingExpenses + grossPayroll + employerPension + totalDepreciation;
    double niBeforeTax = grossProfit - totalOpEx;

    double appliedTaxRate = 0.30;
    double businessProfitTax = 0.0;

    if (taxCategory == 'Category B') {
      appliedTaxRate = _calculateCategoryBTaxRate(totalRevenue);
      businessProfitTax = totalRevenue * appliedTaxRate;
    } else {
      appliedTaxRate = 0.30;
      businessProfitTax = niBeforeTax > 0 ? niBeforeTax * 0.30 : 0.0;
    }

    double niAfterTax = niBeforeTax - businessProfitTax;

    double totalNonCurrentAssets = buildingsNet + machineryVehiclesNet + furnitureComputersNet;
    double netVatPayable = outputVat - inputVat;
    double totalWhtPayable = whtPayable3 + whtPayable30;

    double retainedEarnings = niAfterTax;
    double totalCapital = paidInCapital + retainedEarnings;
    double totalNonCurrentLiabilities = longTermLoan;
    double totalCurrentLiabilities = accountsPayable +
        (netVatPayable > 0 ? netVatPayable : 0.0) +
        totalWhtPayable +
        payrollTaxPayable +
        pensionPayable +
        businessProfitTax;

    double totalCapitalAndLiabilities = totalCapital + totalNonCurrentLiabilities + totalCurrentLiabilities;

    double cashAndBank = totalCapitalAndLiabilities -
        totalNonCurrentAssets -
        endingInventory -
        noteAndAcctsReceivable -
        whtReceivable;

    double totalCurrentAssets = endingInventory + noteAndAcctsReceivable + whtReceivable + cashAndBank;
    double totalAssets = totalNonCurrentAssets + totalCurrentAssets;

    setState(() {
      _data = {
        'taxCategory': taxCategory,
        'appliedTaxRate': appliedTaxRate,
        'taxableSales': taxableSales,
        'zeroRatedSales': zeroRatedSales,
        'exemptSales': exemptSales,
        'totalRevenue': totalRevenue,
        'outputVat': outputVat,
        'inputVat': inputVat,
        'netVatPayable': netVatPayable,
        'whtReceivable': whtReceivable,
        'whtPayable3': whtPayable3,
        'whtPayable30': whtPayable30,
        'totalWhtPayable': totalWhtPayable,
        'cogs': cogs,
        'grossProfit': grossProfit,
        'operatingExpenses': operatingExpenses,
        'payrollAndPension': grossPayroll + employerPension,
        'depreciation': totalDepreciation,
        'niBeforeTax': niBeforeTax,
        'businessProfitTax': businessProfitTax,
        'niAfterTax': niAfterTax,
        'buildingsNet': buildingsNet,
        'machineryVehiclesNet': machineryVehiclesNet,
        'furnitureComputersNet': furnitureComputersNet,
        'totalNonCurrentAssets': totalNonCurrentAssets,
        'endingInventory': endingInventory,
        'noteAndAcctsReceivable': noteAndAcctsReceivable,
        'cashAndBank': cashAndBank,
        'totalCurrentAssets': totalCurrentAssets,
        'totalAssets': totalAssets,
        'paidInCapital': paidInCapital,
        'retainedEarnings': retainedEarnings,
        'totalCapital': totalCapital,
        'totalNonCurrentLiabilities': totalNonCurrentLiabilities,
        'accountsPayable': accountsPayable,
        'payrollTaxPayable': payrollTaxPayable,
        'pensionPayable': pensionPayable,
        'totalCurrentLiabilities': totalCurrentLiabilities,
        'totalCapitalAndLiabilities': totalCapitalAndLiabilities,
      };
      _isLoading = false;
    });
    }
    List<ReportExportLine> _buildVatWhtLines() {
    double netVat = _data['netVatPayable'] ?? 0.0;
    return [
      ReportExportLine(label: 'SECTION A: VALUE ADDED TAX (VAT)', amount: 0, isSectionHeader: true),
      ReportExportLine(label: 'Line 10: Standard Rated Sales (15%)', amount: _data['taxableSales'] ?? 0),
      ReportExportLine(label: 'Line 20: Zero-Rated Sales (0%)', amount: _data['zeroRatedSales'] ?? 0),
      ReportExportLine(label: 'Line 30: Exempt Sales', amount: _data['exemptSales'] ?? 0),
      ReportExportLine(label: 'Line 40: Total Sales Revenue', amount: _data['totalRevenue'] ?? 0, isBold: true),
      ReportExportLine(label: 'Line 50: Output VAT Collected (15%)', amount: _data['outputVat'] ?? 0, isBold: true),
      ReportExportLine(label: 'Line 60: Deductible Input VAT (15%)', amount: _data['inputVat'] ?? 0, isBold: true),
      ReportExportLine(
        label: netVat >= 0 ? 'Line 70: Net VAT Payable to MoR' : 'Line 80: VAT Credit Carried Forward',
        amount: netVat.abs(),
        isBold: true,
      ),
      ReportExportLine(label: 'SECTION B: WITHHOLDING TAX (WHT)', amount: 0, isSectionHeader: true),
      ReportExportLine(label: 'WHT Withheld on Sales (3% Receivable)', amount: _data['whtReceivable'] ?? 0),
      ReportExportLine(label: 'WHT Deducted from Licensed Vendors (3%)', amount: _data['whtPayable3'] ?? 0),
      ReportExportLine(label: 'WHT Deducted from Unlicensed Vendors (30%)', amount: _data['whtPayable30'] ?? 0),
      ReportExportLine(label: 'Total WHT Payable to MoR', amount: _data['totalWhtPayable'] ?? 0, isBold: true),
    ];
  }

  List<ReportExportLine> _buildIncomeStatementLines() {
    bool isCatB = _data['taxCategory'] == 'Category B';
    String taxLabel = isCatB
        ? 'Business Profit Tax (${((_data['appliedTaxRate'] ?? 0.02) * 100).toStringAsFixed(0)}% of Total Revenue - Cat B)'
        : 'Business Profit Tax (30% - Cat A)';
    return [
      ReportExportLine(label: 'Total Revenue (Sales)', amount: _data['totalRevenue'] ?? 0, isBold: true),
      ReportExportLine(label: 'Less: Cost of Goods Sold (COGS)', amount: -(_data['cogs'] ?? 0)),
      ReportExportLine(label: 'Gross Profit', amount: _data['grossProfit'] ?? 0, isBold: true),
      ReportExportLine(label: 'Operating & Admin Expenses', amount: -(_data['operatingExpenses'] ?? 0)),
      ReportExportLine(label: 'Payroll & Employer Pension (11%)', amount: -(_data['payrollAndPension'] ?? 0)),
      ReportExportLine(label: 'Tax Depreciation Expense', amount: -(_data['depreciation'] ?? 0)),
      ReportExportLine(label: 'NI / Loss Before Tax', amount: _data['niBeforeTax'] ?? 0, isBold: true),
      ReportExportLine(label: taxLabel, amount: -(_data['businessProfitTax'] ?? 0)),
      ReportExportLine(label: 'NI / Loss After Business Profit Tax', amount: _data['niAfterTax'] ?? 0, isBold: true),
    ];
  }

  List<ReportExportLine> _buildSfpLines() {
    double netVat = _data['netVatPayable'] ?? 0.0;
    return [
      ReportExportLine(label: 'ASSETS (Less Liquidity -> Higher Liquidity)', amount: 0, isSectionHeader: true),
      ReportExportLine(label: 'Land & Buildings (Net)', amount: _data['buildingsNet'] ?? 0),
      ReportExportLine(label: 'Machinery & Vehicles (Net)', amount: _data['machineryVehiclesNet'] ?? 0),
      ReportExportLine(label: 'Office Furniture & Computers (Net)', amount: _data['furnitureComputersNet'] ?? 0),
      ReportExportLine(label: 'Total Non-Current Assets', amount: _data['totalNonCurrentAssets'] ?? 0, isBold: true),
      ReportExportLine(label: 'Merchandise Inventory', amount: _data['endingInventory'] ?? 0),
      ReportExportLine(label: 'Note & Accounts Receivable', amount: _data['noteAndAcctsReceivable'] ?? 0),
      ReportExportLine(label: 'Withholding Tax Receivable (3%)', amount: _data['whtReceivable'] ?? 0),
      ReportExportLine(label: 'Cash on Hand & at Bank', amount: _data['cashAndBank'] ?? 0),
      ReportExportLine(label: 'Total Current Assets', amount: _data['totalCurrentAssets'] ?? 0, isBold: true),
      ReportExportLine(label: 'TOTAL ASSETS', amount: _data['totalAssets'] ?? 0, isBold: true),
      ReportExportLine(label: 'CAPITAL & LIABILITIES (Less Liquidity -> Higher Liquidity)', amount: 0, isSectionHeader: true),
      ReportExportLine(label: 'Paid-in Capital', amount: _data['paidInCapital'] ?? 0),
      ReportExportLine(label: 'Retained Earnings (NI After Tax)', amount: _data['retainedEarnings'] ?? 0),
      ReportExportLine(label: 'Total Capital', amount: _data['totalCapital'] ?? 0, isBold: true),
      ReportExportLine(label: 'Long-Term Loans & Notes (Non-Current)', amount: _data['totalNonCurrentLiabilities'] ?? 0, isBold: true),
      ReportExportLine(label: 'Accounts Payable', amount: _data['accountsPayable'] ?? 0),
      ReportExportLine(label: 'Net VAT Payable (15%)', amount: netVat > 0 ? netVat : 0.0),
      ReportExportLine(label: 'WHT & Payroll Tax Payable', amount: (_data['totalWhtPayable'] ?? 0) + (_data['payrollTaxPayable'] ?? 0)),
      ReportExportLine(label: 'Pension Payable (7% + 11%)', amount: _data['pensionPayable'] ?? 0),
      ReportExportLine(label: 'Business Profit Tax Payable', amount: _data['businessProfitTax'] ?? 0),
      ReportExportLine(label: 'Total Current Liabilities', amount: _data['totalCurrentLiabilities'] ?? 0, isBold: true),
      ReportExportLine(label: 'TOTAL CAPITAL & LIABILITIES', amount: _data['totalCapitalAndLiabilities'] ?? 0, isBold: true),
    ];
  }
  Widget _exportActionBar(String title, List<ReportExportLine> lines) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade700,
                foregroundColor: Colors.white,
              ),
              onPressed: () => ExportService.exportAndPrintPdf(
                company: _company,
                reportTitle: title,
                periodLabel: _getPeriodLabel(),
                lines: lines,
              ),
              icon: const Icon(Icons.print, size: 18),
              label: const Text('Print / Save PDF'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade800,
                foregroundColor: Colors.white,
              ),
              onPressed: () => ExportService.exportToExcel(
                company: _company,
                reportTitle: title,
                periodLabel: _getPeriodLabel(),
                lines: lines,
              ),
              icon: const Icon(Icons.table_view, size: 18),
              label: const Text('Export Excel'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _morReportHeader(String reportTitle) {
    String compName = (_company?['name'] as String?) ?? 'COMPANY NAME NOT SET';
    String tinNo = (_company?['tin_no'] as String?) ?? 'N/A';
    String vatNo = (_company?['vat_reg_no'] as String?) ?? 'N/A';
    String cat = (_company?['category'] as String?) ?? 'Category A';
    String printDate = DateTime.now().toIso8601String().substring(0, 10);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        border: Border.all(color: Colors.teal.shade800, width: 1.5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Text(
            'MINISTRY OF REVENUE (MoR) - STANDARD REPORT',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black54),
          ),
          const SizedBox(height: 4),
          Text(
            compName.toUpperCase(),
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.teal.shade900),
            textAlign: TextAlign.center,
          ),
          Text(
            'TIN: $tinNo  |  VAT Reg: $vatNo  |  $cat',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const Divider(height: 12),
          Text(
            reportTitle,
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold, color: Colors.indigo),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 2),
          Text(
            _getPeriodLabel(),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            textAlign: TextAlign.center,
          ),
          Text(
            'Report Date: $printDate',
            style: const TextStyle(fontSize: 11, color: Colors.black54),
          ),
        ],
      ),
    );
  }

  Widget _lineRow(String label, double val, {bool bold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
                fontSize: bold ? 13.5 : 12.8,
                color: color,
              ),
            ),
          ),
          Text(
            '${val.toStringAsFixed(2)} ETB',
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.w500,
              fontSize: bold ? 13.5 : 12.8,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

    @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('MoR Declarations, Audits & IFRS'),
          backgroundColor: const Color(0xFF004D40),
          foregroundColor: Colors.white,
          bottom: const TabBar(
            isScrollable: true,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.amber,
            tabs: [
              Tab(text: '1. VAT & WHT Declaration'),
              Tab(text: '2. VAT & General Audit'),
              Tab(text: '3. Income Statement'),
              Tab(text: '4. IFRS Financial Position'),
            ],
          ),
        ),
        body: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              color: Colors.teal.shade50,
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: ['Monthly', 'Annual', 'Multi-Year'].map((t) {
                      bool sel = _periodType == t;
                      return ChoiceChip(
                        label: Text(t, style: TextStyle(color: sel ? Colors.white : Colors.black87, fontSize: 12)),
                        selected: sel,
                        selectedColor: const Color(0xFF004D40),
                        onSelected: (v) {
                          if (v) {
                            setState(() => _periodType = t);
                            _loadReports();
                          }
                        },
                      );
                    }).toList(),
                  ),
                  if (_periodType == 'Monthly')
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        DropdownButton<int>(
                          value: _selectedYear,
                          items: List.generate(12, (i) => 2020 + i)
                              .map((y) => DropdownMenuItem(value: y, child: Text('Year: $y')))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => _selectedYear = v);
                              _loadReports();
                            }
                          },
                        ),
                        const SizedBox(width: 20),
                        DropdownButton<int>(
                          value: _selectedMonth,
                          items: List.generate(12, (i) => i + 1)
                              .map((m) => DropdownMenuItem(value: m, child: Text('Month: $m')))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => _selectedMonth = v);
                              _loadReports();
                            }
                          },
                        ),
                      ],
                    ),
                  if (_periodType == 'Annual')
                    DropdownButton<int>(
                      value: _selectedYear,
                      items: List.generate(12, (i) => 2020 + i)
                          .map((y) => DropdownMenuItem(value: y, child: Text('Fiscal Year: $y')))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setState(() => _selectedYear = v);
                          _loadReports();
                        }
                      },
                    ),
                  if (_periodType == 'Multi-Year')
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text('From: '),
                        DropdownButton<int>(
                          value: _startYear,
                          items: List.generate(12, (i) => 2020 + i)
                              .map((y) => DropdownMenuItem(value: y, child: Text('$y')))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => _startYear = v);
                              _loadReports();
                            }
                          },
                        ),
                        const SizedBox(width: 20),
                        const Text('To: '),
                        DropdownButton<int>(
                          value: _endYear,
                          items: List.generate(12, (i) => 2020 + i)
                              .map((y) => DropdownMenuItem(value: y, child: Text('$y')))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => _endYear = v);
                              _loadReports();
                            }
                          },
                        ),
                      ],
                    ),
                ],
              ),
            ),

                        Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : TabBarView(
                      children: [
                        ListView(
                          padding: const EdgeInsets.all(12),
                          children: [
                            _exportActionBar('MoR VAT & WHT Declaration', _buildVatWhtLines()),
                            _morReportHeader('VALUE ADDED TAX (VAT) DECLARATION FORM'),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('SECTION A: OUTPUT VAT (SALES)', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.teal)),
                                    const Divider(),
                                    _lineRow('Line 10: Standard Rated Sales (15%)', _data['taxableSales'] ?? 0),
                                    _lineRow('Line 20: Zero-Rated Sales (0%)', _data['zeroRatedSales'] ?? 0),
                                    _lineRow('Line 30: Exempt Sales', _data['exemptSales'] ?? 0),
                                    _lineRow('Line 40: Total Sales Revenue', _data['totalRevenue'] ?? 0, bold: true),
                                    _lineRow('Line 50: Output VAT Collected (15%)', _data['outputVat'] ?? 0, bold: true),
                                    const SizedBox(height: 10),
                                    const Text('SECTION B: INPUT VAT (PURCHASES)', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.teal)),
                                    const Divider(),
                                    _lineRow('Line 60: Deductible Input VAT (15%)', _data['inputVat'] ?? 0, bold: true),
                                    const Divider(),
                                    _lineRow(
                                      (_data['netVatPayable'] ?? 0) >= 0
                                          ? 'Line 70: Net VAT Payable to MoR'
                                          : 'Line 80: VAT Credit Carried Forward',
                                      (_data['netVatPayable'] ?? 0).abs(),
                                      bold: true,
                                      color: (_data['netVatPayable'] ?? 0) >= 0 ? Colors.red.shade700 : Colors.green.shade700,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            _morReportHeader('WITHHOLDING TAX (WHT) DECLARATION FORM'),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _lineRow('WHT Withheld on Our Sales (3% Receivable)', _data['whtReceivable'] ?? 0, color: Colors.green.shade700),
                                    _lineRow('WHT Deducted from Licensed Vendors (3%)', _data['whtPayable3'] ?? 0),
                                    _lineRow('WHT Deducted from Unlicensed Vendors (30%)', _data['whtPayable30'] ?? 0),
                                    const Divider(),
                                    _lineRow('Total WHT Payable to MoR', _data['totalWhtPayable'] ?? 0, bold: true, color: Colors.red.shade700),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        ListView(
                          padding: const EdgeInsets.all(12),
                          children: [
                            _exportActionBar('VAT & General Transaction Audit Report', _buildVatWhtLines()),
                            _morReportHeader('VAT AUDIT & GENERAL TRANSACTION AUDIT REPORT'),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('1. VAT AUDIT SCHEDULE (${_salesRows.length} Sales Invoices)', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.indigo)),
                                    const Divider(),
                                    if (_salesRows.isEmpty)
                                      const Text('No sales invoices recorded in this period.')
                                    else
                                      ..._salesRows.map((s) => Padding(
                                            padding: const EdgeInsets.symmetric(vertical: 3),
                                            child: Row(
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                Expanded(child: Text('${s['date']} | ${s['customer_name']} (${s['invoice_no'] ?? '-'})', style: const TextStyle(fontSize: 12))),
                                                Text('VAT: ${(s['vat_amount'] as num).toStringAsFixed(2)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                              ],
                                            ),
                                          )),
                                    const Divider(),
                                    _lineRow('Total Audited Output VAT', _data['outputVat'] ?? 0, bold: true),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('2. GENERAL PURCHASE & WHT AUDIT (${_purchaseRows.length} Bills)', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.indigo)),
                                    const Divider(),
                                    if (_purchaseRows.isEmpty)
                                      const Text('No purchase bills recorded in this period.')
                                    else
                                      ..._purchaseRows.map((p) => Padding(
                                            padding: const EdgeInsets.symmetric(vertical: 3),
                                            child: Row(
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                Expanded(child: Text('${p['date']} | ${p['vendor_name']} (${p['category']})', style: const TextStyle(fontSize: 12))),
                                                Text('InVAT: ${(p['vat_amount'] as num).toStringAsFixed(2)} | WHT: ${(p['wht_amount'] as num).toStringAsFixed(2)}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                                              ],
                                            ),
                                          )),
                                    const Divider(),
                                    _lineRow('Total Audited Input VAT', _data['inputVat'] ?? 0, bold: true),
                                    _lineRow('Total Audited WHT Payable', _data['totalWhtPayable'] ?? 0, bold: true),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                                 ListView(
                          padding: const EdgeInsets.all(12),
                          children: [
                            _exportActionBar('Statement of Comprehensive Income', _buildIncomeStatementLines()),
                            _morReportHeader('STATEMENT OF COMPREHENSIVE INCOME'),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _lineRow('Total Revenue (Sales)', _data['totalRevenue'] ?? 0, bold: true),
                                    _lineRow('Less: Cost of Goods Sold (COGS)', -(_data['cogs'] ?? 0)),
                                    const Divider(),
                                    _lineRow('Gross Profit', _data['grossProfit'] ?? 0, bold: true),
                                    const SizedBox(height: 6),
                                    _lineRow('Operating & Admin Expenses', -(_data['operatingExpenses'] ?? 0)),
                                    _lineRow('Payroll & Employer Pension (11%)', -(_data['payrollAndPension'] ?? 0)),
                                    _lineRow('Tax Depreciation Expense', -(_data['depreciation'] ?? 0)),
                                    const Divider(),
                                    _lineRow('NI / Loss Before Tax', _data['niBeforeTax'] ?? 0, bold: true, color: Colors.indigo),
                                    _lineRow(
                                      (_data['taxCategory'] == 'Category B')
                                          ? 'Business Profit Tax (${((_data['appliedTaxRate'] ?? 0.02) * 100).toStringAsFixed(0)}% of Total Revenue - Cat B)'
                                          : 'Business Profit Tax (30% - Cat A)',
                                      -(_data['businessProfitTax'] ?? 0),
                                      color: Colors.red.shade700,
                                    ),
                                    const Divider(thickness: 1.5),
                                    _lineRow(
                                      'NI / Loss After Business Profit Tax',
                                      _data['niAfterTax'] ?? 0,
                                      bold: true,
                                      color: (_data['niAfterTax'] ?? 0) >= 0 ? Colors.teal.shade900 : Colors.red.shade800,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        ListView(
                          padding: const EdgeInsets.all(12),
                          children: [
                            _exportActionBar('IFRS Statement of Financial Position', _buildSfpLines()),
                            _morReportHeader('IFRS STATEMENT OF FINANCIAL POSITION'),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('ASSETS (Less Liquidity -> Higher Liquidity)', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.indigo)),
                                    const Divider(),
                                    const Text('1. Non-Current Assets (Fixed Assets)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                    _lineRow('  • Land & Buildings (Net)', _data['buildingsNet'] ?? 0),
                                    _lineRow('  • Machinery & Vehicles (Net)', _data['machineryVehiclesNet'] ?? 0),
                                    _lineRow('  • Office Furniture & Computers (Net)', _data['furnitureComputersNet'] ?? 0),
                                    _lineRow('Total Non-Current Assets', _data['totalNonCurrentAssets'] ?? 0, bold: true),
                                    const SizedBox(height: 8),
                                    const Text('2. Current Assets (Less Liquid -> More Liquid)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                    _lineRow('  • Merchandise Inventory', _data['endingInventory'] ?? 0),
                                    _lineRow('  • Note & Accounts Receivable', _data['noteAndAcctsReceivable'] ?? 0),
                                    _lineRow('  • Withholding Tax Receivable (3%)', _data['whtReceivable'] ?? 0),
                                    _lineRow('  • Cash on Hand & at Bank', _data['cashAndBank'] ?? 0),
                                    _lineRow('Total Current Assets', _data['totalCurrentAssets'] ?? 0, bold: true),
                                    const Divider(thickness: 1.5),
                                    _lineRow('TOTAL ASSETS', _data['totalAssets'] ?? 0, bold: true, color: Colors.teal.shade900),
                                    const SizedBox(height: 14),
                                    const Text('CAPITAL & LIABILITIES (Less Liquidity -> Higher Liquidity)', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.indigo)),
                                    const Divider(),
                                    const Text('1. Capital (Equity)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                    _lineRow('  • Paid-in Capital', _data['paidInCapital'] ?? 0),
                                    _lineRow('  • Retained Earnings (NI After Tax)', _data['retainedEarnings'] ?? 0),
                                    _lineRow('Total Capital', _data['totalCapital'] ?? 0, bold: true),
                                    const SizedBox(height: 8),
                                    const Text('2. Non-Current Liabilities', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                    _lineRow('  • Long-Term Loans & Notes', _data['totalNonCurrentLiabilities'] ?? 0),
                                    _lineRow('Total Non-Current Liabilities', _data['totalNonCurrentLiabilities'] ?? 0, bold: true),
                                    const SizedBox(height: 8),
                                    const Text('3. Current Liabilities', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                    _lineRow('  • Accounts Payable', _data['accountsPayable'] ?? 0),
                                    _lineRow('  • Net VAT Payable (15%)', (_data['netVatPayable'] ?? 0) > 0 ? (_data['netVatPayable'] ?? 0) : 0.0),
                                    _lineRow('  • WHT & Payroll Tax Payable', (_data['totalWhtPayable'] ?? 0) + (_data['payrollTaxPayable'] ?? 0)),
                                    _lineRow('  • Pension Payable (7% + 11%)', _data['pensionPayable'] ?? 0),
                                    _lineRow('  • Business Profit Tax Payable', _data['businessProfitTax'] ?? 0),
                                    _lineRow('Total Current Liabilities', _data['totalCurrentLiabilities'] ?? 0, bold: true),
                                    const Divider(thickness: 1.5),
                                    _lineRow('TOTAL CAPITAL & LIABILITIES', _data['totalCapitalAndLiabilities'] ?? 0, bold: true, color: Colors.teal.shade900),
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

                        
  
