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

  Map<String, dynamic> _data = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadReportData();
  }

  Future<void> _loadReportData() async {
    setState(() => _isLoading = true);
    String startDate = _periodType == 'Monthly'
        ? '$_selectedYear-${_selectedMonth.toString().padLeft(2, '0')}-01'
        : _periodType == 'Annual'
            ? '$_selectedYear-01-01'
            : '$_startYear-01-01';
    String endDate = _periodType == 'Monthly'
        ? '$_selectedYear-${_selectedMonth.toString().padLeft(2, '0')}-31'
        : _periodType == 'Annual'
            ? '$_selectedYear-12-31'
            : '$_endYear-12-31';

    final db = await _dbHelper.database;
    double taxSales = 0, zeroSales = 0, exemptSales = 0, outVat = 0, whtRec = 0, noteRec = 0;
    double purchases = 0, opExp = 0, exemptPurch = 0, inVat = 0, whtPay = 0, longLoan = 0;
    double grossSal = 0, empPension = 0, payTax = 0, penPay = 0;
    double assetCost = 0, deprec = 0, cap = 0;

    try {
      final txs = await db.query(
        'transactions',
        where: 'tx_date >= ? AND tx_date <= ?',
        whereArgs: [startDate, endDate],
      );
      for (var t in txs) {
        String type = (t['tx_type'] as String?) ?? '';
        double amt = (t['taxable_amount'] as num?)?.toDouble() ?? 0.0;
        String vt = (t['vat_type'] as String?) ?? '15%';
        double v = (t['vat_amount'] as num?)?.toDouble() ?? 0.0;
        double w = (t['wht_amount'] as num?)?.toDouble() ?? 0.0;
        String pm = (t['payment_method'] as String?) ?? '';
        String cat = (t['supply_category'] as String?) ?? '';

        if (type == 'SALE') {
          if (vt.contains('15')) { taxSales += amt; outVat += v; }
          else if (vt.contains('0')) { zeroSales += amt; }
          else { exemptSales += amt; }
          whtRec += w;
          if (pm.toLowerCase().contains('credit') || pm.toLowerCase().contains('note')) {
            noteRec += (amt + v - w);
          }
        } else if (type == 'PURCHASE') {
          if (cat == 'Operating Expense') { opExp += amt; }
          else { purchases += amt; }
          if (!vt.contains('15')) { exemptPurch += amt; }
          inVat += v;
          whtPay += w;
        }
      }
    } catch (_) {}

    try {
      final pays = await db.query(
        'payroll_runs',
        where: 'pay_date >= ? AND pay_date <= ?',
        whereArgs: [startDate, endDate],
      );
      for (var pay in pays) {
        grossSal += (pay['gross_pay'] as num?)?.toDouble() ?? 0.0;
        empPension += (pay['employer_pension_11'] as num?)?.toDouble() ?? 0.0;
        payTax += (pay['income_tax'] as num?)?.toDouble() ?? 0.0;
        penPay += ((pay['employee_pension_7'] as num?)?.toDouble() ?? 0.0) +
            ((pay['employer_pension_11'] as num?)?.toDouble() ?? 0.0);
      }
    } catch (_) {}

    try {
      final assets = await db.query('fixed_assets');
      double frac = _periodType == 'Monthly'
          ? (1 / 12)
          : (_periodType == 'Multi-Year' ? (_endYear - _startYear + 1).clamp(1, 20).toDouble() : 1.0);
      for (var a in assets) {
        double c = (a['cost'] as num?)?.toDouble() ?? 0.0;
        double r = ((a['rate_percent'] as num?)?.toDouble() ?? 20.0) / 100.0;
        assetCost += c;
        deprec += (c * r * frac);
      }
    } catch (_) {}

    try {
      final comp = await db.query('company', limit: 1);
      if (comp.isNotEmpty) {
        cap = (comp.first['capital'] as num?)?.toDouble() ?? 0.0;
      }
    } catch (_) {}

    double rev = taxSales + zeroSales + exemptSales;
    double totPurch = purchases + opExp;
    double netVat = outVat - inVat;
    double vatPayable = netVat > 0 ? netVat : 0.0;
    double vatCredit = netVat < 0 ? netVat.abs() : 0.0;

    double grossProf = rev - purchases;
    double netProf = grossProf - (opExp + grossSal + empPension + deprec);
    double netAssets = (assetCost - deprec).clamp(0.0, double.infinity);
    double cash = (cap + rev - purchases - opExp - noteRec).clamp(0.0, double.infinity);
    double currAssets = cash + noteRec + whtRec + vatCredit;
    double currLiab = vatPayable + whtPay + payTax + penPay;

    setState(() {
      _data = {
        'taxSales': taxSales, 'zeroSales': zeroSales, 'exemptSales': exemptSales, 'rev': rev,
        'outVat': outVat, 'totPurch': totPurch, 'exemptPurch': exemptPurch, 'inVat': inVat,
        'vatPayable': vatPayable, 'vatCredit': vatCredit, 'whtRec': whtRec, 'whtPay': whtPay,
        'purchases': purchases, 'grossProf': grossProf, 'opExp': opExp, 'grossSal': grossSal,
        'empPension': empPension, 'deprec': deprec, 'netProf': netProf, 'netAssets': netAssets,
        'cash': cash, 'noteRec': noteRec, 'currAssets': currAssets, 'totAssets': netAssets + currAssets,
        'longLoan': longLoan, 'payTax': payTax, 'penPay': penPay,
        'currLiab': currLiab, 'cap': cap, 'totEq': cap + netProf,
      };
      _isLoading = false;
    });
  }
    @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('የታክስ ኦዲት፣ VAT እና IFRS ሪፖርቶች'), backgroundColor: Colors.purple.shade800, foregroundColor: Colors.white),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(10.0),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: ['Monthly', 'Annual', 'Multi-Year'].map((p) => ChoiceChip(
                    label: Text(p),
                    selected: _periodType == p,
                    onSelected: (s) { if (s) { setState(() => _periodType = p); _loadReportData(); } },
                  )).toList(),
                ),
                if (_periodType == 'Monthly') Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  DropdownButton<int>(value: _selectedMonth, items: List.generate(12, (i) => i + 1).map((m) => DropdownMenuItem(value: m, child: Text('ወር $m'))).toList(), onChanged: (v) { if (v != null) { setState(() => _selectedMonth = v); _loadReportData(); } }),
                  const SizedBox(width: 16),
                  DropdownButton<int>(value: _selectedYear, items: List.generate(10, (i) => DateTime.now().year - 5 + i).map((y) => DropdownMenuItem(value: y, child: Text('$y'))).toList(), onChanged: (v) { if (v != null) { setState(() => _selectedYear = v); _loadReportData(); } }),
                ]) else if (_periodType == 'Annual') DropdownButton<int>(
                  value: _selectedYear, items: List.generate(10, (i) => DateTime.now().year - 5 + i).map((y) => DropdownMenuItem(value: y, child: Text('ዓመት $y'))).toList(), onChanged: (v) { if (v != null) { setState(() => _selectedYear = v); _loadReportData(); } },
                ) else Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  DropdownButton<int>(value: _startYear, items: List.generate(10, (i) => DateTime.now().year - 5 + i).map((y) => DropdownMenuItem(value: y, child: Text('ከ $y'))).toList(), onChanged: (v) { if (v != null) { setState(() => _startYear = v); _loadReportData(); } }),
                  const SizedBox(width: 16),
                  DropdownButton<int>(value: _endYear, items: List.generate(10, (i) => DateTime.now().year - 5 + i).map((y) => DropdownMenuItem(value: y, child: Text('እስከ $y'))).toList(), onChanged: (v) { if (v != null) { setState(() => _endYear = v); _loadReportData(); } }),
                ]),
              ],
            ),
          ),
          Expanded(
            child: _isLoading ? const Center(child: CircularProgressIndicator()) : ListView(
              padding: const EdgeInsets.all(12.0),
              children: [
                _card('1. MoR VAT Declaration Form (Line 10 - 110)', Colors.teal.shade50, [
                  const Text('Section A: Output VAT (ሽያጭ)', style: TextStyle(fontWeight: FontWeight.bold)),
                  _r('Line 10: 15% Taxable Supplies', _data['taxSales']),
                  _r('Line 15: Output VAT (15%)', _data['outVat'], b: true),
                  _r('Line 20: 0% Zero-Rated Supplies', _data['zeroSales']),
                  _r('Line 25: Exempt Supplies (ከVAT ነፃ)', _data['exemptSales']),
                  _r('Line 30: Total Sales / Supplies', _data['rev'], b: true),
                  const Divider(),
                  const Text('Section B: Input VAT (ግዢ እና ወጪ)', style: TextStyle(fontWeight: FontWeight.bold)),
                  _r('Line 40: Total Purchases & Expenses', _data['totPurch']),
                  _r('Line 65: Non-Taxable / Exempt Purchases', _data['exemptPurch']),
                  _r('Line 95: Total Deductible Input VAT', _data['inVat'], b: true),
                  const Divider(),
                  const Text('Section C: Net VAT Settlement', style: TextStyle(fontWeight: FontWeight.bold)),
                  _r('Line 100: Net VAT Payable (ተከፋይ VAT)', _data['vatPayable'], b: true),
                  _r('Line 105: VAT Credit Carried Forward', _data['vatCredit'], b: true),
                ]),
                const SizedBox(height: 10),
                _card('2. Withholding Tax (3% / 30% WHT) Audit', Colors.indigo.shade50, [
                  _r('WHT Receivable (የተቀነሰብን 3%)', _data['whtRec']),
                  _r('WHT Payable (የቀነስነው 3% / 30%)', _data['whtPay'], b: true),
                ]),
                const SizedBox(height: 10),
                _card('3. IFRS የትርፍ እና ኪሳራ መግለጫ (Income Statement)', Colors.blue.shade50, [
                  _r('Total Revenue', _data['rev'], b: true),
                  _r('Purchases / COGS', -(_data['purchases'] ?? 0.0)),
                  _r('Gross Profit', _data['grossProf'], b: true),
                  const Divider(),
                  _r('Operating Expenses', -(_data['opExp'] ?? 0.0)),
                  _r('Gross Salary', -(_data['grossSal'] ?? 0.0)),
                  _r('Employer Pension (11%)', -(_data['empPension'] ?? 0.0)),
                  _r('Depreciation', -(_data['deprec'] ?? 0.0)),
                  const Divider(),
                  _r('Net Profit / Loss', _data['netProf'], b: true),
                ]),
                const SizedBox(height: 10),
                _card('4. IFRS የሀብት እና ዕዳ መግለጫ (Financial Position)', Colors.orange.shade50, [
                  const Text('Non-Current Assets', style: TextStyle(fontWeight: FontWeight.bold)),
                  _r('Net Fixed Assets', _data['netAssets']),
                  const Divider(),
                  const Text('Current Assets', style: TextStyle(fontWeight: FontWeight.bold)),
                  _r('Cash & Bank', _data['cash']),
                  _r('Note / Accounts Receivable', _data['noteRec']),
                  _r('WHT & VAT Receivable', (_data['whtRec'] ?? 0.0) + (_data['vatCredit'] ?? 0.0)),
                  _r('Total Assets', _data['totAssets'], b: true),
                  const Divider(),
                  const Text('Non-Current Liabilities', style: TextStyle(fontWeight: FontWeight.bold)),
                  _r('Long-Term Loan', _data['longLoan']),
                  const Divider(),
                  const Text('Current Liabilities', style: TextStyle(fontWeight: FontWeight.bold)),
                  _r('VAT Payable', _data['vatPayable']),
                  _r('WHT Payable', _data['whtPay']),
                  _r('Payroll Tax Payable', _data['payTax']),
                  _r('Pension Payable (18%)', _data['penPay']),
                  const Divider(),
                  const Text('Equity / Capital', style: TextStyle(fontWeight: FontWeight.bold)),
                  _r('Initial Capital', _data['cap']),
                  _r('Retained Earnings', _data['netProf']),
                  _r('Total Equity', _data['totEq'], b: true),
                ]),
                const SizedBox(height: 10),
                _card('5. IFRS የጥሬ ገንዘብ እና የካፒታል ለውጥ', Colors.green.shade50, [
                  _r('Opening Capital', _data['cap']),
                  _r('Net Profit', _data['netProf']),
                  _r('Closing Equity', _data['totEq'], b: true),
                  const Divider(),
                  _r('Ending Cash & Bank', _data['cash'], b: true),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(String title, Color c, List<Widget> rows) => Card(
    color: c,
    child: Padding(padding: const EdgeInsets.all(12.0), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
      const SizedBox(height: 6),
      ...rows,
    ])),
  );

  Widget _r(String l, dynamic v, {bool b = false}) {
    double amt = (v as num?)?.toDouble() ?? 0.0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Expanded(child: Text(l, style: TextStyle(fontWeight: b ? FontWeight.bold : FontWeight.normal))),
        Text('${amt.toStringAsFixed(2)} ETB', style: TextStyle(fontWeight: b ? FontWeight.bold : FontWeight.normal)),
      ]),
    );
  }
}
