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
      where: 'type = ?',
      whereArgs: ['SALE'],
      orderBy: 'id DESC',
    );
    setState(() {
      _salesList = data;
    });
  }

  void _calculate() {
    setState(() {
      subtotal = double.tryParse(_amountController.text) ?? 0.0;
      if (_vatType == '15%') {
        vatAmount = subtotal * 0.15;
      } else {
        vatAmount = 0.0;
      }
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

    await db.insert('transactions', {
      'date': dateStr,
      'type': 'SALE',
      'reference': _invoiceController.text.trim(),
      'party_name': _customerController.text.trim(),
      'tin': _tinController.text.trim(),
      'description': _descController.text.trim(),
      'subtotal': subtotal,
      'vat_type': _vatType,
      'vat_amount': vatAmount,
      'wht_rate': _applyWht ? _whtRate : 0.0,
      'wht_amount': whtAmount,
      'total_amount': netTotal,
      'payment_method': 'Cash/Bank',
    });

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('ሽያጩ በትክክል ተመዝግቧል! (Sale Recorded)'),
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
                      labelText: 'የእቃው/አገልግሎቱ ዝርዝር (Description)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _amountController,
                    decoration: const InputDecoration(
                      labelText: 'ከቫት በፊት ዋጋ (Subtotal - ETB)',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (_) => _calculate(),
                    validator: (v) => (double.tryParse(v ?? '') ?? 0) <= 0
                        ? 'ትክክለኛ መጠን ያስገቡ'
                        : null,
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: _vatType,
                    decoration: const InputDecoration(
                      labelText: 'የቫት አይነት (VAT Category)',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                          value: '15%', child: Text('15% Standard VAT')),
                      DropdownMenuItem(
                          value: '0%', child: Text('0% Zero-Rated (Export)')),
                      DropdownMenuItem(
                          value: 'EXEMPT', child: Text('VAT Exempt (ከቫት ነጻ)')),
                    ],
                    onChanged: (val) {
                      setState(() {
                        _vatType = val!;
                        _calculate();
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    title: const Text('3% Withholding Tax ተቀንሷል?'),
                    subtitle: const Text('ከ20,000 ብር በላይ ለሆነ ሽያጭ'),
                    value: _applyWht,
                    onChanged: (val) {
                      setState(() {
                        _applyWht = val;
                        _calculate();
                      });
                    },
                  ),
                  Card(
                    color: Colors.blue.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Column(
                        children: [
                          _row('ከቫት በፊት (Subtotal):', subtotal),
                          _row('ቫት (VAT 15%):', vatAmount),
                          _row('ዊዝሆልዲንግ (WHT 3%):', -whtAmount),
                          const Divider(),
                          _row('የተጣራ ድምር (Net Total):', netTotal, isBold: true),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _saveSale,
                      icon: const Icon(Icons.save),
                      label: const Text('ሽያጭ መዝግብ (Save Sale)'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue.shade800,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'የቅርብ ጊዜ ሽያጮች (Recent Sales)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const Divider(),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _salesList.length,
              itemBuilder: (context, index) {
                final item = _salesList[index];
                return Card(
                  child: ListTile(
                    title: Text('${item['party_name']} (${item['reference']})'),
                    subtitle: Text(
                        'ቀን: ${item['date']} | VAT: ${item['vat_amount']} ETB'),
                    trailing: Text(
                      '${(item['total_amount'] as num).toStringAsFixed(2)} ETB',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, color: Colors.green),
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

  Widget _row(String label, double amount, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
        
