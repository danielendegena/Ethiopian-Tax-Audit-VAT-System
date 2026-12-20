import 'package:flutter/material.dart';
import 'main.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key});

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  final _formKey = GlobalKey<FormState>();
  final _customerCtrl = TextEditingController();
  final _tinCtrl = TextEditingController();
  final _invoiceCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();

  String _vatType = '15% Taxable';
  DateTime _selectedDate = DateTime.now();
  List<Map<String, dynamic>> _salesList = [];

  double get _netAmount => double.tryParse(_amountCtrl.text) ?? 0.0;
  double get _vatAmount => _vatType == '15% Taxable' ? _netAmount * 0.15 : 0.0;
  double get _totalAmount => _netAmount + _vatAmount;

  @override
  void initState() {
    super.initState();
    _loadSales();
  }

  @override
  void dispose() {
    _customerCtrl.dispose();
    _tinCtrl.dispose();
    _invoiceCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSales() async {
    final db = await DatabaseHelper().database;
    final data = await db.query(
      'transactions',
      where: 'type = ?',
      whereArgs: ['SALE'],
      orderBy: 'id DESC',
    );
    setState(() => _salesList = data);
  }

  Future<void> _saveSale() async {
    if (!_formKey.currentState!.validate()) return;

    final db = await DatabaseHelper().database;
    final desc =
        '${_customerCtrl.text.trim()} | TIN: ${_tinCtrl.text.trim()} | Inv: ${_invoiceCtrl.text.trim()} ($_vatType)';

    await db.insert('transactions', {
      'type': 'SALE',
      'description': desc,
      'amount': _netAmount,
      'vat_amount': _vatAmount,
      'wht_amount': 0.0,
      'date': _selectedDate.toIso8601String().split('T').first,
    });

    _customerCtrl.clear();
    _tinCtrl.clear();
    _invoiceCtrl.clear();
    _amountCtrl.clear();
    setState(() {});
    await _loadSales();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('ሽያጩ በትክክል ተመዝግቧል! (Sale Saved)')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalSales = _salesList.fold<double>(
      0.0,
      (sum, item) => sum + ((item['amount'] as num?)?.toDouble() ?? 0.0),
    );
    final totalOutputVat = _salesList.fold<double>(
      0.0,
      (sum, item) => sum + ((item['vat_amount'] as num?)?.toDouble() ?? 0.0),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('የሽያጭ መዝገብ (Sales & Output VAT)')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: Colors.teal.shade50,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Column(
                    children: [
                      const Text('ጠቅላላ ሽያጭ (Net Sales)'),
                      Text(
                        '${totalSales.toStringAsFixed(2)} ETB',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ],
                  ),
                  Column(
                    children: [
                      const Text('15% Output VAT'),
                      Text(
                        '${totalOutputVat.toStringAsFixed(2)} ETB',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: Colors.teal),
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
                  controller: _customerCtrl,
                  decoration: const InputDecoration(
                    labelText: 'የደንበኛ ስም (Customer Name)',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'የደንበኛ ስም ያስገቡ' : null,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _tinCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'የደንበኛ TIN',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _invoiceCtrl,
                        decoration: const InputDecoration(
                          labelText: 'ደረሰኝ ቁጥር (FS / Inv No)',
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
                DropdownButtonFormField<String>(
                  value: _vatType,
                  decoration: const InputDecoration(
                    labelText: 'የVAT አይነት (VAT Category)',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                        value: '15% Taxable', child: Text('15% VAT (Taxable)')),
                    DropdownMenuItem(
                        value: '0% Zero-Rated',
                        child: Text('0% VAT (Zero-Rated / Export)')),
                    DropdownMenuItem(
                        value: 'Exempt', child: Text('ከVAT ነጻ (Exempt)')),
                  ],
                  onChanged: (val) => setState(() => _vatType = val!),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _amountCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'የሽያጭ ዋጋ ከVAT በፊት (Net Amount ETB)',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: (v) {
                    final numVal = double.tryParse(v ?? '');
                    if (numVal == null || numVal <= 0) {
                      return 'ትክክለኛ የገንዘብ መጠን ያስገቡ';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Text(
                    '15% VAT: ${_vatAmount.toStringAsFixed(2)} ETB   |   ጠቅላላ (Total): ${_totalAmount.toStringAsFixed(2)} ETB',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _saveSale,
                  icon: const Icon(Icons.save),
                  label: const Text('ሽያጭ መዝግብ (Save Sale)'),
                ),
              ],
            ),
          ),
          const Divider(height: 28),
          const Text(
            'የተመዘገቡ ሽያጮች (Recent Sales)',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 8),
          ..._salesList.map((s) {
            final amt = (s['amount'] as num?)?.toDouble() ?? 0.0;
            final vat = (s['vat_amount'] as num?)?.toDouble() ?? 0.0;
            return Card(
              child: ListTile(
                title: Text(s['description'] ?? ''),
                subtitle: Text('ቀን: ${s['date']} | VAT: ${vat.toStringAsFixed(2)} ETB'),
                trailing: Text(
                  '${(amt + vat).toStringAsFixed(2)} ETB',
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
