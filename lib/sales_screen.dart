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

  final TextEditingController _customerNameController = TextEditingController();
  final TextEditingController _tinController = TextEditingController();
  final TextEditingController _invoiceNoController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  String _vatType = 'Standard 15%'; // Standard 15%, Zero-Rated 0%, Exempt
  String _paymentMethod = 'Cash'; // Cash, Bank Transfer, Credit / Note Receivable
  bool _applyWht = false; // 3% Withholding Tax deducted by customer

  double _vatAmount = 0.0;
  double _whtAmount = 0.0;
  double _netReceivable = 0.0;

  List<Map<String, dynamic>> _salesList = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSales();
  }

  void _calculateTaxes() {
    double amount = double.tryParse(_amountController.text) ?? 0.0;

    // 1. VAT Calculation
    if (_vatType == 'Standard 15%') {
      _vatAmount = amount * 0.15;
    } else {
      _vatAmount = 0.0;
    }

    // 2. Withholding Tax (3% WHT on pre-VAT amount if applicable)
    if (_applyWht) {
      _whtAmount = amount * 0.03;
    } else {
      _whtAmount = 0.0;
    }

    // 3. Net Amount Received / Note Receivable
    _netReceivable = (amount + _vatAmount) - _whtAmount;
    setState(() {});
  }

  Future<void> _loadSales() async {
    setState(() => _isLoading = true);
    final db = await _dbHelper.database;
    try {
      final data = await db.query('sales', orderBy: 'id DESC');
      setState(() {
        _salesList = data;
      });
    } catch (_) {
      setState(() {
        _salesList = [];
      });
    }
    setState(() => _isLoading = false);
  }

  Future<void> _saveSale() async {
    if (!_formKey.currentState!.validate()) return;

    double amount = double.parse(_amountController.text);
    String formattedDate =
        '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';

    final db = await _dbHelper.database;
    await db.insert('sales', {
      'date': formattedDate,
      'customer_name': _customerNameController.text.trim(),
      'customer_tin': _tinController.text.trim(),
      'invoice_no': _invoiceNoController.text.trim(),
      'amount': amount,
      'vat_type': _vatType,
      'vat_amount': _vatAmount,
      'wht_amount': _whtAmount,
      'total_amount': _netReceivable,
      'payment_method': _paymentMethod,
    });

    _customerNameController.clear();
    _tinController.clear();
    _invoiceNoController.clear();
    _amountController.clear();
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
    _loadSales();
  }

  Future<void> _deleteSale(int id) async {
    final db = await _dbHelper.database;
    await db.delete('sales', where: 'id = ?', whereArgs: [id]);
    _loadSales();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    String dateStr =
        '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';

    return Scaffold(
      appBar: AppBar(
        title: const Text('የሽያጭ መመዝገቢያ (Sales & VAT)'),
        backgroundColor: Colors.teal.shade800,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Sales Entry Form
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
                        'አዲስ ሽያጭ ይመዝግቡ',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.teal,
                        ),
                      ),
                      const Divider(),
                      Row(
                        children: [
                          Expanded(
                            child: Text('ቀን: $dateStr',
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                          ),
                          TextButton.icon(
                            onPressed: _pickDate,
                            icon: const Icon(Icons.calendar_today, size: 18),
                            label: const Text('ቀን ይምረጡ'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _customerNameController,
                        decoration: const InputDecoration(
                          labelText: 'የደንበኛ ስም (Customer Name)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'የደንበኛ ስም ያስገቡ' : null,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _tinController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'TIN ቁጥር (ካለ)',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: _invoiceNoController,
                              decoration: const InputDecoration(
                                labelText: 'የደረሰኝ ቁጥር (Invoice/FS No)',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _amountController,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'የሽያጭ መጠን ከVAT በፊት (Pre-VAT Amount ETB)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (_) => _calculateTaxes(),
                        validator: (v) {
                          if (v == null || v.isEmpty) return 'መጠን ያስገቡ';
                          if (double.tryParse(v) == null || double.parse(v) <= 0) {
                            return 'ትክክለኛ ቁጥር ያስገቡ';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: _vatType,
                        decoration: const InputDecoration(
                          labelText: 'የVAT አይነት (VAT Category)',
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
                          labelText: 'የክፍያ ሁኔታ (Payment Method)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: [
                          'Cash',
                          'Bank Transfer',
                          'Credit / Note Receivable'
                        ]
                            .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                            .toList(),
                        : ListView.builder(
shrinkWrap: true,
physics: const NeverScrollableScrollPhysics(),
itemCount: _salesList.length,
itemBuilder: (context, index) {
final item = _salesList[index];
return Card(
child: ListTile(
title: Text(
'${item['customer_name']} (${item['payment_method']})',
style: const TextStyle(
fontWeight: FontWeight.bold),
),
subtitle: Text(
'ቀን: ${item['date']} | ${item['vat_type']}\nVAT: ${(item['vat_amount'] as num).toStringAsFixed(2)} | WHT: ${(item['wht_amount'] as num).toStringAsFixed(2)}',
),
trailing: Row(
mainAxisSize: MainAxisSize.min,
children: [
Text(
'${(item['total_amount'] as num).toStringAsFixed(2)}\nETB',
textAlign: TextAlign.right,
style: const TextStyle(
fontWeight: FontWeight.bold,
color: Colors.teal),
),
IconButton(
icon: const Icon(Icons.delete,
color: Colors.red, size: 20),
onPressed: () =>
_deleteSale(item['id'] as int),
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
