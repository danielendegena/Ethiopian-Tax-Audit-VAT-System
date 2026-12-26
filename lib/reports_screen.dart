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

  Map<String, dynamic>? _company;
  List<Map<String, dynamic>> _coa = [];
  List<Map<String, dynamic>> _sales = [];
  List<Map<String, dynamic>> _purchases = [];
  List<Map<String, dynamic>> _payroll = [];
  List<Map<String, dynamic>> _journals = [];
  List<Map<String, dynamic>> _assets = [];
  List<Map<String, dynamic>> _inventory = [];
  List<Map<String, dynamic>> _customers = [];
  List<Map<String, dynamic>> _vendors = [];

  bool _isLoading = true;
  DateTime _asOfDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _loadAllReportsData();
  }

  Future<void> _loadAllReportsData() async {
    setState(() => _isLoading = true);
    final db = await _dbHelper.database;
    int compId = DatabaseHelper.currentCompanyId;

    final compRows = await db.query('company', where: 'id = ?', whereArgs: [compId], limit: 1);
    _company = compRows.isNotEmpty ? compRows.first : null;

    _coa = await db.query('chart_of_accounts', where: 'company_id = ?', whereArgs: [compId], orderBy: 'liquidity_rank ASC, account_id ASC');
    _sales = await db.query('sales', where: 'company_id = ?', whereArgs: [compId], orderBy: 'date DESC');
    _purchases = await db.query('purchases', where: 'company_id = ?', whereArgs: [compId], orderBy: 'date DESC');
    _payroll = await db.query('payroll', where: 'company_id = ?', whereArgs: [compId], orderBy: 'date DESC');
    _journals = await db.query('journal_entries', where: 'company_id = ?', whereArgs: [compId], orderBy: 'date ASC, id ASC');
    _assets = await db.query('fixed_assets', where: 'company_id = ?', whereArgs: [compId], orderBy: 'asset_id ASC');
    _inventory = await db.query('inventory', where: 'company_id = ?', whereArgs: [compId], orderBy: 'item_id ASC');
    _customers = await db.query('customers', where: 'company_id = ?', whereArgs: [compId], orderBy: 'name ASC');
    _vendors = await db.query('vendors', where: 'company_id = ?', whereArgs: [compId], orderBy: 'name ASC');

    setState(() => _isLoading = false);
  }
    double _getAccountNetBalance(Map<String, dynamic> acc) {
    String accId = (acc['account_id'] ?? '').toString();
    String accType = (acc['account_type'] ?? '').toString();
    double beg = (acc['beginning_balance'] as num?)?.toDouble() ?? 0.0;

    double drSum = 0.0;
    double crSum = 0.0;

    for (var j in _journals) {
      if ((j['account_id'] ?? '').toString() == accId) {
        drSum += (j['debit'] as num?)?.toDouble() ?? 0.0;
        crSum += (j['credit'] as num?)?.toDouble() ?? 0.0;
      }
    }

    const normalDebitTypes = [
      'Fixed Asset',
      'Inventory',
      'A/R',
      'Other Current Assets',
      'Cash',
      'Cost of Sale',
      'Expenses',
    ];

    if (normalDebitTypes.contains(accType)) {
      return beg + drSum - crSum;
    } else {
      return beg + crSum - drSum;
    }
  }

  Widget _exportBar(String title, String period, List<ReportExportLine> lines) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () {
                ExportService.exportAndPrintPdf(
                  company: _company,
                  reportTitle: title,
                  periodLabel: period,
                  lines: lines,
                );
              },
              icon: const Icon(Icons.print, size: 16, color: Colors.red),
              label: const Text('Print / PDF', style: TextStyle(fontSize: 12)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () {
                ExportService.exportToExcel(
                  company: _company,
                  reportTitle: title,
                  periodLabel: period,
                  lines: lines,
                );
              },
              icon: const Icon(Icons.table_view, size: 16, color: Colors.green),
              label: const Text('Export Excel', style: TextStyle(fontSize: 12)),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    String dateStr = '${_asOfDate.year}-${_asOfDate.month.toString().padLeft(2, '0')}-${_asOfDate.day.toString().padLeft(2, '0')}';

    return DefaultTabController(
      length: 8,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Reports & Financial Statements'),
          backgroundColor: Colors.brown.shade800,
          foregroundColor: Colors.white,
          actions: [
            IconButton(
              icon: const Icon(Icons.calendar_today),
              tooltip: 'Select As-Of Date',
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _asOfDate,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2035),
                );
                if (picked != null) setState(() => _asOfDate = picked);
              },
            ),
            IconButton(icon: const Icon(Icons.refresh), onPressed: _loadAllReportsData),
          ],
          bottom: const TabBar(
            isScrollable: true,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.amber,
            tabs: [
              Tab(text: '1. Income Statement'),
              Tab(text: '2. Balance Sheet (IFRS)'),
              Tab(text: '3. Cash Flow'),
              Tab(text: '4. Changes in Equity'),
              Tab(text: '5. VAT & WHT Summary'),
              Tab(text: '6. Depreciation Schedule'),
              Tab(text: '7. Trial Balance'),
              Tab(text: '8. General Ledger'),
            ],
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  _buildIncomeStatementTab(dateStr),
                  _buildBalanceSheetTab(dateStr),
                  _buildCashFlowTab(dateStr),
                  _buildEquityTab(dateStr),
                  _buildVatWhtTab(dateStr),
                  _buildDepreciationTab(dateStr),
                  _buildTrialBalanceTab(dateStr),
                  _buildGeneralLedgerTab(dateStr),
                ],
              ),
      ),
    );
  }
    Widget _buildIncomeStatementTab(String dateStr) {
    final revAccs = _coa.where((a) => a['account_type'] == 'Revenue' || a['account_type'] == 'Other Income').toList();
    final cogsAccs = _coa.where((a) => a['account_type'] == 'Cost of Sale').toList();
    final expAccs = _coa.where((a) => a['account_type'] == 'Expenses').toList();

    double totalRev = revAccs.fold(0.0, (sum, a) => sum + _getAccountNetBalance(a));
    if (totalRev == 0 && _sales.isNotEmpty) {
      totalRev = _sales.fold(0.0, (sum, s) => sum + ((s['amount'] as num?)?.toDouble() ?? 0.0));
    }

    double totalCogs = cogsAccs.fold(0.0, (sum, a) => sum + _getAccountNetBalance(a));
    double totalExp = expAccs.fold(0.0, (sum, a) => sum + _getAccountNetBalance(a));
    if (totalExp == 0 && _purchases.isNotEmpty) {
      totalExp = _purchases.fold(0.0, (sum, p) => sum + ((p['amount'] as num?)?.toDouble() ?? 0.0));
    }

    double grossProfit = totalRev - totalCogs;
    double businessProfitBeforeTax = grossProfit - totalExp;

    // Category B: <=100k (2%), <=500k (3%), <=1M (5%), <=1.5M (7%), <=2M (9%)
    // Category A: Business Profit Before Tax * 0.30
    String category = (_company?['category'] ?? 'Category A').toString();
    double profitTax = 0.0;
    String taxNote = '';

    if (category == 'Category B' && totalRev <= 2000000) {
      double rate = 0.02;
      if (totalRev <= 100000) {
        rate = 0.02;
      } else if (totalRev <= 500000) {
        rate = 0.03;
      } else if (totalRev <= 1000000) {
        rate = 0.05;
      } else if (totalRev <= 1500000) {
        rate = 0.07;
      } else {
        rate = 0.09;
      }
      profitTax = totalRev * rate;
      taxNote = 'Category B Tax (${(rate * 100).toInt()}% of Total Revenues)';
    } else {
      profitTax = businessProfitBeforeTax > 0 ? businessProfitBeforeTax * 0.30 : 0.0;
      taxNote = 'Category A Tax (30% of Business Profit Before Tax)';
    }

    double netProfitAfterTax = businessProfitBeforeTax - profitTax;

    List<ReportExportLine> exportLines = [
      ...revAccs.map((a) => ReportExportLine(label: 'Revenue: ${a['account_id']} - ${a['account_name']}', amount: _getAccountNetBalance(a))),
      ReportExportLine(label: 'TOTAL REVENUES', amount: totalRev, isBold: true),
      ...cogsAccs.map((a) => ReportExportLine(label: 'COGS: ${a['account_id']} - ${a['account_name']}', amount: _getAccountNetBalance(a))),
      ReportExportLine(label: 'GROSS PROFIT', amount: grossProfit, isBold: true),
      ...expAccs.map((a) => ReportExportLine(label: 'Expense: ${a['account_id']} - ${a['account_name']}', amount: _getAccountNetBalance(a))),
      ReportExportLine(label: 'BUSINESS PROFIT BEFORE TAX', amount: businessProfitBeforeTax, isBold: true),
      ReportExportLine(label: 'Less: $taxNote', amount: profitTax),
      ReportExportLine(label: 'NET PROFIT AFTER TAX', amount: netProfitAfterTax, isBold: true),
    ];

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _exportBar('STATEMENT OF PROFIT OR LOSS (INCOME STATEMENT)', 'Period Ending $dateStr', exportLines),
        _reportCard(
          'Revenue & Other Income',
          revAccs.map((a) => _row('${a['account_id']} - ${a['account_name']}', _getAccountNetBalance(a))).toList(),
          footerLabel: 'Total Revenues',
          footerValue: totalRev,
        ),
        _reportCard(
          'Cost of Sales (COGS)',
          cogsAccs.map((a) => _row('${a['account_id']} - ${a['account_name']}', _getAccountNetBalance(a))).toList(),
          footerLabel: 'Gross Profit',
          footerValue: grossProfit,
        ),
        _reportCard(
          'Operating Expenses & Tax Summary',
          [
            ...expAccs.map((a) => _row('${a['account_id']} - ${a['account_name']}', _getAccountNetBalance(a))),
            const Divider(),
            _row('Business Profit Before Tax', businessProfitBeforeTax, isBold: true),
            _row(taxNote, profitTax),
          ],
          footerLabel: 'Net Profit After Tax',
          footerValue: netProfitAfterTax,
        ),
      ],
    );
    }
    Widget _buildBalanceSheetTab(String dateStr) {
    final assetTypes = ['Fixed Asset', 'Accumulated Depreciation', 'Inventory', 'A/R', 'Other Current Assets', 'Cash'];
    final equityTypes = ['Equity - Doesn\'t Close', 'Equity - Gets Closed', 'Equity - Retained Earnings'];
    final liabTypes = ['Long Liabilities', 'A/P', 'Other Current Liabilities'];

    final assets = _coa.where((a) => assetTypes.contains(a['account_type'])).toList();
    final equities = _coa.where((a) => equityTypes.contains(a['account_type'])).toList();
    final liabilities = _coa.where((a) => liabTypes.contains(a['account_type'])).toList();

    double totalAssets = assets.fold(0.0, (sum, a) {
      double val = _getAccountNetBalance(a);
      return a['account_type'] == 'Accumulated Depreciation' ? sum - val.abs() : sum + val;
    });

    double capFromSetup = (_company?['capital'] as num?)?.toDouble() ?? 0.0;
    double loanFromSetup = (_company?['long_term_loan'] as num?)?.toDouble() ?? 0.0;

    double totalEquity = equities.fold(0.0, (sum, a) => sum + _getAccountNetBalance(a));
    if (totalEquity == 0 && capFromSetup > 0) totalEquity = capFromSetup;

    double totalLiab = liabilities.fold(0.0, (sum, a) => sum + _getAccountNetBalance(a));
    if (totalLiab == 0 && loanFromSetup > 0) totalLiab = loanFromSetup;

    List<ReportExportLine> exportLines = [
      ...assets.map((a) => ReportExportLine(label: 'Asset (${a['account_type']}): ${a['account_id']} - ${a['account_name']}', amount: _getAccountNetBalance(a))),
      ReportExportLine(label: 'TOTAL ASSETS', amount: totalAssets, isBold: true),
      ...equities.map((a) => ReportExportLine(label: 'Equity: ${a['account_id']} - ${a['account_name']}', amount: _getAccountNetBalance(a))),
      ...liabilities.map((a) => ReportExportLine(label: 'Liability (${a['account_type']}): ${a['account_id']} - ${a['account_name']}', amount: _getAccountNetBalance(a))),
      ReportExportLine(label: 'TOTAL EQUITY & LIABILITIES', amount: totalEquity + totalLiab, isBold: true),
    ];

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _exportBar('STATEMENT OF FINANCIAL POSITION (IFRS BALANCE SHEET)', 'As of $dateStr', exportLines),
        _reportCard(
          'ASSETS (Non-Current to Current - IFRS Order)',
          assets.map((a) {
            double v = _getAccountNetBalance(a);
            if (a['account_type'] == 'Accumulated Depreciation') v = -v.abs();
            return _row('${a['account_id']} - ${a['account_name']} [${a['account_type']}]', v);
          }).toList(),
          footerLabel: 'Total Assets',
          footerValue: totalAssets,
        ),
        _reportCard(
          'EQUITY',
          [
            if (equities.isEmpty && capFromSetup > 0) _row('Paid-in Capital (Company Setup)', capFromSetup),
            ...equities.map((a) => _row('${a['account_id']} - ${a['account_name']}', _getAccountNetBalance(a))),
          ],
          footerLabel: 'Total Equity',
          footerValue: totalEquity,
        ),
        _reportCard(
          'LIABILITIES (Non-Current to Current)',
          [
            if (liabilities.isEmpty && loanFromSetup > 0) _row('Long-Term Loan (Company Setup)', loanFromSetup),
            ...liabilities.map((a) => _row('${a['account_id']} - ${a['account_name']} [${a['account_type']}]', _getAccountNetBalance(a))),
          ],
          footerLabel: 'Total Equity & Liabilities',
          footerValue: totalEquity + totalLiab,
        ),
      ],
    );
    }
    Widget _buildCashFlowTab(String dateStr) {
    final cashAccs = _coa.where((a) => a['account_type'] == 'Cash').toList();
    double totalBegCash = cashAccs.fold(0.0, (sum, a) => sum + ((a['beginning_balance'] as num?)?.toDouble() ?? 0.0));
    double totalEndCash = cashAccs.fold(0.0, (sum, a) => sum + _getAccountNetBalance(a));
    double netCashChange = totalEndCash - totalBegCash;

    List<ReportExportLine> exportLines = [
      ReportExportLine(label: 'Beginning Cash & Bank Balances', amount: totalBegCash),
      ReportExportLine(label: 'Net Increase / (Decrease) in Cash', amount: netCashChange),
      ...cashAccs.map((a) => ReportExportLine(label: 'Cash Account: ${a['account_id']} - ${a['account_name']}', amount: _getAccountNetBalance(a))),
      ReportExportLine(label: 'ENDING CASH & CASH EQUIVALENTS', amount: totalEndCash, isBold: true),
    ];

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _exportBar('STATEMENT OF CASH FLOWS (IFRS)', 'Period Ending $dateStr', exportLines),
        _reportCard(
          'Cash & Cash Equivalents Movement',
          [
            _row('Opening Cash & Bank Balance', totalBegCash),
            _row('Net Cash Flow from Activities', netCashChange),
            const Divider(),
            ...cashAccs.map((a) => _row('${a['account_id']} - ${a['account_name']}', _getAccountNetBalance(a))),
          ],
          footerLabel: 'Ending Cash & Cash Equivalents',
          footerValue: totalEndCash,
        ),
      ],
    );
  }

  Widget _buildEquityTab(String dateStr) {
    final equityTypes = ['Equity - Doesn\'t Close', 'Equity - Gets Closed', 'Equity - Retained Earnings'];
    final equities = _coa.where((a) => equityTypes.contains(a['account_type'])).toList();

    double begEquity = equities.fold(0.0, (sum, a) => sum + ((a['beginning_balance'] as num?)?.toDouble() ?? 0.0));
    double endEquity = equities.fold(0.0, (sum, a) => sum + _getAccountNetBalance(a));

    List<ReportExportLine> exportLines = [
      ReportExportLine(label: 'Opening Equity Balance', amount: begEquity),
      ...equities.map((a) => ReportExportLine(label: '${a['account_id']} - ${a['account_name']}', amount: _getAccountNetBalance(a))),
      ReportExportLine(label: 'CLOSING EQUITY BALANCE', amount: endEquity, isBold: true),
    ];

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _exportBar('STATEMENT OF CHANGES IN EQUITY (IFRS)', 'Period Ending $dateStr', exportLines),
        _reportCard(
          'Shareholders / Owners Equity Summary',
          [
            _row('Beginning Equity Balance', begEquity),
            const Divider(),
            ...equities.map((a) => _row('${a['account_id']} - ${a['account_name']}', _getAccountNetBalance(a))),
          ],
          footerLabel: 'Closing Equity Balance',
          footerValue: endEquity,
        ),
      ],
    );
  }
    Widget _buildVatWhtTab(String dateStr) {
    double taxableSales = 0.0;
    double zeroRatedSales = 0.0;
    double exemptSales = 0.0;
    double outputVat = 0.0;
    double whtReceivable = 0.0;

    for (var s in _sales) {
      double amt = (s['amount'] as num?)?.toDouble() ?? 0.0;
      String vt = (s['vat_type'] ?? '').toString();
      if (vt.contains('15%')) {
        taxableSales += amt;
      } else if (vt.contains('0%')) {
        zeroRatedSales += amt;
      } else {
        exemptSales += amt;
      }
      outputVat += (s['vat_amount'] as num?)?.toDouble() ?? 0.0;
      whtReceivable += (s['wht_amount'] as num?)?.toDouble() ?? 0.0;
    }

    double taxablePurchases = 0.0;
    double inputVat = 0.0;
    double whtPayable3 = 0.0;
    double whtPayable30 = 0.0;

    for (var p in _purchases) {
      double amt = (p['amount'] as num?)?.toDouble() ?? 0.0;
      double wht = (p['wht_amount'] as num?)?.toDouble() ?? 0.0;
      String wt = (p['wht_type'] ?? '').toString();

      taxablePurchases += amt;
      inputVat += (p['vat_amount'] as num?)?.toDouble() ?? 0.0;
      if (wt.startsWith('30%')) {
        whtPayable30 += wht;
      } else {
        whtPayable3 += wht;
      }
    }

    double netVatPayable = outputVat - inputVat;

    List<ReportExportLine> exportLines = [
      ReportExportLine(label: 'Standard 15% Taxable Sales', amount: taxableSales),
      ReportExportLine(label: 'Zero-Rated Sales (0%)', amount: zeroRatedSales),
      ReportExportLine(label: 'Exempt Sales', amount: exemptSales),
      ReportExportLine(label: 'Total Output VAT (15%)', amount: outputVat, isBold: true),
      ReportExportLine(label: 'Total Input VAT (15%)', amount: inputVat, isBold: true),
      ReportExportLine(label: netVatPayable >= 0 ? 'NET VAT PAYABLE TO MOR' : 'NET VAT CREDIT CARRIED FORWARD', amount: netVatPayable.abs(), isBold: true),
      ReportExportLine(label: '3% Withholding Tax Payable (TIN Provided)', amount: whtPayable3),
      ReportExportLine(label: '30% Withholding Tax Payable (No TIN)', amount: whtPayable30),
      ReportExportLine(label: '3% Withholding Tax Receivable (Deducted by Customers)', amount: whtReceivable),
    ];

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _exportBar('ETHIOPIAN VAT & WITHHOLDING TAX DECLARATION SUMMARY', 'As of $dateStr', exportLines),
        _reportCard(
          'Monthly Value Added Tax (VAT) Summary',
          [
            _row('Standard 15% Taxable Sales', taxableSales),
            _row('Zero-Rated Sales (0% Export)', zeroRatedSales),
            _row('VAT Exempt Sales', exemptSales),
            const Divider(),
            _row('Output VAT Collected (15%)', outputVat, isBold: true),
            _row('Input VAT Paid on Purchases (15%)', inputVat),
          ],
          footerLabel: netVatPayable >= 0 ? 'Net VAT Payable to MoR' : 'Net VAT Credit',
          footerValue: netVatPayable.abs(),
        ),
        _reportCard(
          'Withholding Tax (WHT) Summary',
          [
            _row('3% WHT Payable (Vendors with TIN)', whtPayable3),
            _row('30% WHT Payable (Vendors without TIN)', whtPayable30),
            const Divider(),
            _row('Total WHT Payable to MoR', whtPayable3 + whtPayable30, isBold: true),
            _row('3% WHT Receivable (Credit from Customers)', whtReceivable),
          ],
        ),
      ],
    );
    }
    Widget _buildDepreciationTab(String dateStr) {
    double totalCost = 0.0;
    double totalAccum = 0.0;
    double totalAnnualDep = 0.0;
    double totalNbv = 0.0;

    List<Widget> assetRows = [];
    List<ReportExportLine> exportLines = [];

    for (var a in _assets) {
      double cost = (a['cost'] as num?)?.toDouble() ?? 0.0;
      double accum = (a['accumulated_dep'] as num?)?.toDouble() ?? 0.0;
      double rate = (a['depreciation_rate'] as num?)?.toDouble() ?? 0.0;
      double nbv = cost - accum;
      bool isIntangible = (a['pool_category'] ?? '').toString().contains('Intangible');
      double annualDep = isIntangible ? (cost * rate) : (nbv * rate);
      double endingNbv = nbv - annualDep;

      totalCost += cost;
      totalAccum += accum;
      totalAnnualDep += annualDep;
      totalNbv += endingNbv;

      assetRows.add(_row('${a['asset_id']} - ${a['asset_name']} (${(rate * 100).toInt()}%) | NBV: ${endingNbv.toStringAsFixed(0)}', annualDep));
      exportLines.add(ReportExportLine(
        label: '${a['asset_id']} - ${a['asset_name']} | Cost: $cost | BegAccum: $accum | AnnualDep: ${annualDep.toStringAsFixed(2)} | EndNBV',
        amount: endingNbv,
      ));
    }

    exportLines.add(ReportExportLine(label: 'TOTAL ANNUAL TAX DEPRECIATION EXPENSE', amount: totalAnnualDep, isBold: true));

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _exportBar('ETHIOPIAN TAX DEPRECIATION SCHEDULE (PROCLAMATION 979/2016)', 'As of $dateStr', exportLines),
        _reportCard(
          'Annual Depreciation by Asset Pool',
          assetRows,
          footerLabel: 'Total Annual Depreciation Expense',
          footerValue: totalAnnualDep,
        ),
        _reportCard(
          'Fixed & Intangible Assets Summary',
          [
            _row('Total Acquisition Cost', totalCost),
            _row('Prior Accumulated Depreciation', totalAccum),
            _row('Current Year Depreciation', totalAnnualDep),
            const Divider(),
            _row('Net Book Value (Ending NBV)', totalNbv, isBold: true),
          ],
        ),
      ],
    );
    }
    Widget _buildTrialBalanceTab(String dateStr) {
    double totalDr = 0.0;
    double totalCr = 0.0;
    List<Widget> tbRows = [];
    List<ReportExportLine> exportLines = [];

    const normalDebitTypes = [
      'Fixed Asset',
      'Inventory',
      'A/R',
      'Other Current Assets',
      'Cash',
      'Cost of Sale',
      'Expenses',
    ];

    for (var acc in _coa) {
      double bal = _getAccountNetBalance(acc);
      if (bal.abs() < 0.001) continue;

      bool isNormalDr = normalDebitTypes.contains(acc['account_type']);
      double dr = 0.0;
      double cr = 0.0;

      if (isNormalDr) {
        if (bal >= 0) {
          dr = bal;
        } else {
          cr = bal.abs();
        }
      } else {
        if (bal >= 0) {
          cr = bal;
        } else {
          dr = bal.abs();
        }
      }

      totalDr += dr;
      totalCr += cr;

      tbRows.add(_row('${acc['account_id']} - ${acc['account_name']} (${dr > 0 ? 'Dr' : 'Cr'})', dr > 0 ? dr : cr));
      exportLines.add(ReportExportLine(
        label: '${acc['account_id']} - ${acc['account_name']} | Dr: ${dr.toStringAsFixed(2)} | Cr: ${cr.toStringAsFixed(2)}',
        amount: dr > 0 ? dr : -cr,
      ));
    }

    exportLines.add(ReportExportLine(label: 'TOTAL DEBIT = ${totalDr.toStringAsFixed(2)} | TOTAL CREDIT = ${totalCr.toStringAsFixed(2)}', amount: totalDr - totalCr, isBold: true));

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _exportBar('UNADJUSTED / ADJUSTED TRIAL BALANCE', 'As of $dateStr', exportLines),
        _reportCard(
          'Trial Balance Accounts',
          tbRows,
          footerLabel: 'Total Dr: ${totalDr.toStringAsFixed(2)} | Cr: ${totalCr.toStringAsFixed(2)}',
          footerValue: totalDr,
        ),
      ],
    );
  }

  Widget _buildGeneralLedgerTab(String dateStr) {
    List<ReportExportLine> exportLines = _journals
        .map((j) => ReportExportLine(
              label: '${j['date']} | ${j['account_id']} - ${j['account_name']} | Ref:${j['ref_no']} | Dr:${j['debit']} Cr:${j['credit']}',
              amount: ((j['debit'] as num?)?.toDouble() ?? 0) > 0 ? (j['debit'] as num).toDouble() : -(j['credit'] as num).toDouble(),
            ))
        .toList();

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _exportBar('GENERAL LEDGER DETAIL REPORT', 'As of $dateStr', exportLines),
        if (_journals.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('No General Ledger entries posted yet.')),
          )
        else
          ..._journals.map((j) {
            double dr = (j['debit'] as num?)?.toDouble() ?? 0.0;
            double cr = (j['credit'] as num?)?.toDouble() ?? 0.0;
            return Card(
              child: ListTile(
                dense: true,
                title: Text('${j['account_id']} - ${j['account_name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('${j['date']} | Ref: ${j['ref_no']} | ${j['description']}'),
                trailing: Text(
                  dr > 0 ? 'Dr ${dr.toStringAsFixed(2)}' : 'Cr ${cr.toStringAsFixed(2)}',
                  style: TextStyle(fontWeight: FontWeight.bold, color: dr > 0 ? Colors.teal.shade800 : Colors.indigo.shade800),
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _reportCard(String title, List<Widget> rows, {String? footerLabel, double? footerValue}) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold, color: Colors.brown.shade900)),
            const Divider(),
            if (rows.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Text('No items recorded.', style: TextStyle(color: Colors.grey, fontSize: 12)),
              )
            else
              ...rows,
            if (footerLabel != null && footerValue != null) ...[
              const Divider(thickness: 1.2),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(child: Text(footerLabel, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5))),
                  Text('${footerValue.toStringAsFixed(2)} ETB', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.brown.shade900)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _row(String label, double val, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 12.5, fontWeight: isBold ? FontWeight.bold : FontWeight.normal))),
          Text('${val.toStringAsFixed(2)} ETB', style: TextStyle(fontSize: 12.5, fontWeight: isBold ? FontWeight.bold : FontWeight.w500)),
        ],
      ),
    );
  }
}
