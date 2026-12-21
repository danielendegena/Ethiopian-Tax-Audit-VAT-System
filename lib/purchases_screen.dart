import 'package:flutter/material.dart';
import 'database_helper.dart';

class PurchasesScreen extends StatefulWidget {
  const PurchasesScreen({super.key});

  @override
  State<PurchasesScreen> createState() => _PurchasesScreenState();
}

class _PurchasesScreenState extends State<PurchasesScreen> {
  final _formKey = GlobalKey<FormState>();
  final _supplierController = TextEditingController();
  final _tinController = TextEditingController();
  final _invoiceController = TextEditingController();
  final _amountController = TextEditingController();
  final _descController = TextEditingController();

  String _supplyCategory = 'Inventory / Merchandise';
  String _vatType = '15%';
  bool _hasValidLicense = true;
  bool _applyWht = false;
  String _paymentMethod = 'Bank Transfer';

  double subtotal = 0.0;
  double vatAmount = 0.0;
  double whtAmount = 0.0;
  double netTotal = 0.0;

  List<Map<String, dynamic>> _purchasesList = [];

  @override
  void initState() {
    super.initState();
    _loadPurchases();
  }

  Future<void> _loadPurchases() async {
    final db = await DatabaseHelper.instance.database;
    final data = await db.query(
      'transactions',
      where: 'tx_type = ?',
      whereArgs: ['PURCHASE'],
      orderBy: 'id DESC',
    );
    setState(() => _purchasesList = data);
  }

  void _calculate() {
    setState(() {
      subtotal = double.tryParse(_amountController.text) ?? 0.0;
      vatAmount = _vatType == '15%' ? subtotal * 0.15 : 0.0;
      double rate = !_hasValidLicense ? 0.30 : (_applyWht ? 0.03 : 0.0);
      whtAmount = subtotal * rate;
      netTotal = subtotal + vatAmount - whtAmount;
    });
  }

  Future<void> _savePurchase() async {
    if (!_formKey.currentState!.validate()) return;
    _calculate();

    final db = await DatabaseHelper.instance.database;
    final now = DateTime.now();
    final dateStr =
        "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
    final inv = _invoiceController.text.trim();
    final supplier = _supplierController.text.trim();

    await db.insert('transactions', {
      'tx_date': dateStr,
      'fiscal_year': now.year,
      'fiscal_month': now.month,
      'tx_type': 'PURCHASE',
      'supply_category': _supplyCategory,
      'vat_type': _vatType,
      'invoice_no': inv,
      'counterparty_name': supplier,
      'counterparty_tin': _tinController.text.trim(),
      'has_valid_license': _hasValidLicense ? 1 : 0,
      'taxable_amount': subtotal,
      'vat_amount': vatAmount,
      'wht_amount': whtAmount,
      'net_total': netTotal,
      'payment_method': _paymentMethod,
    });

    // Peachtree Double-Entry Auto-Posting
    String expAccount = _supplyCategory == 'Operating Expense' ? '5200' : '5010';
    await DatabaseHelper.instance.postJournalLine(
      date: dateStr,
      refNo: inv,
      description: 'Purchase from $supplier',
      accountCode: expAccount,
      debit: subtotal,
      sourceModule: 'PURCHASES',
    );
    if (vatAmount > 0) {
      await DatabaseHelper.instance.postJournalLine(
        date: dateStr,
        refNo: inv,
        description: 'Input VAT - $supplier',
        accountCode: '1300',
        debit: vatAmount,
        sourceModule: 'PURCHASES',
      );
    }
    if (whtAmount > 0) {
      await DatabaseHelper.instance.postJournalLine(
        date: dateStr,
        refNo: inv,
        description: 'WHT Payable - $supplier',
        accountCode: '2110',
        credit: whtAmount,
        sourceModule: 'PURCHASES',
      );
    }
    String creditAcc = _paymentMethod == 'Credit / Payable' ? '2010' : '1020';
    await DatabaseHelper.instance.postJournalLine(
      date: dateStr,
      refNo: inv,
      description: 'Payment/Payable - $supplier',
      accountCode: creditAcc,
      credit: netTotal,
      sourceModule: 'PURCHASES',
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('ግዢው እና የሂሳብ መዝገቡ (Journal) በትክክል ተመዝግቧል!'),
        backgroundColor: Colors.green,
      ),
    );

    _supplierController.clear();
    _tinController.clear();
    _invoiceController.clear();
    _amountController.clear();
    _descController.clear();
    _calculate();
    _loadPurchases();
  }
    @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('የግዢ እና ወጪ መመዝገቢያ (Purchases)'),
        backgroundColor: Colors.orange.shade800,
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
                    controller: _supplierController,
                    decoration: const InputDecoration(
                      labelText: 'የአቅራቢው ስም (Supplier Name)',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        v == null || v.isEmpty ? 'የአቅራቢ ስም ያስገቡ' : null,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _tinController,
                          decoration: const InputDecoration(
                            labelText: 'የአቅራቢ TIN',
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
                            labelText: 'የደረሰኝ ቁጥር (Inv No)',
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) =>
                              v == null || v.isEmpty ? 'ደረሰኝ ቁጥር ያስገቡ' : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: _supplyCategory,
                    decoration: const InputDecoration(
                      labelText: 'የወጪው አይነት (Category)',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                          value: 'Inventory / Merchandise',
                          child: Text('Inventory / Merchandise (COGS)')),
                      DropdownMenuItem(
                          value: 'Operating Expense',
                          child: Text('Operating Expense (የሥራ ማስኬጃ)')),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _supplyCategory = val);
                    },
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
                            labelText: 'VAT',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(value: '15%', child: Text('15% VAT')),
                            DropdownMenuItem(value: '0%', child: Text('0% / Exempt')),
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
                                child: Text('Bank / Cash')),
                            DropdownMenuItem(
                                value: 'Credit / Payable',
                                child: Text('Credit (ዱቤ)')),
                          ],
                          onChanged: (val) {
                            if (val != null) setState(() => _paymentMethod = val);
                          },
                        ),
                      ),
                    ],
                  ),
                  SwitchListTile(
                    title: const Text('ሕጋዊ የንግድ ፈቃድ አለው? (No = 30% WHT)'),
                    value: _hasValidLicense,
                    onChanged: (val) {
                      setState(() => _hasValidLicense = val);
                      _calculate();
                    },
                  ),
                  if (_hasValidLicense)
                    SwitchListTile(
                      title: const Text('3% Withholding Tax ተቀንሷል?'),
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
              color: Colors.orange.shade50,
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  children: [
                    _row('Subtotal:', subtotal),
                    _row('Input VAT:', vatAmount),
                    _row('WHT ተቀናሽ:', -whtAmount),
                    const Divider(),
                    _row('የተጣራ ተከፋይ (Net Total):', netTotal, isBold: true),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _savePurchase,
              icon: const Icon(Icons.save),
              label: const Text('ግዢውን መዝግብ (Save Purchase)'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange.shade800,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
            const SizedBox(height: 16),
            const Text('የተመዘገቡ ግዢዎች',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _purchasesList.length,
              itemBuilder: (context, index) {
                final item = _purchasesList[index];
                return Card(
                  child: ListTile(
                    title: Text(
                        "${item['counterparty_name']} (Inv: ${item['invoice_no']})"),
                    subtitle: Text(
                        "Date: ${item['tx_date']} | VAT: ${item['vat_amount']}"),
                    trailing: Text("${item['net_total']} ETB",
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, double amount, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                  fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
          Text("${amount.toStringAsFixed(2)} ETB",
              style: TextStyle(
                  fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
        ],
      ),
    );
  }
}
