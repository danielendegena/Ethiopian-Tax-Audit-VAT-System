import 'package:flutter/material.dart';
import 'database_helper.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  Map<String, dynamic>? _company;
  List<Map<String, dynamic>> _transactions = [];
  List<Map<String, dynamic>> _payrollRuns = [];
  List<Map<String, dynamic>> _accounts = [];
  List<Map<String, dynamic>> _fixedAssets = [];
  List<Map<String, dynamic>> _inventory = [];
  List<Map<String, dynamic>> _journals = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 7, vsync: this);
    _loadAllReportData();
  }

  Future<void> _loadAllReportData() async {
    setState(() => _isLoading = true);
    final db = await _dbHelper.database;
    final comp = await db.query('company', limit: 1);
    final trans = await db.query('transactions', orderBy: 'date DESC');
    final pay = await db.query('payroll_runs', orderBy: 'pay_period DESC, emp_id ASC');
    final accs = await db.query('chart_of_accounts', orderBy: 'account_id ASC');
    final assets = await db.query('fixed_assets');
    final inv = await db.query('inventory');
    final jv = await db.query('journal_entries');

    setState(() {
      _company = comp.isNotEmpty ? comp.first : null;
      _transactions = trans;
      _payrollRuns = pay;
      _accounts = accs;
      _fixedAssets = assets;
      _inventory = inv;
      _journals = jv;
      _isLoading = false;
    });
  }

  Widget _buildReportHeader(String reportTitle, String subtitle) {
    final compName = _company?['name'] ?? 'Company Name Not Configured';
    final tin = _company?['tin'] ?? 'N/A';
    final vatNo = _company?['vat_number'] ?? 'N/A';
    final address = _company?['address'] ?? '';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFE8F5E9),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF1B5E20), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            compName.toString().toUpperCase(),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF1B5E20)),
            textAlign: TextAlign.center,
          ),
          Text(
            'TIN: $tin  |  VAT Reg: $vatNo${address.toString().isNotEmpty ? '  |  $address' : ''}',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            textAlign: TextAlign.center,
          ),
          const Divider(height: 14, thickness: 1),
          Text(
            reportTitle,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 12, color: Colors.black54),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
    // ==================== 1. PAYROLL REGISTER SHEET ====================
  Widget _buildPayrollRegisterTab() {
    double totBasic = 0, totAllow = 0, totOte = 0, totGross = 0, totTax = 0, totPen7 = 0, totPen11 = 0, totNet = 0;
    for (final p in _payrollRuns) {
      totBasic += (p['basic_salary'] as num?)?.toDouble() ?? 0.0;
      totAllow += ((p['taxable_allowance'] as num?)?.toDouble() ?? 0.0) +
          ((p['non_taxable_allowance'] as num?)?.toDouble() ?? 0.0);
      totOte += (p['overtime'] as num?)?.toDouble() ?? 0.0;
      totGross += (p['gross_pay'] as num?)?.toDouble() ?? 0.0;
      totTax += (p['income_tax'] as num?)?.toDouble() ?? 0.0;
      totPen7 += (p['employee_pension'] as num?)?.toDouble() ?? 0.0;
      totPen11 += (p['employer_pension'] as num?)?.toDouble() ?? 0.0;
      totNet += (p['net_pay'] as num?)?.toDouble() ?? 0.0;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildReportHeader(
            'PAYROLL REGISTER SHEET (የደመወዝ መክፈያ ቅጽ)',
            'Ethiopian Income Tax Proclamation & 7%/11% Pension Schedule',
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(Colors.purple.shade50),
              border: TableBorder.all(color: Colors.grey.shade400),
              columns: const [
                DataColumn(label: Text('Period', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('ID', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Employee Name', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Basic Salary', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Allowances', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Overtime (OTE)', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Gross Pay', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Income Tax', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Pen (7%)', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Pen (11%)', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Net Pay', style: TextStyle(fontWeight: FontWeight.bold))),
              ],
              rows: [
                ..._payrollRuns.map((p) {
                  final allow = ((p['taxable_allowance'] as num?)?.toDouble() ?? 0.0) +
                      ((p['non_taxable_allowance'] as num?)?.toDouble() ?? 0.0);
                  return DataRow(cells: [
                    DataCell(Text(p['pay_period'].toString())),
                    DataCell(Text(p['emp_id'].toString())),
                    DataCell(Text(p['emp_name'].toString())),
                    DataCell(Text(((p['basic_salary'] as num?) ?? 0).toStringAsFixed(2))),
                    DataCell(Text(allow.toStringAsFixed(2))),
                    DataCell(Text(((p['overtime'] as num?) ?? 0).toStringAsFixed(2))),
                    DataCell(Text(((p['gross_pay'] as num?) ?? 0).toStringAsFixed(2))),
                    DataCell(Text(((p['income_tax'] as num?) ?? 0).toStringAsFixed(2))),
                    DataCell(Text(((p['employee_pension'] as num?) ?? 0).toStringAsFixed(2))),
                    DataCell(Text(((p['employer_pension'] as num?) ?? 0).toStringAsFixed(2))),
                    DataCell(Text(((p['net_pay'] as num?) ?? 0).toStringAsFixed(2),
                        style: const TextStyle(fontWeight: FontWeight.bold))),
                  ]);
                }),
                DataRow(
                  color: WidgetStateProperty.all(Colors.grey.shade200),
                  cells: [
                    const DataCell(Text('TOTAL', style: TextStyle(fontWeight: FontWeight.bold))),
                    const DataCell(Text('-')),
                    DataCell(Text('${_payrollRuns.length} Staff', style: const TextStyle(fontWeight: FontWeight.bold))),
                    DataCell(Text(totBasic.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold))),
                    DataCell(Text(totAllow.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold))),
                    DataCell(Text(totOte.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold))),
                    DataCell(Text(totGross.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold))),
                    DataCell(Text(totTax.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold))),
                    DataCell(Text(totPen7.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold))),
                    DataCell(Text(totPen11.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold))),
                    DataCell(Text(totNet.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold))),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
    // ==================== 2. MoR VAT DECLARATION & AUDIT ====================
  Widget _buildVatReportTab() {
    double stdSales = 0, zeroSales = 0, exemptSales = 0, outputVat = 0;
    double stdPurchases = 0, capitalPurchases = 0, inputVat = 0;

    for (final t in _transactions) {
      final sub = (t['subtotal'] as num?)?.toDouble() ?? 0.0;
      final vat = (t['vat_amount'] as num?)?.toDouble() ?? 0.0;
      final vType = t['vat_type'] ?? '15% Standard';

      if (t['trans_type'] == 'Sale') {
        if (vType == '15% Standard') {
          stdSales += sub;
          outputVat += vat;
        } else if (vType == '0% Zero-Rated') {
          zeroSales += sub;
        } else {
          exemptSales += sub;
        }
      } else if (t['trans_type'] == 'Purchase') {
        if (t['item_category'] == 'Fixed Asset') {
          capitalPurchases += sub;
        } else {
          stdPurchases += sub;
        }
        inputVat += vat;
      }
    }

    final netVatPayable = outputVat - inputVat;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _buildReportHeader(
          'MINISTRY OF REVENUES (MoR) VAT DECLARATION & AUDIT REPORT',
          'Value Added Tax Return Form (Lines 10 – 110 Summary)',
        ),
        _reportRow('Line 10: Taxable Sales (15% Standard Rated)', stdSales),
        _reportRow('Line 15: Output VAT Collected (15%)', outputVat, isBold: true),
        _reportRow('Line 20: Zero-Rated Sales (0%)', zeroSales),
        _reportRow('Line 25: Exempt Sales', exemptSales),
        const Divider(),
        _reportRow('Line 50: Taxable Local Purchases & Expenses', stdPurchases),
        _reportRow('Line 65: Capital Goods / Fixed Asset Purchases', capitalPurchases),
        _reportRow('Line 85: Total Deductible Input VAT', inputVat, isBold: true),
        const Divider(thickness: 1.5),
        _reportRow(
          netVatPayable >= 0 ? 'Line 105: Net VAT Payable to MoR' : 'Line 110: Net VAT Credit Carried Forward',
          netVatPayable.abs(),
          isBold: true,
          highlightColor: netVatPayable >= 0 ? Colors.red.shade50 : Colors.green.shade50,
        ),
      ],
    );
  }

  // ==================== 3. WITHHOLDING TAX (WHT) REPORT ====================
  Widget _buildWhtReportTab() {
    final whtList = _transactions.where((t) => ((t['wht_amount'] as num?)?.toDouble() ?? 0.0) > 0).toList();
    double whtPayableOnPurchases = 0.0;
    double whtReceivableOnSales = 0.0;

    for (final w in whtList) {
      final amt = (w['wht_amount'] as num?)?.toDouble() ?? 0.0;
      if (w['trans_type'] == 'Purchase') {
        whtPayableOnPurchases += amt;
      } else {
        whtReceivableOnSales += amt;
      }
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _buildReportHeader(
          'WITHHOLDING TAX (3% & 30% WHT) AUDIT SCHEDULE',
          'Ethiopian Income Tax Withholding Summary & Transaction Schedule',
        ),
        _reportRow('WHT Withheld from Suppliers (Payable to MoR)', whtPayableOnPurchases, isBold: true),
        _reportRow('WHT Withheld by Customers (Advance Tax Credit)', whtReceivableOnSales, isBold: true),
        const SizedBox(height: 12),
        const Text('WHT Transaction Details:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 6),
        if (whtList.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('No Withholding Tax (3% or 30%) transactions recorded yet.'),
          ),
        ...whtList.map((w) => Card(
              child: ListTile(
                title: Text('${w['date']} | ${w['party_name']} (TIN: ${w['party_tin'] ?? 'N/A'})'),
                subtitle: Text('${w['trans_type']} - ${w['description']} | Rate: ${w['wht_rate']}%'),
                trailing: Text(
                  '${((w['wht_amount'] as num?) ?? 0).toStringAsFixed(2)} ETB',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            )),
      ],
    );
  }
    // ==================== 4. IFRS STATEMENT OF PROFIT OR LOSS ====================
  Widget _buildProfitOrLossTab() {
    double totalRevenue = 0.0;
    double cogsAndPurchases = 0.0;
    double operatingExpenses = 0.0;
    double payrollExpense = 0.0;
    double depreciationExpense = 0.0;

    for (final t in _transactions) {
      final sub = (t['subtotal'] as num?)?.toDouble() ?? 0.0;
      if (t['trans_type'] == 'Sale') {
        totalRevenue += sub;
      } else if (t['trans_type'] == 'Purchase') {
        if (t['item_category'] == 'Inventory') {
          cogsAndPurchases += sub;
        } else if (t['item_category'] == 'Operating Expense') {
          operatingExpenses += sub;
        }
      }
    }

    for (final p in _payrollRuns) {
      payrollExpense += ((p['gross_pay'] as num?)?.toDouble() ?? 0.0) +
          ((p['employer_pension'] as num?)?.toDouble() ?? 0.0);
    }

    for (final j in _journals) {
      if ((j['reference'] ?? '').toString().startsWith('DEP-')) {
        depreciationExpense += (j['debit'] as num?)?.toDouble() ?? 0.0;
      }
    }

    final grossProfit = totalRevenue - cogsAndPurchases;
    final totalOpEx = operatingExpenses + payrollExpense + depreciationExpense;
    final profitBeforeTax = grossProfit - totalOpEx;
    final estCorpTax = profitBeforeTax > 0 ? profitBeforeTax * 0.30 : 0.0;
    final netProfit = profitBeforeTax - estCorpTax;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _buildReportHeader(
          'STATEMENT OF PROFIT OR LOSS AND OTHER COMPREHENSIVE INCOME',
          'Prepared in Accordance with IFRS (Currency: ETB)',
        ),
        _reportRow('Revenue from Sales & Services', totalRevenue, isBold: true),
        _reportRow('Less: Cost of Sales / Inventory Purchases', cogsAndPurchases),
        _reportRow('Gross Profit', grossProfit, isBold: true, highlightColor: Colors.blue.shade50),
        const SizedBox(height: 8),
        _reportRow('Operating & Administrative Expenses', operatingExpenses),
        _reportRow('Salaries, Wages & Employer Pension (11%)', payrollExpense),
        _reportRow('Depreciation Expense', depreciationExpense),
        _reportRow('Profit Before Income Tax', profitBeforeTax, isBold: true),
        _reportRow('Estimated Business Income Tax (30%)', estCorpTax),
        const Divider(thickness: 1.5),
        _reportRow(
          'Net Profit / (Loss) for the Period',
          netProfit,
          isBold: true,
          highlightColor: netProfit >= 0 ? Colors.green.shade50 : Colors.red.shade50,
        ),
      ],
    );
  }

  // ==================== 5. IFRS STATEMENT OF FINANCIAL POSITION ====================
  Widget _buildFinancialPositionTab() {
    double fixedAssetsCost = 0.0;
    double accumDep = 0.0;
    for (final fa in _fixedAssets) {
      fixedAssetsCost += (fa['cost'] as num?)?.toDouble() ?? 0.0;
      accumDep += (fa['accumulated_depreciation'] as num?)?.toDouble() ?? 0.0;
    }
    for (final t in _transactions) {
      if (t['trans_type'] == 'Purchase' && t['item_category'] == 'Fixed Asset') {
        fixedAssetsCost += (t['subtotal'] as num?)?.toDouble() ?? 0.0;
      }
    }
    final netFixedAssets = fixedAssetsCost - accumDep;

    double inventoryValue = 0.0;
    for (final item in _inventory) {
      inventoryValue += (item['on_hand_amount'] as num?)?.toDouble() ?? 0.0;
    }

    double cashAndBank = 0.0;
    double accountsReceivable = 0.0;
    double accountsPayable = 0.0;
    double beginningCapital = 0.0;

    for (final acc in _accounts) {
      final bal = (acc['beginning_balance'] as num?)?.toDouble() ?? 0.0;
      final type = acc['account_type'] ?? '';
      if (type == 'Cash') cashAndBank += bal;
      if (type == 'Accounts Receivable') accountsReceivable += bal;
      if (type == 'Accounts Payable') accountsPayable += bal;
      if (type == 'Equity / Capital') beginningCapital += bal;
    }

    for (final t in _transactions) {
      final tot = (t['total_amount'] as num?)?.toDouble() ?? 0.0;
      final pm = t['payment_method'] ?? '';
      if (t['trans_type'] == 'Sale') {
        if (pm.contains('Receivable')) {
          accountsReceivable += tot;
        } else {
          cashAndBank += tot;
        }
      } else if (t['trans_type'] == 'Purchase') {
        if (pm.contains('Payable')) {
          accountsPayable += tot;
        } else {
          cashAndBank -= tot;
        }
      }
    }

    final totalNonCurrentAssets = netFixedAssets;
    final totalCurrentAssets = cashAndBank + accountsReceivable + inventoryValue;
    final totalAssets = totalNonCurrentAssets + totalCurrentAssets;

    const nonCurrentLiabilities = 0.0;
    final currentLiabilities = accountsPayable;
    final totalEquity = totalAssets - (nonCurrentLiabilities + currentLiabilities);

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _buildReportHeader(
          'STATEMENT OF FINANCIAL POSITION (BALANCE SHEET)',
          'Prepared in Accordance with IFRS (Currency: ETB)',
        ),
        const Text('NON-CURRENT ASSETS', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1B5E20))),
        _reportRow('Property, Plant & Equipment (Cost)', fixedAssetsCost),
        _reportRow('Less: Accumulated Depreciation', accumDep),
        _reportRow('Total Non-Current Assets', totalNonCurrentAssets, isBold: true),
        const SizedBox(height: 8),
        const Text('CURRENT ASSETS', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1B5E20))),
        _reportRow('Inventory (On-Hand Value)', inventoryValue),
        _reportRow('Trade & Other Receivables', accountsReceivable),
        _reportRow('Cash and Cash Equivalents', cashAndBank),
        _reportRow('Total Current Assets', totalCurrentAssets, isBold: true),
        _reportRow('TOTAL ASSETS', totalAssets, isBold: true, highlightColor: Colors.green.shade50),
        const Divider(thickness: 1.5),
        const Text('NON-CURRENT LIABILITIES', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1B5E20))),
        _reportRow('Long-Term Borrowings & Provisions', nonCurrentLiabilities),
        const SizedBox(height: 8),
        const Text('CURRENT LIABILITIES', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1B5E20))),
        _reportRow('Trade & Tax Payables', currentLiabilities),
        const SizedBox(height: 8),
        const Text('EQUITY & CAPITAL', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1B5E20))),
        _reportRow('Paid-Up Capital & Retained Earnings', totalEquity, isBold: true),
        _reportRow('TOTAL EQUITY AND LIABILITIES', totalAssets, isBold: true, highlightColor: Colors.blue.shade50),
      ],
    );
  }
    // ==================== 6. IFRS STATEMENT OF CHANGES IN EQUITY ====================
  Widget _buildChangesInEquityTab() {
    double openingCapital = 0.0;
    for (final acc in _accounts) {
      if ((acc['account_type'] ?? '') == 'Equity / Capital') {
        openingCapital += (acc['beginning_balance'] as num?)?.toDouble() ?? 0.0;
      }
    }

    double rev = 0.0, exp = 0.0;
    for (final t in _transactions) {
      final sub = (t['subtotal'] as num?)?.toDouble() ?? 0.0;
      if (t['trans_type'] == 'Sale') rev += sub;
      if (t['trans_type'] == 'Purchase' && t['item_category'] != 'Fixed Asset') exp += sub;
    }
    for (final p in _payrollRuns) {
      exp += ((p['gross_pay'] as num?)?.toDouble() ?? 0.0) +
          ((p['employer_pension'] as num?)?.toDouble() ?? 0.0);
    }
    final netIncome = rev - exp;
    final closingEquity = openingCapital + netIncome;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _buildReportHeader(
          'STATEMENT OF CHANGES IN EQUITY',
          'Prepared in Accordance with IFRS (Currency: ETB)',
        ),
        _reportRow('Balance at Beginning of Period (Capital)', openingCapital, isBold: true),
        _reportRow('Total Comprehensive Income / (Loss) for the Period', netIncome),
        _reportRow('Dividends / Owner Drawings', 0.0),
        const Divider(thickness: 1.5),
        _reportRow('Balance at End of Period (Closing Equity)', closingEquity,
            isBold: true, highlightColor: Colors.green.shade50),
      ],
    );
  }

  // ==================== 7. IFRS STATEMENT OF CASH FLOWS ====================
  Widget _buildCashFlowsTab() {
    double cashInCustomers = 0.0;
    double cashOutSuppliers = 0.0;
    double cashOutCapEx = 0.0;
    double cashOutPayroll = 0.0;

    for (final t in _transactions) {
      final tot = (t['total_amount'] as num?)?.toDouble() ?? 0.0;
      final pm = t['payment_method'] ?? '';
      if (t['trans_type'] == 'Sale' && !pm.contains('Receivable')) {
        cashInCustomers += tot;
      } else if (t['trans_type'] == 'Purchase' && !pm.contains('Payable')) {
        if (t['item_category'] == 'Fixed Asset') {
          cashOutCapEx += tot;
        } else {
          cashOutSuppliers += tot;
        }
      }
    }

    for (final p in _payrollRuns) {
      cashOutPayroll += (p['net_pay'] as num?)?.toDouble() ?? 0.0;
    }

    final netOperatingCash = cashInCustomers - cashOutSuppliers - cashOutPayroll;
    final netInvestingCash = -cashOutCapEx;
    const netFinancingCash = 0.0;
    final netCashChange = netOperatingCash + netInvestingCash + netFinancingCash;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _buildReportHeader(
          'STATEMENT OF CASH FLOWS (DIRECT METHOD)',
          'Prepared in Accordance with IFRS (Currency: ETB)',
        ),
        const Text('CASH FLOWS FROM OPERATING ACTIVITIES', style: TextStyle(fontWeight: FontWeight.bold)),
        _reportRow('Cash Receipts from Customers', cashInCustomers),
        _reportRow('Cash Paid to Suppliers & Operating Expenses', -cashOutSuppliers),
        _reportRow('Cash Paid to Employees (Net Payroll)', -cashOutPayroll),
        _reportRow('Net Cash from Operating Activities', netOperatingCash, isBold: true),
        const SizedBox(height: 10),
        const Text('CASH FLOWS FROM INVESTING ACTIVITIES', style: TextStyle(fontWeight: FontWeight.bold)),
        _reportRow('Acquisition of Property, Plant & Equipment', -cashOutCapEx),
        _reportRow('Net Cash used in Investing Activities', netInvestingCash, isBold: true),
        const SizedBox(height: 10),
        const Text('CASH FLOWS FROM FINANCING ACTIVITIES', style: TextStyle(fontWeight: FontWeight.bold)),
        _reportRow('Net Cash from Financing Activities', netFinancingCash, isBold: true),
        const Divider(thickness: 1.5),
        _reportRow('Net Increase / (Decrease) in Cash & Cash Equivalents', netCashChange,
            isBold: true, highlightColor: Colors.blue.shade50),
      ],
    );
  }
    Widget _reportRow(String label, double amount, {bool isBold = false, Color? highlightColor}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
      margin: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        color: highlightColor ?? Colors.transparent,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontWeight: isBold ? FontWeight.bold : FontWeight.normal, fontSize: 13.5),
            ),
          ),
          Text(
            '${amount.toStringAsFixed(2)} ETB',
            style: TextStyle(fontWeight: isBold ? FontWeight.bold : FontWeight.w500, fontSize: 13.5),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tax Audit, Payroll & IFRS Reports'),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(text: 'Payroll Register'),
            Tab(text: 'VAT Declaration'),
            Tab(text: 'WHT Report'),
            Tab(text: 'Profit or Loss (IFRS)'),
            Tab(text: 'Financial Position (IFRS)'),
            Tab(text: 'Changes in Equity'),
            Tab(text: 'Cash Flows (IFRS)'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildPayrollRegisterTab(),
                _buildVatReportTab(),
                _buildWhtReportTab(),
                _buildProfitOrLossTab(),
                _buildFinancialPositionTab(),
                _buildChangesInEquityTab(),
                _buildCashFlowsTab(),
              ],
            ),
    );
  }
}
