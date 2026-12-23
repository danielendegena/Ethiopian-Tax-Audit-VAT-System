import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'database_helper.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final dbHelper = DatabaseHelper.instance;
  final NumberFormat _fmt = NumberFormat('#,##0.00', 'en_US');

  String _periodMode = 'Monthly'; // 'Monthly', 'Annual', 'All'
  String _selectedMonth = DateFormat('yyyy-MM').format(DateTime.now());
  String _selectedYear = DateFormat('yyyy').format(DateTime.now());

  Map<String, dynamic>? _company;
  List<Map<String, dynamic>> _accounts = [];
  List<Map<String, dynamic>> _journalEntries = [];
  List<Map<String, dynamic>> _transactions = [];
  List<Map<String, dynamic>> _payrollRuns = [];
  List<Map<String, dynamic>> _fixedAssets = [];

  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadReportData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadReportData() async {
    setState(() => _isLoading = true);
    final db = await dbHelper.database;
    final company = await dbHelper.getCompanyProfile();
    final accounts = await db.query('chart_of_accounts', orderBy: 'code ASC');
    final journals = await db.query('journal_entries', orderBy: 'date DESC');
    final txns = await db.query('transactions', orderBy: 'date DESC');
    final payrolls = await db.query('payroll_runs', orderBy: 'id DESC');
    final assets = await db.query('fixed_assets', orderBy: 'id ASC');

    if (mounted) {
      setState(() {
        _company = company;
        _accounts = accounts;
        _journalEntries = journals;
        _transactions = txns;
        _payrollRuns = payrolls;
        _fixedAssets = assets;
        _isLoading = false;
      });
    }
  }

  bool _matchesPeriod(String? dateStr) {
    if (_periodMode == 'All' || dateStr == null || dateStr.isEmpty) return true;
    if (_periodMode == 'Monthly') {
      return dateStr.startsWith(_selectedMonth);
    }
    if (_periodMode == 'Annual') {
      return dateStr.startsWith(_selectedYear);
    }
    return true;
  }

  List<Map<String, dynamic>> get _filteredTransactions =>
      _transactions.where((t) => _matchesPeriod(t['date']?.toString())).toList();

  List<Map<String, dynamic>> get _filteredJournals =>
      _journalEntries.where((j) => _matchesPeriod(j['date']?.toString())).toList();

  List<Map<String, dynamic>> get _filteredPayrolls =>
      _payrollRuns.where((p) => _matchesPeriod(p['pay_date']?.toString())).toList();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Audit & IFRS Reports (ሪፖርቶች)'),
        backgroundColor: Colors.teal.shade900,
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.amber,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(icon: Icon(Icons.account_balance), text: '4 IFRS Statements'),
            Tab(icon: Icon(Icons.receipt_long), text: 'VAT Audit Report'),
            Tab(icon: Icon(Icons.fact_check), text: 'General Audit Report'),
          ],
        ),
      ),
      body: Column(
        children: [
          _buildPeriodFilterBar(),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _buildIfsStatementsTab(),
                      _buildVatAuditTab(),
                      _buildGeneralAuditTab(),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildPeriodFilterBar() {
    return Container(
      color: Colors.teal.shade50,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          const Icon(Icons.filter_alt, color: Colors.teal),
          const SizedBox(width: 8),
          DropdownButton<String>(
            value: _periodMode,
            items: const [
              DropdownMenuItem(value: 'Monthly', child: Text('ወርሃዊ (Monthly)')),
              DropdownMenuItem(value: 'Annual', child: Text('ዓመታዊ (Annual)')),
              DropdownMenuItem(value: 'All', child: Text('ሙሉ ጊዜ (Multi-Year)')),
            ],
            onChanged: (val) {
              if (val != null) setState(() => _periodMode = val);
            },
          ),
          const SizedBox(width: 12),
          if (_periodMode == 'Monthly')
            Expanded(
              child: InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: DateTime.now(),
                    firstDate: DateTime(2015),
                    lastDate: DateTime(2035),
                  );
                  if (picked != null) {
                    setState(() {
                      _selectedMonth = DateFormat('yyyy-MM').format(picked);
                    });
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.teal),
                    borderRadius: BorderRadius.circular(6),
                    color: Colors.white,
                  ),
                  child: Text('ወር: $_selectedMonth 📅',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ),
          if (_periodMode == 'Annual')
            Expanded(
              child: DropdownButtonFormField<String>(
                value: _selectedYear,
                decoration: const InputDecoration(
                  contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  border: OutlineInputBorder(),
                  fillColor: Colors.white,
                  filled: true,
                ),
                items: List.generate(12, (i) => (2020 + i).toString())
                    .map((y) => DropdownMenuItem(value: y, child: Text('ዓመት: $y')))
                    .toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedYear = val);
                },
              ),
            ),
          if (_periodMode == 'All')
            const Expanded(
              child: Text(
                'ሁሉም የተመዘገቡ ዓመታት (Multi-Year Cumulative)',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }
    // ===========================================================================
  // 3-LINE REPORT HEADER (1. Company Name | 2. Statement Title | 3. Date/Month/Year)
  // ===========================================================================
  Widget _buildThreeLineHeader(String statementTitle) {
    final compName = (_company?['name'] ?? 'COMPANY NAME NOT SET').toString().toUpperCase();
    final tin = _company?['tin'] ?? '-';
    final cat = _company?['tax_category'] ?? 'Category A';

    String periodLine;
    if (_periodMode == 'Monthly') {
      periodLine = 'For the Month Ended: $_selectedMonth';
    } else if (_periodMode == 'Annual') {
      periodLine = 'For the Fiscal Year Ended: $_selectedYear';
    } else {
      periodLine = 'As of Date: ${DateFormat('yyyy-MM-dd').format(DateTime.now())} (Multi-Year)';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        border: Border.all(color: Colors.teal.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Text(
            compName,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.teal.shade900,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            statementTitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            '$periodLine  |  TIN: $tin ($cat)',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Colors.grey.shade800,
            ),
          ),
        ],
      ),
    );
  }

  double _getAccountBalance(String code, String type) {
    double debit = 0.0;
    double credit = 0.0;
    for (final j in _filteredJournals) {
      if (j['account_code'] == code) {
        debit += (j['debit'] ?? 0).toDouble();
        credit += (j['credit'] ?? 0).toDouble();
      }
    }
    if (type == 'Asset' || type == 'Expense') {
      return debit - credit;
    } else {
      return credit - debit;
    }
  }

  // ===========================================================================
  // TAB 1: 4 IFRS FINANCIAL STATEMENTS
  // ===========================================================================
  Widget _buildIfsStatementsTab() {
    // Revenue & Expenses calculation
    double totalRevenue = 0.0;
    double totalCOGS = 0.0;
    double totalOpEx = 0.0;

    final revAccounts = _accounts.where((a) => a['type'] == 'Revenue').toList();
    final expAccounts = _accounts.where((a) => a['type'] == 'Expense').toList();

    for (final acc in revAccounts) {
      totalRevenue += _getAccountBalance(acc['code'], 'Revenue');
    }
    for (final acc in expAccounts) {
      final bal = _getAccountBalance(acc['code'], 'Expense');
      if (acc['code'].toString().startsWith('5')) {
        totalCOGS += bal;
      } else {
        totalOpEx += bal;
      }
    }

    final grossProfit = totalRevenue - totalCOGS;
    final netIncomeBeforeTax = grossProfit - totalOpEx;
    final profitTaxRate = (_company?['tax_category'] == 'Category B') ? 0.30 : 0.30;
    final profitTax = netIncomeBeforeTax > 0 ? netIncomeBeforeTax * profitTaxRate : 0.0;
    final netIncomeAfterTax = netIncomeBeforeTax - profitTax;

    // Balance Sheet Groups (IFRS Order: Non-Current Assets, Current Assets, Non-Current Liab, Current Liab, Equity)
    final nonCurrentAssets = _accounts
        .where((a) => a['type'] == 'Asset' && (a['category'] ?? '').toString().contains('Non-Current'))
        .toList();
    final currentAssets = _accounts
        .where((a) => a['type'] == 'Asset' && !(a['category'] ?? '').toString().contains('Non-Current'))
        .toList();
    final nonCurrentLiab = _accounts
        .where((a) => a['type'] == 'Liability' && (a['category'] ?? '').toString().contains('Non-Current'))
        .toList();
    final currentLiab = _accounts
        .where((a) => a['type'] == 'Liability' && !(a['category'] ?? '').toString().contains('Non-Current'))
        .toList();
    final equityAccounts = _accounts.where((a) => a['type'] == 'Equity').toList();

    double sumList(List<Map<String, dynamic>> list, String type) {
      double s = 0.0;
      for (final a in list) {
        s += _getAccountBalance(a['code'], type);
      }
      return s;
    }

    final totalNonCurrentAssets = sumList(nonCurrentAssets, 'Asset');
    final totalCurrentAssets = sumList(currentAssets, 'Asset');
    final totalAssets = totalNonCurrentAssets + totalCurrentAssets;

    final totalNonCurrentLiab = sumList(nonCurrentLiab, 'Liability');
    final totalCurrentLiab = sumList(currentLiab, 'Liability') + profitTax;
    final totalLiabilities = totalNonCurrentLiab + totalCurrentLiab;

    final baseEquity = sumList(equityAccounts, 'Equity');
    final totalEquity = baseEquity + netIncomeAfterTax;

    // Cash Flow Summary
    final cashBal = _getAccountBalance('1010', 'Asset') + _getAccountBalance('1020', 'Asset');

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // 1. STATEMENT OF COMPREHENSIVE INCOME
        Card(
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildThreeLineHeader('1. Statement of Comprehensive Income'),
                ...revAccounts.map((a) => _rowItem(a['name'], _getAccountBalance(a['code'], 'Revenue'))),
                _rowItem('Total Revenue (ጠቅላላ ገቢ)', totalRevenue, isBold: true),
                const Divider(),
                _rowItem('Less: Cost of Goods Sold (COGS)', totalCOGS),
                _rowItem('Gross Profit (ጠቅላላ ትርፍ)', grossProfit, isBold: true, color: Colors.teal.shade800),
                const Divider(),
                ...expAccounts.where((a) => !a['code'].toString().startsWith('5')).map(
                      (a) => _rowItem(a['name'], _getAccountBalance(a['code'], 'Expense')),
                    ),
                _rowItem('Total Operating Expenses', totalOpEx, isBold: true),
                const Divider(thickness: 1.5),
                _rowItem('Net Income Before Profit Tax', netIncomeBeforeTax, isBold: true),
                _rowItem('Less: Business Profit Tax (30%)', profitTax, color: Colors.red.shade700),
                const Divider(thickness: 2),
                _rowItem(
                  'Net Income After Profit Tax (የተጣራ ትርፍ)',
                  netIncomeAfterTax,
                  isBold: true,
                  color: netIncomeAfterTax >= 0 ? Colors.green.shade800 : Colors.red.shade800,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 2. STATEMENT OF FINANCIAL POSITION (IFRS ORDER)
        Card(
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildThreeLineHeader('2. Statement of Financial Position (Balance Sheet)'),
                const Text('ASSETS (ሀብቶች)', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.teal)),
                const Text('Non-Current Assets (ቋሚ ንብረቶች)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                ...nonCurrentAssets.map((a) => _rowItem(a['name'], _getAccountBalance(a['code'], 'Asset'))),
                _rowItem('Total Non-Current Assets', totalNonCurrentAssets, isBold: true),
                const SizedBox(height: 6),
                const Text('Current Assets (ተንቀሳቃሽ ሀብቶች)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                ...currentAssets.map((a) => _rowItem(a['name'], _getAccountBalance(a['code'], 'Asset'))),
                _rowItem('Total Current Assets', totalCurrentAssets, isBold: true),
                const Divider(thickness: 1.5),
                _rowItem('TOTAL ASSETS (ጠቅላላ ሀብት)', totalAssets, isBold: true, color: Colors.teal.shade900),
                const Divider(thickness: 2),

                const Text('LIABILITIES & EQUITY (ዕዳዎች እና ካፒታል)', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.teal)),
                const Text('Non-Current Liabilities (የረጅም ጊዜ ዕዳዎች)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                ...nonCurrentLiab.map((a) => _rowItem(a['name'], _getAccountBalance(a['code'], 'Liability'))),
                _rowItem('Total Non-Current Liabilities', totalNonCurrentLiab, isBold: true),
                const SizedBox(height: 6),
                const Text('Current Liabilities (የአጭር ጊዜ ዕዳዎች)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                ...currentLiab.map((a) => _rowItem(a['name'], _getAccountBalance(a['code'], 'Liability'))),
                _rowItem('Profit Tax Payable (30%)', profitTax),
                _rowItem('Total Current Liabilities', totalCurrentLiab, isBold: true),
                const SizedBox(height: 6),
                const Text('Equity / Capital (ካፒታል)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                ...equityAccounts.map((a) => _rowItem(a['name'], _getAccountBalance(a['code'], 'Equity'))),
                _rowItem('Current Period Net Income (After Tax)', netIncomeAfterTax),
                _rowItem('Total Equity', totalEquity, isBold: true),
                const Divider(thickness: 1.5),
                                _rowItem('TOTAL LIABILITIES & EQUITY', totalLiabilities + totalEquity,
                    isBold: true, color: Colors.teal.shade900),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 3. STATEMENT OF CHANGES IN EQUITY
        Card(
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildThreeLineHeader('3. Statement of Changes in Equity'),
                _rowItem('Beginning / Paid-in Capital', baseEquity),
                _rowItem('Add: Net Income After Profit Tax', netIncomeAfterTax),
                const Divider(thickness: 1.5),
                _rowItem('Ending Total Equity (የመዝጊያ ካፒታል)', totalEquity, isBold: true),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 4. STATEMENT OF CASH FLOWS
        Card(
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildThreeLineHeader('4. Statement of Cash Flows'),
                _rowItem('Net Operating Cash Flow (Net Income + Non-Cash)', netIncomeAfterTax),
                const Divider(thickness: 1.5),
                _rowItem('Ending Cash & Bank Balance (1010 + 1020)', cashBal,
                    isBold: true, color: Colors.teal.shade900),
              ],
            ),
          ),
        ),
      ],
    );
  }
    // ===========================================================================
  // TAB 2: VAT AUDIT REPORT (የተ.እ.ታ ኦዲት ሪፖርት)
  // ===========================================================================
  Widget _buildVatAuditTab() {
    final salesTxns = _filteredTransactions.where((t) => t['type'] == 'Sale').toList();
    final purchaseTxns = _filteredTransactions.where((t) => t['type'] == 'Purchase').toList();

    double standardSales = 0.0;
    double zeroRatedSales = 0.0;
    double exemptSales = 0.0;
    double outputVat = 0.0;

    for (final s in salesTxns) {
      final sub = (s['subtotal'] ?? 0).toDouble();
      final vat = (s['vat_amount'] ?? 0).toDouble();
      final vType = (s['vat_type'] ?? '15% Standard').toString();
      if (vType.contains('15%')) {
        standardSales += sub;
        outputVat += vat;
      } else if (vType.contains('0%')) {
        zeroRatedSales += sub;
      } else {
        exemptSales += sub;
      }
    }

    double taxablePurchases = 0.0;
    double inputVat = 0.0;
    for (final p in purchaseTxns) {
      final sub = (p['subtotal'] ?? 0).toDouble();
      final vat = (p['vat_amount'] ?? 0).toDouble();
      if (vat > 0) {
        taxablePurchases += sub;
        inputVat += vat;
      }
    }

    final netVatPayable = outputVat - inputVat;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildThreeLineHeader('VAT Audit Report (የተ.እ.ታ ኦዲት ሪፖርት)'),
                const Text('A. OUTPUT VAT (ከሽያጭ የተሰበሰበ ተ.እ.ታ)',
                    style: TextStyle(fontWeight: FontWeight.bold, color: Colors.teal)),
                _rowItem('Taxable Sales (15% Standard Rated)', standardSales),
                _rowItem('Zero-Rated Sales / Export (0%)', zeroRatedSales),
                _rowItem('VAT Exempt Sales (ከተ.እ.ታ ነፃ ሽያጭ)', exemptSales),
                _rowItem('Total Output VAT (15%)', outputVat, isBold: true),
                const Divider(thickness: 1.5),
                const Text('B. INPUT VAT (በግዥ የተከፈለ ተ.እ.ታ)',
                    style: TextStyle(fontWeight: FontWeight.bold, color: Colors.teal)),
                _rowItem('Taxable Local Purchases & Imports', taxablePurchases),
                _rowItem('Total Input VAT Claimable', inputVat, isBold: true),
                const Divider(thickness: 2),
                _rowItem(
                  netVatPayable >= 0
                      ? 'NET VAT PAYABLE (የሚከፈል የተጣራ ተ.እ.ታ)'
                      : 'NET VAT CREDIT / REFUNDABLE (ተመላሽ ተ.እ.ታ)',
                  netVatPayable.abs(),
                  isBold: true,
                  color: netVatPayable >= 0 ? Colors.red.shade800 : Colors.green.shade800,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text('ዝርዝር የ VAT ግብይቶች (VAT Audit Transaction Log)',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 6),
        if (_filteredTransactions.isEmpty)
          const Card(
              child: Padding(
                  padding: EdgeInsets.all(16), child: Text('በተመረጠው ጊዜ ምንም ግብይት የለም')))
        else
          ..._filteredTransactions.map((t) {
            final isSale = t['type'] == 'Sale';
            return Card(
              margin: const EdgeInsets.symmetric(vertical: 4),
              child: ListTile(
                leading: Icon(
                  isSale ? Icons.arrow_upward : Icons.arrow_downward,
                  color: isSale ? Colors.green : Colors.orange,
                ),
                title: Text('${t['party_name'] ?? '-'} (${t['invoice_no'] ?? '-'})'),
                subtitle: Text(
                    'ቀን: ${t['date']} | ${t['vat_type']} | መሰረታዊ: ${_fmt.format((t['subtotal'] ?? 0).toDouble())}'),
                trailing: Text(
                  'VAT: ${_fmt.format((t['vat_amount'] ?? 0).toDouble())}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            );
          }),
      ],
    );
  }
    // ===========================================================================
  // TAB 3: GENERAL AUDIT REPORT (Trial Balance, WHT 3%/30%, Payroll & Fixed Assets)
  // ===========================================================================
  Widget _buildGeneralAuditTab() {
    // 1. Trial Balance Totals
    double totalTrialDebit = 0.0;
    double totalTrialCredit = 0.0;
    final List<Map<String, dynamic>> trialRows = [];

    for (final acc in _accounts) {
      double dr = 0.0;
      double cr = 0.0;
      for (final j in _filteredJournals) {
        if (j['account_code'] == acc['code']) {
          dr += (j['debit'] ?? 0).toDouble();
          cr += (j['credit'] ?? 0).toDouble();
        }
      }
      if (dr > 0 || cr > 0) {
        final net = dr - cr;
        final netDr = net > 0 ? net : 0.0;
        final netCr = net < 0 ? net.abs() : 0.0;
        totalTrialDebit += netDr;
        totalTrialCredit += netCr;
        trialRows.add({
          'code': acc['code'],
          'name': acc['name'],
          'debit': netDr,
          'credit': netCr,
        });
      }
    }

    // 2. WHT 3% & 30% Totals
    double whtPayable3 = 0.0;
    double whtPayable30 = 0.0;
    double whtReceivable = 0.0;

    for (final t in _filteredTransactions) {
      final wht = (t['wht_amount'] ?? 0).toDouble();
      final rate = (t['wht_rate'] ?? 0).toDouble();
      if (wht > 0) {
        if (t['type'] == 'Purchase') {
          if (rate >= 30.0) {
            whtPayable30 += wht;
          } else {
            whtPayable3 += wht;
          }
        } else if (t['type'] == 'Sale') {
          whtReceivable += wht;
        }
      }
    }

    // 3. Payroll Register Totals (Amended Proclamation 1395/2025 - 2,000 ETB Exempt)
    double totalGrossPay = 0.0;
    double totalIncomeTax = 0.0;
    double totalEmpPension = 0.0;
    double totalErPension = 0.0;
    double totalNetPay = 0.0;

    for (final p in _filteredPayrolls) {
      totalGrossPay += (p['gross_pay'] ?? 0).toDouble();
      totalIncomeTax += (p['income_tax'] ?? 0).toDouble();
      totalEmpPension += (p['employee_pension'] ?? 0).toDouble();
      totalErPension += (p['employer_pension'] ?? 0).toDouble();
      totalNetPay += (p['net_pay'] ?? 0).toDouble();
    }

    // 4. Fixed Assets Monthly & Annual Depreciation Totals
    double totalAssetCost = 0.0;
    double totalAccumDep = 0.0;
    double totalMonthlyDep = 0.0;
    double totalAnnualDep = 0.0;

    for (final a in _fixedAssets) {
      final cost = (a['cost'] ?? 0).toDouble();
      final rate = (a['depreciation_rate'] ?? 0).toDouble();
      final accum = (a['accumulated_depreciation'] ?? 0).toDouble();
      final annual = cost * (rate / 100.0);
      final monthly = annual / 12.0;

      totalAssetCost += cost;
      totalAccumDep += accum;
      totalAnnualDep += annual;
      totalMonthlyDep += monthly;
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // A. TRIAL BALANCE AUDIT
        Card(
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildThreeLineHeader('General Audit Report — 1. Trial Balance'),
                if (trialRows.isEmpty)
                  const Text('በተመረጠው ጊዜ ምንም የሂሳብ እንቅስቃሴ የለም')
                else
                  ...trialRows.map((r) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Expanded(
                                flex: 3,
                                child: Text('${r['code']} - ${r['name']}',
                                    style: const TextStyle(fontSize: 12))),
                            Expanded(
                                flex: 2,
                                child: Text(
                                    r['debit'] > 0 ? 'Dr: ${_fmt.format(r['debit'])}' : '-',
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(fontSize: 12))),
                            Expanded(
                                flex: 2,
                                child: Text(
                                    r['credit'] > 0 ? 'Cr: ${_fmt.format(r['credit'])}' : '-',
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(fontSize: 12))),
                          ],
                        ),
                      )),
                const Divider(thickness: 1.5),
                _rowItem('Total Trial Balance Debit (Dr)', totalTrialDebit, isBold: true),
                _rowItem('Total Trial Balance Credit (Cr)', totalTrialCredit, isBold: true),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

                // B. WITHHOLDING TAX (WHT 3% & 30%) AUDIT SCHEDULE
        Card(
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildThreeLineHeader('General Audit Report — 2. Withholding Tax (3% & 30%)'),
                _rowItem('3% WHT Deducted from Vendors (Payable)', whtPayable3),
                _rowItem('30% WHT Deducted (No TIN/License - Payable)', whtPayable30,
                    color: Colors.red.shade700),
                _rowItem('Total WHT Payable to Tax Authority', whtPayable3 + whtPayable30,
                    isBold: true),
                const Divider(),
                _rowItem('3% WHT Withheld by Customers (Receivable)', whtReceivable,
                    isBold: true, color: Colors.teal.shade800),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // C. PAYROLL REGISTER AUDIT SUMMARY (AMENDED 2,000 ETB EXEMPT)
        Card(
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildThreeLineHeader('General Audit Report — 3. Payroll Register Sheet'),
                _rowItem('Total Gross Pay (ጠቅላላ ደመወዝ)', totalGrossPay, isBold: true),
                _rowItem('Employee Income Tax (PAYE - 2,000+ Bracket)', totalIncomeTax,
                    color: Colors.red.shade700),
                _rowItem('Employee Pension (7%)', totalEmpPension),
                _rowItem('Employer Pension (11%)', totalErPension),
                _rowItem('Total Pension Payable (18%)', totalEmpPension + totalErPension,
                    isBold: true),
                const Divider(thickness: 1.5),
                _rowItem('Total Net Pay Paid to Employees', totalNetPay,
                    isBold: true, color: Colors.green.shade800),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // D. FIXED ASSETS DEPRECIATION SCHEDULE (MONTHLY & ANNUAL: 25%, 20%, 15%, 10%, 5%, 0%)
        Card(
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildThreeLineHeader(
                    'General Audit Report — 4. Fixed Assets Depreciation Schedule'),
                if (_fixedAssets.isEmpty)
                  const Text('ምንም የተመዘገበ ቋሚ ንብረት የለም')
                else
                  ..._fixedAssets.map((a) {
                    final cost = (a['cost'] ?? 0).toDouble();
                    final rate = (a['depreciation_rate'] ?? 0).toDouble();
                    final accum = (a['accumulated_depreciation'] ?? 0).toDouble();
                    final nbv = (cost - accum).clamp(0.0, double.infinity);
                    final annual = cost * (rate / 100.0);
                    final monthly = annual / 12.0;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        border: Border.all(color: Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${a['asset_name']} — መጣኔ: ${rate.toStringAsFixed(0)}%',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            'Cost: ${_fmt.format(cost)} | Accum. Dep: ${_fmt.format(accum)} | NBV: ${_fmt.format(nbv)}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          Text(
                            'Monthly Dep: ${_fmt.format(monthly)}  |  Annual Dep: ${_fmt.format(annual)}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.teal.shade800,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                const Divider(thickness: 1.5),
                _rowItem('Total Fixed Assets Cost', totalAssetCost, isBold: true),
                _rowItem('Total Accumulated Depreciation', totalAccumDep),
                _rowItem('Total Monthly Depreciation (ወርሃዊ)', totalMonthlyDep,
                    isBold: true, color: Colors.teal.shade800),
                _rowItem('Total Annual Depreciation (ዓመታዊ)', totalAnnualDep,
                    isBold: true, color: Colors.amber.shade900),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _rowItem(String label, double amount, {bool isBold = false, Color? color}) {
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
                color: color ?? Colors.black87,
                fontSize: 13,
              ),
            ),
          ),
          Text(
            'ETB ${_fmt.format(amount)}',
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
              color: color ?? Colors.black87,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
