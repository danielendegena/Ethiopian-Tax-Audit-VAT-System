import 'package:flutter/material.dart';
import 'main.dart';

class PurchasesScreen extends StatefulWidget {
  const PurchasesScreen({super.key});

  @override
  State<PurchasesScreen> createState() => _PurchasesScreenState();
}

class _PurchasesScreenState extends State<PurchasesScreen> {
  final _formKey = GlobalKey<FormState>();
  final _supplierCtrl = TextEditingController();
  final _tinCtrl = TextEditingController();
  final _invoiceCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();

  bool _hasVat = true;
  bool _applyWht = false;
  final DateTime _selectedDate = DateTime.now();
  List<Map<String, dynamic>> _purchasesList = [];

  double get _netAmount => double.tryParse(_amountCtrl.text) ?? 0.0;
  double get _inputVat => _hasVat ? _netAmount * 0.15 : 0.0;
  double get _whtAmount => _applyWht ? _netAmount * 0.02 : 0.0;
  double get _netPayable => (_netAmount + _inputVat) - _whtAmount;

  @override
  void initState() {
    super.initState();
    _loadPurchases();
  }

  @override
  void dispose() {
    _supplierCtrl.dispose();
    _tinCtrl.dispose();
    _invoiceCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPurchases() async {
    final db = await DatabaseHelper().database;
    final data = await db.query(
      'transactions',
      where: 'type = ?',
      whereArgs: ['PURCHASE'],
      orderBy: 'id DESC',
    );
    setState(() => _purchasesList = data);
  }

  Future<void> _savePurchase() async {
    if (!_formKey.currentState!.validate()) return;

    final db = await DatabaseHelper().database;
    final desc =
        '${_supplierCtrl.text.trim()} | TIN: ${_tinCtrl.text.trim()} | Inv: ${_invoiceCtrl.text.trim()}';

    await db.insert('transactions', {
      'type': 'PURCHASE',
      'description': desc,
      'amount': _netAmount,
      'vat_amount': _inputVat,
      'wht_amount': _whtAmount,
      'date': _selectedDate.toIso8601String().split('T').first,
    });

    _supplierCtrl.clear();
    _tinCtrl.clear();
    _invoiceCtrl.clear();
    _amountCtrl.clear();
    setState(() => _applyWht = false);
    await _loadPurchases();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('ግዥው በትክክል ተመዝግቧል! (Purchase Saved)')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalPurchases = _purchasesList.fold<double>(
      0.0,
      (sum, item) => sum + ((item['amount'] as num?)?.toDouble() ?? 0.0),
    );
    final totalInputVat = _purchasesList.fold<double>(
      0.0,
      (sum, item) => sum + ((item['vat_amount'] as num?)?.toDouble() ?? 0.0),
    );
    final totalWht = _purchasesList.fold<double>(
      0.0,
      (sum, item) => sum + ((item['wht_amount'] as num?)?.toDouble() ?? 0.0),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('የግዥና ወጪ መዝገብ (Purchases & WHT)')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: Colors.green.shade50,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Column(
                    children: [
                      const Text('ጠቅላላ ግዥ', style: TextStyle(fontSize: 12)),
                      Text(
                        '${totalPurchases.toStringAsFixed(2)} ETB',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  Column(
                    children: [
                      const Text('Input VAT (15%)', style: TextStyle(fontSize: 12)),
                      Text(
                        '${totalInputVat.toStringAsFixed(2)} ETB',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, color: Colors.teal),
                      ),
                    ],
                  ),
                  Column(
                    children: [
                      const Text('WHT (2%)', style: TextStyle(fontSize: 12)),
                      Text(
                        '${totalWht.toStringAsFixed(2)} ETB',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, color: Colors.deepOrange),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _supplierCtrl,
                  decoration: const InputDecoration(
                    labelText: 'የአቅራቢ ስም (Supplier Name)',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'የአቅራቢ ስም ያስገቡ' : null,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _tinCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'የአቅራቢ TIN',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _invoiceCtrl,
                        decoration: const InputDecoration(
                          labelText: 'ደረሰኝ ቁጥር (Inv No)',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'ደረሰኝ ቁጥር ያስገቡ'
                            : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _amountCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'የግዥ ዋጋ ከVAT በፊት (Net Amount ETB)',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (val) {
                    final numVal = double.tryParse(val) ?? 0.0;
                    setState(() {
                      if (numVal >= 10000) _applyWht = true;
                    });
                  },
                  validator: (v) {
                    final numVal = double.tryParse(v ?? '');
                    if (numVal == null || numVal <= 0) {
                      return 'ትክክለኛ የገንዘብ መጠን ያስገቡ';
                    }
                    return null;
                  },
                ),
                SwitchListTile(
                  title: const Text('15% Input VAT አለው (VAT Registered Supplier)'),
                  value: _hasVat,
                  onChanged: (v) => setState(() => _hasVat = v),
                ),
                SwitchListTile(
                  title: const Text('2% Withholding Tax ተቀንሷል (WHT Deducted)'),
                  subtitle: const Text('ለዕቃ > 10,000 ብር ወይም ለአገልግሎት > 3,000 ብር'),
                  value: _applyWht,
                  onChanged: (v) => setState(() => _applyWht = v),
                ),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Text(
                    'Input VAT: ${_inputVat.toStringAsFixed(2)} | WHT (2%): ${_whtAmount.toStringAsFixed(2)}\nየሚከፈል የተጣራ (Net Payable): ${_netPayable.toStringAsFixed(2)} ETB',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _savePurchase,
                  icon: const Icon(Icons.save),
                  label: const Text('ግዥ መዝግብ (Save Purchase)'),
                ),
              ],
            ),
          ),
          const Divider(height: 28),
          const Text(
            'የተመዘገቡ ግዥዎች (Recent Purchases)',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 8),
          ..._purchasesList.map((p) {
            final amt = (p['amount'] as num?)?.toDouble() ?? 0.0;
            final vat = (p['vat_amount'] as num?)?.toDouble() ?? 0.0;
            final wht = (p['wht_amount'] as num?)?.toDouble() ?? 0.0;
            return Card(
              child: ListTile(
                title: Text(p['description'] ?? ''),
                subtitle: Text(
                    'ቀን: ${p['date']} | VAT: ${vat.toStringAsFixed(2)} | WHT: ${wht.toStringAsFixed(2)}'),
                trailing: Text(
                  '${(amt + vat - wht).toStringAsFixed(2)} ETB',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
