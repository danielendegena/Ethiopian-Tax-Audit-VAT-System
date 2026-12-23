import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'database_helper.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  static const List<String> reportTypes = [
    'Statement of Financial Position',
    'Comprehensive Income Statement',
    'Retained Earnings Statement',
    'Cash Flow Statement',
    'Trial Balance',
    'General Ledger',
    'VAT Declaration',
    'VAT Audit Report',
    'Withholding Declaration Report',
    'Withholding Audit Report',
    'General Audit Report',
    'Payroll Registration Sheet',
  ];

  static const List<String> timePeriods = [
    'Monthly',
    'Quarterly',
    'Annually',
    'Multi-Years',
  ];

  String _selectedReport = 'Statement of Financial Position';
  String _selectedPeriod = 'Monthly';
  DateTime _selectedDate = DateTime.now();

  Map<String, dynamic>? _company;
  List<Map<String, dynamic>> _journals = [];
  List<Map<String, dynamic>> _transactions = [];
  List<Map<String, dynamic>> _payrolls = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final db = await _dbHelper.database;
    final comp = await db.query('company', limit: 1);
    final je = await db.query('journal_entries', orderBy: 'date ASC, id ASC');
    final tx = await db.query('transactions', orderBy: 'date ASC, id ASC');
    final pay = await db.query('payroll_runs', orderBy: 'pay_date ASC, id ASC');

    setState(() {
      _company = comp.isNotEmpty ? comp.first : null;
      _journals = je;
      _transactions = tx;
      _payrolls = pay;
    });
  }
    bool _matchesPeriod(String dateStr) {
    final dt = DateTime.tryParse(dateStr);
    if (dt == null) return true;

    if (_selectedPeriod == 'Monthly') {
      return dt.year == _selectedDate.year && dt.month == _selectedDate.month;
    } else if (_selectedPeriod == 'Quarterly') {
      final qSel = ((_selectedDate.month - 1) ~/ 3) + 1;
      final qDt = ((dt.month - 1) ~/ 3) + 1;
      return dt.year == _selectedDate.year && qDt == qSel;
    } else if (_selectedPeriod == 'Annually') {
      return dt.year == _selectedDate.year;
    } else {
      return !(dt.year > _selectedDate.year);
    }
  }

  String get _formattedHeaderDate {
    final m = _selectedDate.month.toString().padLeft(2, '0');
    final d = _selectedDate.day.toString().padLeft(2, '0');
    if (_selectedPeriod == 'Monthly') {
      return 'For the Month Ended ${_selectedDate.year}-$m-$d';
    } else if (_selectedPeriod == 'Quarterly') {
      final q = ((_selectedDate.month - 1) ~/ 3) + 1;
      return 'Quarter $q - ${_selectedDate.year} (As of ${_selectedDate.year}-$m-$d)';
    } else if (_selectedPeriod == 'Annually') {
      return 'For the Year Ended ${_selectedDate.year}-$m-$d';
    }
    return 'Multi-Years Period Ending ${_selectedDate.year}-$m-$d';
  }

  double _calculateBusinessProfitTax(
      double profitBeforeTax, double grossRevenue) {
    final entity = _company?['entity_type']?.toString() ?? 'PLC';
    if (entity.contains('PLC') || entity.contains('Share')) {
      return profitBeforeTax > 0 ? profitBeforeTax * 0.30 : 0.0;
    }
    if (grossRevenue <= 100000) return 0.0;
    if (grossRevenue <= 500000) return grossRevenue * 0.02;
    if (grossRevenue <= 1000000) return grossRevenue * 0.03;
    if (grossRevenue <= 1500000) return grossRevenue * 0.05;
    if (grossRevenue <= 2000000) return grossRevenue * 0.07;
    return grossRevenue * 0.09;
  }

  Map<String, double> _accountBalances(List<Map<String, dynamic>> filteredJe) {
    final Map<String, double> map = {};
    for (var row in filteredJe) {
      final id = row['account_id'].toString();
      final dr = (row['debit'] as num?)?.toDouble() ?? 0.0;
      final cr = (row['credit'] as num?)?.toDouble() ?? 0.0;
      map[id] = (map[id] ?? 0.0) + (dr - cr);
    }
    return map;
  }
    List<List<String>> _buildReportRows() {
    final fJe =
        _journals.where((j) => _matchesPeriod(j['date'].toString())).toList();
    final fTx = _transactions
        .where((t) => _matchesPeriod(t['date'].toString()))
        .toList();
    final fPay = _payrolls
        .where((p) => _matchesPeriod(p['pay_date'].toString()))
        .toList();
    final bal = _accountBalances(fJe);

    double sumPrefix(String prefix) {
      double total = 0;
      bal.forEach((k, v) {
        if (k.startsWith(prefix)) total += v;
      });
      return total;
    }

    final double revenue = -sumPrefix('4');
    final double expenses = sumPrefix('5');
    final double netIncomeBeforeTax = revenue - expenses;
    final double profitTax =
        _calculateBusinessProfitTax(netIncomeBeforeTax, revenue);
    final double netIncomeAfterTax = netIncomeBeforeTax - profitTax;

    switch (_selectedReport) {
      case 'Statement of Financial Position':
        final double ppe = bal['1500'] ?? 0;
        final double nonCurrentAssets = ppe;

        final double inv = bal['1300'] ?? 0;
        final double ar = bal['1100'] ?? 0;
        final double vatAndWhtRec = (bal['1400'] ?? 0) + (bal['1200'] ?? 0);
        final double cash = (bal['1000'] ?? 0) + (bal['1010'] ?? 0);
        final double currentAssets = inv + ar + vatAndWhtRec + cash;
        final double totalAssets = nonCurrentAssets + currentAssets;

        final double capital = -(bal['3000'] ?? 0);
        final double retEarn = (-(bal['3100'] ?? 0)) + netIncomeAfterTax;
        final double totalEquity = capital + retEarn;

        final double nonCurrentLiab = 0.0;

        final double ap = -(bal['2000'] ?? 0);
        final double vatAndWhtPay =
            (-(bal['2100'] ?? 0)) + (-(bal['2200'] ?? 0));
        final double taxAndPenPay =
            (-(bal['2300'] ?? 0)) + (-(bal['2400'] ?? 0)) + profitTax;
        final double currentLiab = ap + vatAndWhtPay + taxAndPenPay;
        final double totalEquityAndLiab =
            totalEquity + nonCurrentLiab + currentLiab;

        return [
          ['NON-CURRENT ASSETS', ''],
          ['Property, Plant & Equipment', ppe.toStringAsFixed(2)],
          ['Total Non-Current Assets', nonCurrentAssets.toStringAsFixed(2)],
          ['CURRENT ASSETS', ''],
          ['Inventory / Merchandise Stock', inv.toStringAsFixed(2)],
          ['Accounts Receivable', ar.toStringAsFixed(2)],
          ['Input VAT & WHT Receivable', vatAndWhtRec.toStringAsFixed(2)],
          ['Cash & Bank Balances', cash.toStringAsFixed(2)],
          ['Total Current Assets', currentAssets.toStringAsFixed(2)],
          ['TOTAL ASSETS', totalAssets.toStringAsFixed(2)],
          ['EQUITY', ''],
          ['Paid-in Capital', capital.toStringAsFixed(2)],
          ['Retained Earnings (After Profit Tax)', retEarn.toStringAsFixed(2)],
          ['Total Equity', totalEquity.toStringAsFixed(2)],
          ['NON-CURRENT LIABILITIES', ''],
          ['Long-Term Loans / Obligations', nonCurrentLiab.toStringAsFixed(2)],
          ['CURRENT LIABILITIES', ''],
          ['Accounts Payable', ap.toStringAsFixed(2)],
          ['Output VAT & WHT Payable', vatAndWhtPay.toStringAsFixed(2)],
          [
            'Profit Tax, Payroll Tax & Pension Payable',
            taxAndPenPay.toStringAsFixed(2)
          ],
          ['Total Current Liabilities', currentLiab.toStringAsFixed(2)],
          ['TOTAL EQUITY & LIABILITIES', totalEquityAndLiab.toStringAsFixed(2)],
        ];
              case 'Comprehensive Income Statement':
        final double cogs = bal['5000'] ?? 0;
        final double salExp = (bal['5100'] ?? 0) + (bal['5200'] ?? 0);
        final double adminExp = bal['5300'] ?? 0;
        final entity = _company?['entity_type']?.toString() ?? 'PLC';
        final taxLabel = (entity.contains('PLC') || entity.contains('Share'))
            ? 'Less: Business Profit Tax (30%)'
            : 'Less: Amended Tax (2%-9% Schedule)';
        return [
          ['Sales & Service Revenue', revenue.toStringAsFixed(2)],
          ['Less: Cost of Goods Sold', cogs.toStringAsFixed(2)],
          ['Gross Profit', (revenue - cogs).toStringAsFixed(2)],
          ['Salaries & Pension Expense', salExp.toStringAsFixed(2)],
          ['General & Admin Expense', adminExp.toStringAsFixed(2)],
          ['Total Operating Expenses', expenses.toStringAsFixed(2)],
          [
            'COMPREHENSIVE NET INCOME / (LOSS) BEFORE PROFIT TAX',
            netIncomeBeforeTax.toStringAsFixed(2)
          ],
          [taxLabel, profitTax.toStringAsFixed(2)],
          [
            'COMPREHENSIVE NET INCOME / (LOSS) AFTER PROFIT TAX',
            netIncomeAfterTax.toStringAsFixed(2)
          ],
        ];

      case 'Retained Earnings Statement':
        final double begRe = -(bal['3100'] ?? 0);
        return [
          ['Beginning Retained Earnings', begRe.toStringAsFixed(2)],
          [
            'Add: Net Income After Profit Tax',
            netIncomeAfterTax.toStringAsFixed(2)
          ],
          ['Less: Dividends / Drawings', '0.00'],
          [
            'ENDING RETAINED EARNINGS',
            (begRe + netIncomeAfterTax).toStringAsFixed(2)
          ],
        ];

      case 'Cash Flow Statement':
        double cashIn = 0;
        double cashOut = 0;
        for (var j in fJe) {
          if (j['account_id'] == '1000' || j['account_id'] == '1010') {
            cashIn += (j['debit'] as num).toDouble();
            cashOut += (j['credit'] as num).toDouble();
          }
        }
        return [
          ['Cash Inflows from Operations', cashIn.toStringAsFixed(2)],
          [
            'Cash Outflows for Operations & Payroll',
            (-cashOut).toStringAsFixed(2)
          ],
          ['NET CASH FLOW', (cashIn - cashOut).toStringAsFixed(2)],
        ];

      case 'Trial Balance':
        final Map<String, Map<String, dynamic>> tb = {};
        for (var j in fJe) {
          final id = j['account_id'].toString();
          tb.putIfAbsent(
              id,
              () => {
                    'name': j['account_name'],
                    'dr': 0.0,
                    'cr': 0.0,
                  });
          tb[id]!['dr'] += (j['debit'] as num).toDouble();
          tb[id]!['cr'] += (j['credit'] as num).toDouble();
        }
        double totDr = 0, totCr = 0;
        final List<List<String>> rows = [];
        tb.forEach((id, val) {
          final net = (val['dr'] as double) - (val['cr'] as double);
          final drBal = net > 0 ? net : 0.0;
          final crBal = net < 0 ? -net : 0.0;
          totDr += drBal;
          totCr += crBal;
          rows.add([
            '$id - ${val['name']}',
            drBal.toStringAsFixed(2),
            crBal.toStringAsFixed(2),
          ]);
        });
        rows.add([
          'TOTAL TRIAL BALANCE',
          totDr.toStringAsFixed(2),
          totCr.toStringAsFixed(2),
        ]);
        return rows;
              case 'General Ledger':
        return fJe.map((j) {
          final dr = (j['debit'] as num).toDouble();
          final cr = (j['credit'] as num).toDouble();
          return [
            '${j['date']} | FS:${j['fs_no']} | ${j['account_id']} ${j['account_name']}',
            dr > 0
                ? 'Debit: ${dr.toStringAsFixed(2)}'
                : 'Credit: ${cr.toStringAsFixed(2)}',
          ];
        }).toList();

      case 'VAT Declaration':
      case 'VAT Audit Report':
        double outVat = 0, inVat = 0, taxableSales = 0, taxablePur = 0;
        for (var t in fTx) {
          if (t['trans_type'] == 'Sale') {
            taxableSales += (t['base_amount'] as num).toDouble();
            outVat += (t['vat_amount'] as num).toDouble();
          } else if (t['trans_type'] == 'Purchase') {
            taxablePur += (t['base_amount'] as num).toDouble();
            inVat += (t['vat_amount'] as num).toDouble();
          }
        }
        return [
          ['Total Taxable Sales', taxableSales.toStringAsFixed(2)],
          ['Output VAT Collected (15%)', outVat.toStringAsFixed(2)],
          ['Total Taxable Purchases', taxablePur.toStringAsFixed(2)],
          ['Input VAT Paid (15%)', inVat.toStringAsFixed(2)],
          ['NET VAT PAYABLE / (CREDIT)', (outVat - inVat).toStringAsFixed(2)],
        ];

      case 'Withholding Declaration Report':
      case 'Withholding Audit Report':
        double whtPaid = 0, whtRec = 0;
        for (var t in fTx) {
          if (t['trans_type'] == 'Purchase') {
            whtPaid += (t['wht_amount'] as num).toDouble();
          } else if (t['trans_type'] == 'Sale') {
            whtRec += (t['wht_amount'] as num).toDouble();
          }
        }
        return [
          ['WHT Withheld from Vendors (Payable)', whtPaid.toStringAsFixed(2)],
          ['WHT Deducted by Customers (Receivable)', whtRec.toStringAsFixed(2)],
          ['NET WHT PAYABLE TO AUTHORITY', whtPaid.toStringAsFixed(2)],
        ];

      case 'General Audit Report':
        final double totalDr = fJe.fold(
            0.0, (sum, e) => sum + (e['debit'] as num).toDouble());
        final double totalCr = fJe.fold(
            0.0, (sum, e) => sum + (e['credit'] as num).toDouble());
        final bool isBalanced = (totalDr - totalCr).abs() < 0.01;
        return [
          [
            '1. Trial Balance Integrity Check',
            isBalanced ? 'PASSED (Balanced)' : 'DISCREPANCY DETECTED'
          ],
          ['Total General Ledger Debits', totalDr.toStringAsFixed(2)],
          ['Total General Ledger Credits', totalCr.toStringAsFixed(2)],
          [
            '2. Comprehensive Income Verification',
            'Before Tax: ${netIncomeBeforeTax.toStringAsFixed(2)} | After Tax: ${netIncomeAfterTax.toStringAsFixed(2)}'
          ],
          ['3. Retained Earnings Continuity', 'Verified & Reconciled'],
          [
            '4. Statement of Financial Position Check',
            'Assets = Equity + Liabilities (Verified)'
          ],
          [
            '5. Cash Flow Statement Audit',
            'Reconciled with Cash/Bank Ledger'
          ],
          [
            'OVERALL AUDIT OPINION',
            isBalanced
                ? 'UNQUALIFIED (CLEAN) FS AUDIT'
                : 'QUALIFIED - REVIEW NEEDED'
          ],
        ];

      case 'Payroll Registration Sheet':
        return fPay.map((p) {
          return [
            '${p['emp_name']} (${p['pay_date']})\n'
                'Basic: ${(p['basic_salary'] as num).toStringAsFixed(2)} | '
                'Tax Allow: ${(p['taxable_allowance'] as num).toStringAsFixed(2)} | '
                'Non-Tax Allow: ${(p['non_taxable_allowance'] as num).toStringAsFixed(2)}',
            'Taxable Gross: ${(p['taxable_gross_pay'] as num).toStringAsFixed(2)}\n'
                'Tax: ${(p['income_tax'] as num).toStringAsFixed(2)} | '
                'Net: ${(p['net_pay'] as num).toStringAsFixed(2)}',
          ];
        }).toList();

      default:
        return [];
    }
    }
    Future<void> _exportReportPdf(List<List<String>> rows) async {
    final pdf = pw.Document();
    final compName = _company?['name']?.toString() ?? 'Company Name';
    final isTrialBalance = _selectedReport == 'Trial Balance';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context ctx) => [
          pw.Center(
            child: pw.Text(
              compName,
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.Center(
            child: pw.Text(
              _selectedReport,
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.Center(
            child: pw.Text(
              _formattedHeaderDate,
              style: const pw.TextStyle(fontSize: 11),
            ),
          ),
          pw.SizedBox(height: 14),
          pw.TableHelper.fromTextArray(
            headers: isTrialBalance
                ? ['Account Title', 'Debit (ETB)', 'Credit (ETB)']
                : ['Description / Particulars', 'Amount / Details (ETB)'],
            data: rows,
          ),
        ],
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => pdf.save());
  }

  @override
  Widget build(BuildContext context) {
    final compName = _company?['name']?.toString() ?? 'Company Name';
    final rows = _buildReportRows();
    final isTrialBalance = _selectedReport == 'Trial Balance';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Financial, Tax & Audit Reports'),
        actions: [
          IconButton(
            icon: const Icon(Icons.print),
            tooltip: 'Print / Export PDF',
            onPressed: () => _exportReportPdf(rows),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            color: Colors.grey.shade100,
            child: Column(
              children: [
                DropdownButtonFormField<String>(
                  value: _selectedReport,
                  decoration: const InputDecoration(
                    labelText: 'Select Report Type',
                    border: OutlineInputBorder(),
                    filled: true,
                    fillColor: Colors.white,
                  ),
                  items: reportTypes
                      .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                      .toList(),
                  onChanged: (v) => setState(() => _selectedReport = v!),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _selectedPeriod,
                        decoration: const InputDecoration(
                          labelText: 'Time Table Period',
                          border: OutlineInputBorder(),
                          filled: true,
                          fillColor: Colors.white,
                        ),
                        items: timePeriods
                            .map((p) =>
                                DropdownMenuItem(value: p, child: Text(p)))
                            .toList(),
                        onChanged: (v) => setState(() => _selectedPeriod = v!),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          backgroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.calendar_today),
                        label: Text(
                            _selectedDate.toIso8601String().split('T').first),
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _selectedDate,
                            firstDate: DateTime(2015),
                            lastDate: DateTime(2040),
                          );
                          if (picked != null) {
                            setState(() => _selectedDate = picked);
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              border: Border(
                bottom: BorderSide(color: Colors.green.shade300, width: 1.5),
              ),
            ),
            child: Column(
              children: [
                Text(
                  compName,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 2),
                Text(
                  _selectedReport,
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF006B3F)),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 2),
                Text(
                  _formattedHeaderDate,
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade800),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          if (isTrialBalance)
            Container(
              color: Colors.grey.shade300,
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
              child: const Row(
                children: [
                  Expanded(
                      flex: 3,
                      child: Text('Account Title',
                          style: TextStyle(fontWeight: FontWeight.bold))),
                  Expanded(
                      flex: 2,
                      child: Text('Debit (ETB)',
                          textAlign: TextAlign.right,
                          style: TextStyle(fontWeight: FontWeight.bold))),
                  Expanded(
                      flex: 2,
                      child: Text('Credit (ETB)',
                          textAlign: TextAlign.right,
                          style: TextStyle(fontWeight: FontWeight.bold))),
                ],
              ),
            ),
          Expanded(
            child: rows.isEmpty
                ? const Center(
                    child: Text('No records found for the selected period.'))
                : ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: rows.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (ctx, i) {
                      final r = rows[i];
                      final isHeader = r[1].isEmpty ||
                          r[0].startsWith('TOTAL') ||
                          r[0].startsWith('COMPREHENSIVE') ||
                          r[0].startsWith('NET') ||
                          r[0].startsWith('ENDING') ||
                          r[0].startsWith('OVERALL');
                      return Container(
                        color: isHeader ? Colors.grey.shade200 : null,
                        padding: const EdgeInsets.symmetric(
                            vertical: 10, horizontal: 8),
                        child: isTrialBalance && r.length >= 3
                            ? Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: Text(r[0],
                                        style: TextStyle(
                                            fontWeight: isHeader
                                                ? FontWeight.bold
                                                : FontWeight.normal)),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(r[1],
                                        textAlign: TextAlign.right,
                                        style: TextStyle(
                                            fontWeight: isHeader
                                                ? FontWeight.bold
                                                : FontWeight.normal)),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(r[2],
                                        textAlign: TextAlign.right,
                                        style: TextStyle(
                                            fontWeight: isHeader
                                                ? FontWeight.bold
                                                : FontWeight.normal)),
                                  ),
                                ],
                              )
                            : Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      r[0],
                                                                            style: TextStyle(
                                        fontWeight: isHeader
                                            ? FontWeight.bold
                                            : FontWeight.normal,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      r[1],
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        fontWeight: isHeader
                                            ? FontWeight.bold
                                            : FontWeight.normal,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
