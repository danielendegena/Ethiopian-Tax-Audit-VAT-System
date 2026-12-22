import 'package:flutter/material.dart';
import 'database_helper.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  String _companyName = 'ET Tax & VAT Accounting';
  String _companyTin = '';
  int _selectedYear = DateTime.now().year;
  int _selectedMonth = DateTime.now().month;
  String _periodMode = 'Monthly';
  bool _isLoading = true;

  List<Map<String, dynamic>> _accounts = [];
  List<Map<String, dynamic>> _journals = [];
  List<Map<String, dynamic>> _transactions = [];

  @override
  void initState() {
    super.initState();
    _loadReportData();
  }

  Future<void> _loadReportData() async {
    setState(() => _isLoading = true);
    final db = await DatabaseHelper.instance.database;

    final comp = await db.query('company', limit: 1);
    if (comp.isNotEmpty) {
      _companyName = comp.first['name']?.toString() ?? 'Company Name';
      _companyTin = comp.first['tin']?.toString() ?? '';
    }

    _accounts = await db.query('chart_of_accounts', orderBy: 'account_code ASC');

    if (_periodMode == 'Monthly') {
      _journals = await db.query(
        'journal_entries',
        where: 'fiscal_year = ? AND fiscal_month = ?',
        whereArgs: [_selectedYear, _selectedMonth],
      );
      _transactions = await db.query(
        'transactions',
        where: 'fiscal_year = ? AND fiscal_month = ?',
        whereArgs: [_selectedYear, _selectedMonth],
      );
    } else if (_periodMode == 'Annual') {
      _journals = await db.query(
        'journal_entries',
        where: 'fiscal_year = ?',
        whereArgs: [_selectedYear],
      );
      _transactions = await db.query(
        'transactions',
        where: 'fiscal_year = ?',
        whereArgs: [_selectedYear],
      );
    } else {
      _journals = await db.query('journal_entries');
      _transactions = await db.query('transactions');
    }

    if (mounted) setState(() => _isLoading = false);
  }

  String _getPeriodSubtitle() {
    if (_periodMode == 'Monthly') {
      return 'For the Month Ended $_selectedYear-${_selectedMonth.toString().padLeft(2, '0')} | TIN: $_companyTin';
    } else if (_periodMode == 'Annual') {
      return 'For the Fiscal Year Ended $_selectedYear | TIN: $_companyTin';
    }
    return 'Multi-Year Cumulative Report | TIN: $_companyTin';
  }

  Widget _buildThreeLineHeader(String reportTitle) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1B5E20).withOpacity(0.08),
        border: Border.all(color: const Color(0xFF1B5E20), width: 1.2),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Text(
            _companyName.toUpperCase(),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF1B5E20)),
          ),
          const SizedBox(height: 4),
          Text(
            reportTitle,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.black87),
          ),
          const SizedBox(height: 4),
          Text(
            _getPeriodSubtitle(),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5, fontStyle: FontStyle.italic, color: Colors.black54),
          ),
        ],
      ),
    );
  }

  double _getAccountBalance(String accountCode, String normalBalance) {
    double debit = 0;
    double credit = 0;
    for (final j in _journals) {
      if (j['account_code'] == accountCode) {
        debit += (j['debit'] as num?)?.toDouble() ?? 0.0;
        credit += (j['credit'] as num?)?.toDouble() ?? 0.0;
      }
    }
    return normalBalance == 'Debit' ? (debit - credit) : (credit - debit);
  }

  double _sumByPeachtreeType(String peachtreeType) {
    double total = 0;
    for (final acc in _accounts) {
      if (acc['account_type'] == peachtreeType) {
        total += _getAccountBalance(
          acc['account_code'].toString(),
          acc['normal_balance'].toString(),
        );
      }
    }
    return total;
  }

  Widget _rowItem(String label, double amount, {bool isBold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                fontSize: isBold ? 14 : 13,
                color: color ?? Colors.black87,
              ),
            ),
          ),
          Text(
            amount.toStringAsFixed(2),
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              fontSize: isBold ? 14 : 13,
              color: color ?? Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComprehensiveIncomeTab() {
    final income = _sumByPeachtreeType('Income');
    final cogs = _sumByPeachtreeType('Cost of Sales');
    final grossProfit = income - cogs;
    final expenses = _sumByPeachtreeType('Expenses');
    final profitBeforeTax = grossProfit - expenses;
    final estTax = profitBeforeTax > 0 ? profitBeforeTax * 0.30 : 0.0;
    final netComprehensiveIncome = profitBeforeTax - estTax;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _buildThreeLineHeader('Statement of Profit or Loss and Other Comprehensive Income'),
        _rowItem('Revenue / Income', income, isBold: true),
        _rowItem('Less: Cost of Sales (COGS)', cogs),
        const Divider(),
        _rowItem('Gross Profit', grossProfit, isBold: true, color: Colors.green.shade800),
        const SizedBox(height: 8),
        _rowItem('Operating & Administrative Expenses', expenses),
        const Divider(),
        _rowItem('Profit Before Income Tax', profitBeforeTax, isBold: true),
        _rowItem('Estimated Corporate Income Tax (30%)', estTax),
        const Divider(thickness: 1.5),
        _rowItem('Total Comprehensive Income for the Period', netComprehensiveIncome, isBold: true, color: const Color(0xFF1B5E20)),
      ],
    );
  }
    Widget _buildSfpReverseLiquidityTab() {
    final fixedAssets = _sumByPeachtreeType('Fixed Assets');
    final accumDepr = _sumByPeachtreeType('Accumulated Depreciation');
    final netNonCurrentAssets = fixedAssets - accumDepr;

    final inventory = _sumByPeachtreeType('Inventory');
    final ar = _sumByPeachtreeType('Accounts Receivable');
    final otherCA = _sumByPeachtreeType('Other Current Assets');
    final cash = _sumByPeachtreeType('Cash');
    final totalCurrentAssets = inventory + ar + otherCA + cash;
    final totalAssets = netNonCurrentAssets + totalCurrentAssets;

    final capital = _sumByPeachtreeType("Equity - Doesn't Close");
    final retained = _sumByPeachtreeType('Equity - Retained Earnings');
    final drawings = _sumByPeachtreeType('Equity - Gets Closed');
    final netIncome = _sumByPeachtreeType('Income') - _sumByPeachtreeType('Cost of Sales') - _sumByPeachtreeType('Expenses');
    final totalEquity = capital + retained + netIncome - drawings;

    final longTermLiab = _sumByPeachtreeType('Long-Term Liabilities');

    final ap = _sumByPeachtreeType('Accounts Payable');
    final otherCL = _sumByPeachtreeType('Other Current Liabilities');
    final totalCurrentLiab = ap + otherCL;
    final totalEquityAndLiab = totalEquity + longTermLiab + totalCurrentLiab;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _buildThreeLineHeader('Statement of Financial Position (IFRS - Reverse Liquidity)'),
        const Text('ASSETS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1B5E20))),
        const Text('  Non-Current Assets', style: TextStyle(fontWeight: FontWeight.bold)),
        _rowItem('    Property, Plant & Equipment (Fixed Assets)', fixedAssets),
        _rowItem('    Less: Accumulated Depreciation', -accumDepr),
        _rowItem('  Total Non-Current Assets', netNonCurrentAssets, isBold: true),
        const SizedBox(height: 6),
        const Text('  Current Assets (Least Liquid to Most Liquid)', style: TextStyle(fontWeight: FontWeight.bold)),
        _rowItem('    Inventory', inventory),
        _rowItem('    Accounts Receivable', ar),
        _rowItem('    Other Current Assets (VAT/WHT Rec., Prepayments)', otherCA),
        _rowItem('    Cash and Cash Equivalents', cash),
        _rowItem('  Total Current Assets', totalCurrentAssets, isBold: true),
        const Divider(thickness: 1.5),
        _rowItem('TOTAL ASSETS', totalAssets, isBold: true, color: const Color(0xFF1B5E20)),
        const SizedBox(height: 14),

        const Text('EQUITY AND LIABILITIES', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1B5E20))),
        const Text('  Equity / Capital', style: TextStyle(fontWeight: FontWeight.bold)),
        _rowItem("    Share / Owner Capital (Equity - Doesn't Close)", capital),
        _rowItem('    Retained Earnings', retained),
        _rowItem('    Current Period Profit / (Loss)', netIncome),
        _rowItem('    Less: Drawings / Dividends (Equity - Gets Closed)', -drawings),
        _rowItem('  Total Equity', totalEquity, isBold: true),
        const SizedBox(height: 6),
        const Text('  Non-Current Liabilities', style: TextStyle(fontWeight: FontWeight.bold)),
        _rowItem('    Long-Term Liabilities', longTermLiab),
        const SizedBox(height: 6),
        const Text('  Current Liabilities', style: TextStyle(fontWeight: FontWeight.bold)),
        _rowItem('    Accounts Payable', ap),
        _rowItem('    Other Current Liabilities (VAT, WHT, Tax, Pension)', otherCL),
        _rowItem('  Total Current Liabilities', totalCurrentLiab, isBold: true),
        const Divider(thickness: 1.5),
        _rowItem('TOTAL EQUITY AND LIABILITIES', totalEquityAndLiab, isBold: true, color: const Color(0xFF1B5E20)),
      ],
    );
  }

  Widget _buildChangesInEquityTab() {
    final capital = _sumByPeachtreeType("Equity - Doesn't Close");
    final retained = _sumByPeachtreeType('Equity - Retained Earnings');
    final drawings = _sumByPeachtreeType('Equity - Gets Closed');
    final netIncome = _sumByPeachtreeType('Income') - _sumByPeachtreeType('Cost of Sales') - _sumByPeachtreeType('Expenses');
    final endingEquity = capital + retained + netIncome - drawings;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _buildThreeLineHeader('Statement of Changes in Equity'),
        _rowItem('Opening Share / Owner Capital', capital),
        _rowItem('Opening Retained Earnings', retained),
        _rowItem('Add: Profit / (Loss) for the Period', netIncome),
        _rowItem('Less: Owner Drawings / Dividends', -drawings),
        const Divider(thickness: 1.5),
        _rowItem('Closing Total Equity', endingEquity, isBold: true, color: const Color(0xFF1B5E20)),
      ],
    );
  }

  Widget _buildCashFlowsTab() {
    final netIncome = _sumByPeachtreeType('Income') - _sumByPeachtreeType('Cost of Sales') - _sumByPeachtreeType('Expenses');
    final depr = _getAccountBalance('6030', 'Debit');
    final operatingCash = netIncome + depr;
    final investingCash = -_sumByPeachtreeType('Fixed Assets');
    final financingCash = _sumByPeachtreeType("Equity - Doesn't Close") + _sumByPeachtreeType('Long-Term Liabilities') - _sumByPeachtreeType('Equity - Gets Closed');
    final netCashChange = operatingCash + investingCash + financingCash;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _buildThreeLineHeader('Statement of Cash Flows (Indirect Method)'),
        _rowItem('Net Profit / (Loss)', netIncome),
        _rowItem('Add: Non-Cash Depreciation Expense', depr),
        _rowItem('Net Cash from Operating Activities', operatingCash, isBold: true),
        const Divider(),
        _rowItem('Net Cash used in Investing Activities (Fixed Assets)', investingCash, isBold: true),
        const Divider(),
        _rowItem('Net Cash from Financing Activities (Capital & Loans)', financingCash, isBold: true),
        const Divider(thickness: 1.5),
        _rowItem('Net Increase / (Decrease) in Cash', netCashChange, isBold: true, color: const Color(0xFF1B5E20)),
      ],
    );
  }
    Widget _buildFullAuditReportTab() {
    double outputVat15 = 0;
    double zeroRatedSales = 0;
    double exemptSales = 0;
    double inputVat = 0;
    double whtWithheldByUs = 0;
    double whtWithheldFromUs = 0;

    final List<Map<String, dynamic>> whtRecords = [];

    for (final tx in _transactions) {
      final type = tx['tx_type']?.toString() ?? '';
      final vatType = tx['vat_type']?.toString() ?? '';
      final taxable = (tx['taxable_amount'] as num?)?.toDouble() ?? 0.0;
      final vat = (tx['vat_amount'] as num?)?.toDouble() ?? 0.0;
      final wht = (tx['wht_amount'] as num?)?.toDouble() ?? 0.0;

      if (type == 'Sale') {
        if (vatType.contains('15%')) outputVat15 += vat;
        if (vatType.contains('0%') || vatType.contains('Zero')) zeroRatedSales += taxable;
        if (vatType.contains('Exempt')) exemptSales += taxable;
        if (wht > 0) {
          whtWithheldFromUs += wht;
          whtRecords.add(tx);
        }
      } else if (type == 'Purchase') {
        inputVat += vat;
        if (wht > 0) {
          whtWithheldByUs += wht;
          whtRecords.add(tx);
        }
      }
    }

    final jWhtRec = _getAccountBalance('1310', 'Debit');
    final jWhtPay = _getAccountBalance('2110', 'Credit');
    if (whtWithheldFromUs == 0 && jWhtRec > 0) whtWithheldFromUs = jWhtRec;
    if (whtWithheldByUs == 0 && jWhtPay > 0) whtWithheldByUs = jWhtPay;

    final netVatPayable = outputVat15 - inputVat;

    double totalDebits = 0;
    double totalCredits = 0;
    for (final j in _journals) {
      totalDebits += (j['debit'] as num?)?.toDouble() ?? 0.0;
      totalCredits += (j['credit'] as num?)?.toDouble() ?? 0.0;
    }
    final isBalanced = (totalDebits - totalCredits).abs() < 0.01;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _buildThreeLineHeader('Comprehensive Tax (VAT & WHT) and 4 IFRS FS Audit Report'),
        const Text('1. VAT AUDIT SUMMARY (የተጨማሪ እሴት ታክስ ኦዲት)', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1B5E20))),
        _rowItem('Output VAT Collected (15% Standard)', outputVat15),
        _rowItem('Zero-Rated Sales Base (0%)', zeroRatedSales),
        _rowItem('Exempt Sales Base', exemptSales),
        _rowItem('Less: Input VAT Paid on Purchases', -inputVat),
        _rowItem(netVatPayable >= 0 ? 'Net VAT Payable to ERCA' : 'Net VAT Credit / Carry Forward', netVatPayable, isBold: true),
        const Divider(thickness: 1.2),

        const Text('2. WITHHOLDING TAX AUDIT (3% & 30% WHT)', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1B5E20))),
        _rowItem('WHT Payable (Withheld by Us on Purchases - 3%/30%)', whtWithheldByUs, isBold: true),
        _rowItem('WHT Receivable (Withheld from Us on Sales - 3%)', whtWithheldFromUs, isBold: true),
        if (whtRecords.isEmpty)
          const Padding(
            padding: EdgeInsets.all(8.0),
            child: Text('በዚህ ጊዜ ውስጥ የተመዘገበ የWHT ደረሰኝ የለም።', style: TextStyle(color: Colors.grey, fontSize: 12)),
          )
        else
          ...whtRecords.map((r) => ListTile(
                dense: true,
                title: Text('${r['counterparty_name']} (TIN: ${r['counterparty_tin'] ?? 'N/A'})'),
                subtitle: Text('Inv: ${r['invoice_no']} | Date: ${r['tx_date']} | ${r['tx_type']}'),
                trailing: Text('WHT: ${(r['wht_amount'] as num).toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
              )),
        const Divider(thickness: 1.2),

        const Text('3. 4 IFRS FINANCIAL STATEMENTS AUDIT CHECK', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1B5E20))),
        _rowItem('Total Journal Debits Audited', totalDebits),
        _rowItem('Total Journal Credits Audited', totalCredits),
        _rowItem('Double-Entry Accounting Integrity', isBalanced ? 0.00 : (totalDebits - totalCredits),
            isBold: true, color: isBalanced ? Colors.green : Colors.red),
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: Text(
            isBalanced
                ? '✅ AUDIT OPINION: 4ቱም የIFRS ሪፖርቶች (Comprehensive Income, SFP Reverse Liquidity, Changes in Equity, Cash Flows) በትክክለኛ የDouble-Entry ሚዛን ላይ የተመሰረቱ ናቸው።'
                : '⚠️ AUDIT ALERT: በ Debit እና Credit መካከል ልዩነት ተገኝቷል!',
            style: TextStyle(fontWeight: FontWeight.w600, color: isBalanced ? Colors.green.shade800 : Colors.red),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('IFRS & Tax Audit Reports'),
          backgroundColor: const Color(0xFF1B5E20),
          foregroundColor: Colors.white,
          bottom: const TabBar(
            isScrollable: true,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.amber,
            tabs: [
              Tab(text: 'Comprehensive Income'),
              Tab(text: 'SFP (IFRS Reverse)'),
              Tab(text: 'Changes in Equity'),
              Tab(text: 'Cash Flows'),
              Tab(text: 'Full Audit (VAT/WHT/FS)'),
            ],
          ),
        ),
        body: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              color: Colors.grey.shade200,
              child: Row(
                children: [
                  DropdownButton<String>(
                    value: _periodMode,
                    items: const [
                      DropdownMenuItem(value: 'Monthly', child: Text('Monthly')),
                      DropdownMenuItem(value: 'Annual', child: Text('Annual')),
                      DropdownMenuItem(value: 'Multi-Year', child: Text('Multi-Year')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _periodMode = val);
                        _loadReportData();
                      }
                    },
                  ),
                  const SizedBox(width: 12),
                  if (_periodMode != 'Multi-Year')
                    DropdownButton<int>(
                      value: _selectedYear,
                      items: List.generate(10, (i) => 2020 + i)
                          .map((y) => DropdownMenuItem(value: y, child: Text('$y')))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedYear = val);
                          _loadReportData();
                        }
                      },
                    ),
                  const SizedBox(width: 12),
                  if (_periodMode == 'Monthly')
                    DropdownButton<int>(
                      value: _selectedMonth,
                      items: List.generate(12, (i) => i + 1)
                          .map((m) => DropdownMenuItem(value: m, child: Text('Month $m')))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedMonth = val);
                          _loadReportData();
                        }
                      },
                    ),
                ],
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : TabBarView(
                      children: [
                        _buildComprehensiveIncomeTab(),
                        _buildSfpReverseLiquidityTab(),
                        _buildChangesInEquityTab(),
                        _buildCashFlowsTab(),
                        _buildFullAuditReportTab(),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

