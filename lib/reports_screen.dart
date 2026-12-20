import 'package:flutter/material.dart';
import 'main.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  double _totalSales = 0.0;
  double _outputVat = 0.0;
  double _totalPurchases = 0.0;
  double _inputVat = 0.0;
  double _totalWht = 0.0;
  int _missingTinCount = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _calculateReports();
  }

  Future<void> _calculateReports() async {
    final db = await DatabaseHelper().database;
    final all = await db.query('transactions');

    double sales = 0.0, outVat = 0.0;
    double purchases = 0.0, inVat = 0.0, wht = 0.0;
    int missingTin = 0;

    for (final row in all) {
      final type = row['type'] as String? ?? '';
      final amt = (row['amount'] as num?)?.toDouble() ?? 0.0;
      final vat = (row['vat_amount'] as num?)?.toDouble() ?? 0.0;
      final w = (row['wht_amount'] as num?)?.toDouble() ?? 0.0;
      final desc = row['description'] as String? ?? '';

      if (type == 'SALE') {
        sales += amt;
        outVat += vat;
      } else if (type == 'PURCHASE') {
        purchases += amt;
        inVat += vat;
        wht += w;
        if (vat > 0 && desc.contains('TIN:  |')) {
          missingTin++;
        }
      }
    }

    setState(() {
      _totalSales = sales;
      _outputVat = outVat;
      _totalPurchases = purchases;
      _inputVat = inVat;
      _totalWht = wht;
      _missingTinCount = missingTin;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final netVat = _outputVat - _inputVat;
    final netProfit = _totalSales - _totalPurchases;

    return Scaffold(
      appBar: AppBar(title: const Text('የVAT ማሳወቂያ እና ኦዲት ሪፖርት')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  '1. የVAT ማሳወቂያ (VAT Declaration Summary)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        _rowItem('ከሽያጭ የተሰበሰበ (Output VAT 15%)', _outputVat),
                        _rowItem('ከግዥ የተከፈለ (Input VAT 15%)', _inputVat),
                        const Divider(),
                        _rowItem(
                          netVat >= 0
                              ? 'ለመንግስት የሚከፈል VAT (Net Payable)'
                              : 'ተመላሽ / ተሸጋጋሪ VAT (VAT Credit)',
                          netVat.abs(),
                          highlight: true,
                          color: netVat >= 0 ? Colors.red.shade700 : Colors.green.shade700,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  '2. ዊዝሆልዲንግ ታክስ እና የትርፍ መግለጫ',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        _rowItem('2% Withholding Tax (ለMOR ገቢ የሚሆን)', _totalWht),
                        const Divider(),
                        _rowItem('ጠቅላላ ሽያጭ (Total Sales)', _totalSales),
                        _rowItem('ጠቅላላ ግዥ (Total Purchases)', _totalPurchases),
                        const Divider(),
                        _rowItem(
                          'የተጣራ ትርፍ / ኪሳራ (Net Profit)',
                          netProfit,
                          highlight: true,
                          color: netProfit >= 0 ? Colors.teal.shade800 : Colors.red.shade700,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  '3. የታክስ ኦዲት ፍተሻ (Tax Audit Check)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Card(
                  color: _missingTinCount == 0
                      ? Colors.green.shade50
                      : Colors.orange.shade50,
                  child: ListTile(
                    leading: Icon(
                      _missingTinCount == 0 ? Icons.verified : Icons.warning_amber,
                      color: _missingTinCount == 0 ? Colors.green : Colors.orange,
                    ),
                    title: Text(
                      _missingTinCount == 0
                          ? 'ሁሉም የVAT ግዥዎች TIN ተመዝግቦላቸዋል'
                          : '$_missingTinCount የVAT ግዥዎች የአቅራቢ TIN አልተሞላላቸውም!',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: const Text(
                      'ለገቢዎች ሚኒስቴር (MOR) ኦዲት ዝግጁነት መረጃ',
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _rowItem(String label, double amount,
      {bool highlight = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: highlight ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          Text(
            '${amount.toStringAsFixed(2)} ETB',
            style: TextStyle(
              fontWeight: highlight ? FontWeight.bold : FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

