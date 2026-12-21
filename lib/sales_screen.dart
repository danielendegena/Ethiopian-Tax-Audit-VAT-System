import 'package:flutter/material.dart';
import 'database_helper.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key});

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  final _formKey = GlobalKey<FormState>();
  final _customerController = TextEditingController();
  final _tinController = TextEditingController();
  final _invoiceController = TextEditingController();
  final _amountController = TextEditingController();
  final _descController = TextEditingController();

  String _vatType = '15%';
  String _paymentMethod = 'Bank Transfer';
  bool _applyWht = false;
  final double _whtRate = 0.03;

  double subtotal = 0.0;
  double vatAmount = 0.0;
  double whtAmount = 0.0;
  double netTotal = 0.0;

  List<Map<String, dynamic>> _salesList = [];

  @override
  void initState() {
    super.initState();
    _loadSales();
  }

  Future<void> _loadSales() async {
    final db = await DatabaseHelper.instance.database;
    final data = await db.query(
      'transactions',
      where: 'tx_type = ?',
      whereArgs: ['SALE'],
      orderBy: 'id DESC',
    );
    setState(() => _salesList = data);
  }

  void _calculate() {
    setState(() {
      subtotal = double.tryParse(_amountController.text) ?? 0.0;
      vatAmount = _vatType == '15%' ? subtotal * 0.15 : 0.0;
      whtAmount = _applyWht ? (subtotal * _whtRate) : 0.0;
      netTotal = subtotal + vatAmount - whtAmount;
    });
  }

  Future<void> _saveSale() async {
    if (!_formKey.currentState!.validate()) return;
    _calculate();

    final db = await DatabaseHelper.instance.database;
    final now = DateTime.now();
    final dateStr =
        "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
    final inv = _invoiceController.text.trim();
    final customer = _customerController.text.trim();

    await db.insert('transactions', {
      'tx_date': dateStr,
      'fiscal_year': now.year,
      'fiscal_month': now.month,
      'tx_type': 'SALE',
      'supply_category': _descController.text.trim().isEmpty
          ? 'Sales'
          : _descController.text.trim(),
      'vat_type': _vatType,
      'invoice_no': inv,
      'counterparty_name': customer,
      'counterparty_tin': _tinController.text.trim(),
      'has_valid_license': 1,
      'taxable_amount': subtotal,
      'vat_amount': vatAmount,
      'wht_amount': whtAmount,
      'net_total': netTotal,
      'payment_method': _paymentMethod,
    });

    // Peachtree Double-Entry Auto-Posting
    String debitAcc = _paymentMethod == 'Credit / Note Receivable' ? '1100' : '1020';
    await DatabaseHelper.instance.postJournalLine(
      date: dateStr,
      refNo: inv,
      description: 'Sale to $customer',
      accountCode: debitAcc,
      debit: netTotal,
      sourceModule: 'SALES',
    );
    if (whtAmount > 0) {
      await DatabaseHelper.instance.postJournalLine(
        date: dateStr,
        refNo: inv,
        description: '3% WHT Receivable - $customer',
        accountCode: '1310',
        debit: whtAmount,
        sourceModule: 'SALES',
      );
    }
    await DatabaseHelper.instance.postJournalLine(
      date: dateStr,
      refNo: inv,
      description: 'Sales Revenue - $customer',
      accountCode: '4010',
      credit: subtotal,
      sourceModule: 'SALES',
    );
    if (vatAmount > 0) {
      await DatabaseHelper.instance.postJournalLine(
        date: dateStr,
        refNo: inv,
        description: 'Output VAT 15% - $customer',
        accountCode: '2100',
        credit: vatAmount,
        sourceModule: 'SALES',
      );
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('ሽያጩ እና የሂሳብ መዝገቡ (Journal) በትክክል ተመዝግቧል!'),
        backgroundColor: Colors.green,
      ),
    );

    _customerController.clear();
    _tinController.clear();
    _invoiceController.clear();
    _amountController.clear();
    _descController.clear();
    _calculate();
    _loadSales();
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('የሽያጭ መመዝገቢያ (Sales & VAT)'),
        backgroundColor: Colors.blue.shade800,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Form(
              key: _formKey,
              child: Column(
                children: [
                  TextFormField(
                    controller: _customerController,
                    decoration: const InputDecoration(
                      labelText: 'የደንበኛ ስም (Customer Name)',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        v == null || v.isEmpty ? 'የደንበኛ ስም ያስገቡ' : null,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _tinController,
                          decoration: const InputDecoration(
                            labelText: 'የደንበኛ TIN',
                            border: OutlineInputBorder(),
                          ),
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _invoiceController,
                          decoration: const InputDecoration(
                            labelText: 'የደረሰኝ ቁጥር (FS/Inv No)',
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) =>
                              v == null || v.isEmpty ? 'ደረሰኝ ቁጥር ያስገቡ' : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _descController,
                    decoration: const InputDecoration(
                      labelText: 'የዕቃው/አገልግሎቱ ዝርዝር (Description)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _amountController,
                    decoration: const InputDecoration(
                      labelText: 'ከVAT በፊት ዋጋ (Subtotal ETB)',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => _calculate(),
                    validator: (v) =>
                        v == null || v.isEmpty ? 'መጠን ያስገቡ' : null,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _vatType,
                          decoration: const InputDecoration(
                            labelText: 'የVAT አይነት',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(value: '15%', child: Text('15% VAT')),
                            DropdownMenuItem(value: '0%', child: Text('0% Zero-Rated')),
                            DropdownMenuItem(value: 'Exempt', child: Text('Exempt')),
                          ],
                          onChanged: (val) {
                            if (val != null) {
                              setState(() => _vatType = val);
                              _calculate();
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _paymentMethod,
                          decoration: const InputDecoration(
                            labelText: 'አከፋፈል',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(
                                value: 'Bank Transfer',
                                child: Text('Cash / Bank')),
                            DropdownMenuItem(
                                value: 'Credit / Note Receivable',
                                child: Text('Credit / Note')),
                          ],
                          onChanged: (val) {
                            if (val != null) setState(() => _paymentMethod = val);
                          },
                        ),
                      ),
                    ],
                  ),
                  SwitchListTile(
                    title: const Text('3% Withholding Tax (WHT) ተቀንሷል?'),
                    value: _applyWht,
                    onChanged: (val) {
                      setState(() => _applyWht = val);
                      _calculate();
                    },
                  ),
                ],
              ),
            ),
            Card(
              color: Colors.blue.shade50,
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  children: [
                    _summaryRow('Subtotal:', subtotal),
                    _summaryRow('VAT ($_vatType):', vatAmount),
                    _summaryRow('3% WHT ተቀናሽ:', -whtAmount),
                    const Divider(),
                    _summaryRow('የተጣራ ጠቅላላ (Net Total):', netTotal, isBold: true),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _saveSale,
              icon: const Icon(Icons.save),
              label: const Text('ሽያጩን መዝግብ (Save Sale)'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue.shade800,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'የተመዘገቡ ሽያጮች (Recent Sales)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _salesList.length,
              itemBuilder: (context, index) {
                final item = _salesList[index];
                return Card(
                  child: ListTile(
                    title: Text(
                        "${item['counterparty_name']} (Inv: ${item['invoice_no']})"),
                    subtitle: Text(
                        "Date: ${item['tx_date']} | VAT: ${item['vat_amount']}"),
                    trailing: Text(
                      "${item['net_total']} ETB",
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryRow(String label, double amount, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            "${amount.toStringAsFixed(2)} ETB",
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}
