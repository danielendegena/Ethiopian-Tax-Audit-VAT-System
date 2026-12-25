import 'package:flutter/material.dart';
import 'database_helper.dart';

class PurchasesScreen extends StatefulWidget {
  const PurchasesScreen({super.key});

  @override
  State<PurchasesScreen> createState() => _PurchasesScreenState();
}

class _PurchasesScreenState extends State<PurchasesScreen> {
  final DatabaseHelper _dbHelper = DatabaseHelper();
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _vendorNameCtrl = TextEditingController();
  final TextEditingController _vendorTinCtrl = TextEditingController();
  final TextEditingController _invoiceNoCtrl = TextEditingController();
  final TextEditingController _amountCtrl = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  String _category = 'Inventory/Purchase'; // Inventory/Purchase, Operating Expense
  String _vatType = 'Standard 15%'; // Standard 15%, Exempt / No VAT
  String _whtOption = 'None (0%)'; // None (0%), Licensed Vendor (3%), No License (30%)
  String _paymentMethod = 'Cash'; // Cash, Bank Transfer, Credit (Accounts Payable)

  double _inputVat = 0.0;
  double _whtAmount = 0.0;
  double _netPayable = 0.0;

  List<Map<String, dynamic>> _purchaseList = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadPurchases();
  }

  void _calculate() {
    double amount = double.tryParse(_amountCtrl.text) ?? 0.0;

    _inputVat = (_vatType == 'Standard 15%') ? amount * 0.15 : 0.0;

    if (_whtOption.contains('30%')) {
      _whtAmount = amount * 0.30;
    } else if (_whtOption.contains('3%')) {
      _whtAmount = amount * 0.03;
    } else {
      _whtAmount = 0.0;
    }

    _netPayable = (amount + _inputVat) - _whtAmount;
    setState(() {});
  }

  Future<void> _loadPurchases() async {
    setState(() => _isLoading = true);
    final db = await _dbHelper.database;
    try {
      final data = await db.query('purchases', orderBy: 'id DESC');
      setState(() => _purchaseList = data);
    } catch (_) {
      setState(() => _purchaseList = []);
    }
    setState(() => _isLoading = false);
  }
    Future<void> _savePurchase() async {
    if (!_formKey.currentState!.validate()) return;

    double amount = double.parse(_amountCtrl.text);
    double whtRate = _whtOption.contains('30%')
        ? 0.30
        : (_whtOption.contains('3%') ? 0.03 : 0.0);

    String dateStr =
        '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';

    final db = await _dbHelper.database;
    await db.insert('purchases', {
      'date': dateStr,
      'vendor_name': _vendorNameCtrl.text.trim(),
      'vendor_tin': _vendorTinCtrl.text.trim(),
      'invoice_no': _invoiceNoCtrl.text.trim(),
      'category': _category,
      'amount': amount,
      'vat_type': _vatType,
      'vat_amount': _inputVat,
      'wht_rate': whtRate,
      'wht_amount': _whtAmount,
      'total_amount': _netPayable,
      'payment_method': _paymentMethod,
    });

    _vendorNameCtrl.clear();
    _vendorTinCtrl.clear();
    _invoiceNoCtrl.clear();
    _amountCtrl.clear();
    setState(() {
      _whtOption = 'None (0%)';
      _inputVat = 0.0;
      _whtAmount = 0.0;
      _netPayable = 0.0;
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ግዢው / ወጪው በተሳካ ሁኔታ ተመዝግቧል!'),
          backgroundColor: Colors.green,
        ),
      );
    }
    _loadPurchases();
  }

  Future<void> _deletePurchase(int id) async {
    final db = await _dbHelper.database;
    await db.delete('purchases', where: 'id = ?', whereArgs: [id]);
    _loadPurchases();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }
    @override
  Widget build(BuildContext context) {
    String dateStr =
        '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Peachtree Purchases & Expenses'),
        backgroundColor: Colors.indigo.shade800,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              elevation: 3,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Enter Vendor Bill / Expense (ግዢ መመዝገቢያ)',
                        style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold, color: Colors.indigo),
                      ),
                      const Divider(),
                      Row(
                        children: [
                          Expanded(child: Text('Date: $dateStr', style: const TextStyle(fontWeight: FontWeight.w600))),
                          TextButton.icon(
                            onPressed: _pickDate,
                            icon: const Icon(Icons.calendar_today, size: 18),
                            label: const Text('Select Date'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _vendorNameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Vendor Name (የአቅራቢ ስም) *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _vendorTinCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Vendor TIN No',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: _invoiceNoCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Bill / Receipt No',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: _category,
                        decoration: const InputDecoration(
                          labelText: 'Expense / Purchase Class',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: ['Inventory/Purchase', 'Operating Expense']
                            .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _category = v);
                        },
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _amountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Pre-VAT Amount (ETB) *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (_) => _calculate(),
                        validator: (v) => (double.tryParse(v ?? '') == null || double.parse(v!) <= 0)
                            ? 'Enter valid amount'
                            : null,
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: _vatType,
                        decoration: const InputDecoration(
                          labelText: 'Input VAT Option',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: ['Standard 15%', 'Exempt / No VAT']
                            .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            _vatType = v;
                            _calculate();
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: _whtOption,
                        decoration: const InputDecoration(
                          labelText: 'Withholding Tax (3% Licensed vs 30% Unlicensed)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: ['None (0%)', 'Licensed Vendor (3%)', 'No License (30%)']
                            .map((w) => DropdownMenuItem(value: w, child: Text(w)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            _whtOption = v;
                            _calculate();
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: _paymentMethod,
                        decoration: const InputDecoration(
                          labelText: 'Payment Method',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: ['Cash', 'Bank Transfer', 'Credit (Accounts Payable)']
                            .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _paymentMethod = v);
                        },
                      ),
                      const Divider(height: 20),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.indigo.shade50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Input VAT (15%):'),
                                Text('${_inputVat.toStringAsFixed(2)} ETB', style: const TextStyle(fontWeight: FontWeight.bold)),
                              ],
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('WHT Withheld (Payable to MoR):'),
                                Text('-${_whtAmount.toStringAsFixed(2)} ETB', style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.bold)),
                              ],
                            ),
                            const Divider(),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Net Cash / Payable:', style: TextStyle(fontWeight: FontWeight.bold)),
                                Text('${_netPayable.toStringAsFixed(2)} ETB', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.indigo.shade900)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.indigo.shade800,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: _savePurchase,
                          icon: const Icon(Icons.save),
                          label: const Text('Post Purchase / Expense'),
                                                  ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Posted Bills & Expenses', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _purchaseList.isEmpty
                    ? const Center(child: Text('No purchase records yet.'))
                    : ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _purchaseList.length,
                        itemBuilder: (ctx, i) {
                          final item = _purchaseList[i];
                          return Card(
                            child: ListTile(
                              title: Text('${item['vendor_name']} (${item['category']})', style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text('Date: ${item['date']} | ${item['payment_method']}\nInVAT: ${(item['vat_amount'] as num).toStringAsFixed(2)} | WHT: ${(item['wht_amount'] as num).toStringAsFixed(2)}'),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text('${(item['total_amount'] as num).toStringAsFixed(2)}\nETB', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.indigo)),
                                  IconButton(
                                    icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                                    onPressed: () => _deletePurchase(item['id'] as int),
                                  ),
                                ],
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
}

