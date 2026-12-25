import 'package:flutter/material.dart';
import 'database_helper.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key});

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  final DatabaseHelper _dbHelper = DatabaseHelper();
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _customerNameCtrl = TextEditingController();
  final TextEditingController _tinCtrl = TextEditingController();
  final TextEditingController _invoiceNoCtrl = TextEditingController();
  final TextEditingController _amountCtrl = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  String _vatType = 'Standard 15%'; // Standard 15%, Zero-Rated 0%, Exempt
  String _paymentMethod = 'Cash'; // Cash, Bank Transfer, Credit / Note Receivable
  bool _applyWht = false; // 3% WHT deducted by customer

  double _vatAmount = 0.0;
  double _whtAmount = 0.0;
  double _netReceivable = 0.0;

  List<Map<String, dynamic>> _salesList = [];
  List<Map<String, dynamic>> _savedCustomers = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);
    final db = await _dbHelper.database;
    try {
      _salesList = await db.query('sales', orderBy: 'id DESC');
    } catch (_) {
      _salesList = [];
    }
    try {
      _savedCustomers = await db.query('customers', orderBy: 'name ASC');
    } catch (_) {
      _savedCustomers = [];
    }
    setState(() => _isLoading = false);
  }

  void _calculateTaxes() {
    double amount = double.tryParse(_amountCtrl.text) ?? 0.0;
    _vatAmount = (_vatType == 'Standard 15%') ? amount * 0.15 : 0.0;
    _whtAmount = _applyWht ? amount * 0.03 : 0.0;
    _netReceivable = (amount + _vatAmount) - _whtAmount;
    setState(() {});
  }

    Future<void> _saveSale() async {
    if (!_formKey.currentState!.validate()) return;

    double amount = double.parse(_amountCtrl.text);
    String dateStr =
        '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';

    final db = await _dbHelper.database;
    await db.insert('sales', {
      'date': dateStr,
      'customer_name': _customerNameCtrl.text.trim(),
      'customer_tin': _tinCtrl.text.trim(),
      'invoice_no': _invoiceNoCtrl.text.trim(),
      'amount': amount,
      'vat_type': _vatType,
      'vat_amount': _vatAmount,
      'wht_amount': _whtAmount,
      'total_amount': _netReceivable,
      'payment_method': _paymentMethod,
    });

    _customerNameCtrl.clear();
    _tinCtrl.clear();
    _invoiceNoCtrl.clear();
    _amountCtrl.clear();
    setState(() {
      _applyWht = false;
      _vatAmount = 0.0;
      _whtAmount = 0.0;
      _netReceivable = 0.0;
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ሽያጩ በተሳካ ሁኔታ ተመዝግቧል!'),
          backgroundColor: Colors.green,
        ),
      );
    }
    _loadInitialData();
  }

  Future<void> _deleteSale(int id) async {
    final db = await _dbHelper.database;
    await db.delete('sales', where: 'id = ?', whereArgs: [id]);
    _loadInitialData();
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
        title: const Text('Peachtree Sales / Invoicing'),
        backgroundColor: const Color(0xFF004D40),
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
                        'Customer Sales Invoice (ሽያጭ መመዝገቢያ)',
                        style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold, color: Color(0xFF004D40)),
                      ),
                      const Divider(),
                      Row(
                        children: [
                          Expanded(child: Text('Invoice Date: $dateStr', style: const TextStyle(fontWeight: FontWeight.w600))),
                          TextButton.icon(
                            onPressed: _pickDate,
                            icon: const Icon(Icons.calendar_today, size: 18),
                            label: const Text('Select Date'),
                          ),
                        ],
                      ),
                      if (_savedCustomers.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        DropdownButtonFormField<Map<String, dynamic>>(
                          decoration: const InputDecoration(
                            labelText: 'Select Saved Customer (ከMaintain ይምረጡ)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: _savedCustomers
                              .map((c) => DropdownMenuItem(
                                    value: c,
                                    child: Text('${c['name']} (${c['customer_id']})'),
                                  ))
                              .toList(),
                          onChanged: (cust) {
                            if (cust != null) {
                              setState(() {
                                _customerNameCtrl.text = (cust['name'] as String?) ?? '';
                                _tinCtrl.text = (cust['tin_no'] as String?) ?? '';
                              });
                            }
                          },
                        ),
                      ],
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _customerNameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Customer Name (የደንበኛ ስም) *',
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
                              controller: _tinCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Customer TIN No',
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
                                labelText: 'Invoice / FS No',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                                            const SizedBox(height: 10),
                      TextFormField(
                        controller: _amountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Pre-VAT Sales Amount (ETB) *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (_) => _calculateTaxes(),
                        validator: (v) => (double.tryParse(v ?? '') == null || double.parse(v!) <= 0)
                            ? 'Enter valid amount'
                            : null,
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: _vatType,
                        decoration: const InputDecoration(
                          labelText: 'VAT Category',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: ['Standard 15%', 'Zero-Rated 0%', 'Exempt']
                            .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            _vatType = v;
                            _calculateTaxes();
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
                        items: ['Cash', 'Bank Transfer', 'Credit / Note Receivable']
                            .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _paymentMethod = v);
                        },
                      ),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Customer Deducted 3% WHT?', style: TextStyle(fontSize: 13.5)),
                        subtitle: const Text('3% Withholding Tax Receivable', style: TextStyle(fontSize: 11.5)),
                        value: _applyWht,
                        onChanged: (val) {
                          _applyWht = val ?? false;
                          _calculateTaxes();
                        },
                      ),
                      const Divider(),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.teal.shade50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Output VAT (15%):'),
                                Text('${_vatAmount.toStringAsFixed(2)} ETB', style: const TextStyle(fontWeight: FontWeight.bold)),
                              ],
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('3% WHT Receivable:'),
                                Text('-${_whtAmount.toStringAsFixed(2)} ETB', style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.bold)),
                              ],
                            ),
                            const Divider(),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Net Invoice Total:', style: TextStyle(fontWeight: FontWeight.bold)),
                                Text('${_netReceivable.toStringAsFixed(2)} ETB', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.teal.shade900)),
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
                            backgroundColor: const Color(0xFF004D40),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: _saveSale,
                          icon: const Icon(Icons.save),
                          label: const Text('Post Sales Invoice'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Posted Sales Invoices', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _salesList.isEmpty
                    ? const Center(child: Text('No sales invoices posted yet.'))
                    : ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _salesList.length,
                        itemBuilder: (ctx, i) {
                          final item = _salesList[i];
                          return Card(
                            child: ListTile(
                              title: Text('${item['customer_name']} (${item['payment_method']})', style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text('Date: ${item['date']} | ${item['vat_type']}\nVAT: ${(item['vat_amount'] as num).toStringAsFixed(2)} | WHT: ${(item['wht_amount'] as num).toStringAsFixed(2)}'),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text('${(item['total_amount'] as num).toStringAsFixed(2)}\nETB', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.teal)),
                                  IconButton(
                                    icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                                    onPressed: () => _deleteSale(item['id'] as int),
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


                      
