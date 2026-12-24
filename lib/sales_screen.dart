
import 'package:flutter/material.dart';
import 'database_helper.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key});

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  final _formKey = GlobalKey<FormState>();

  final _invoiceController = TextEditingController();
  final _dateController = TextEditingController(
    text: DateTime.now().toIso8601String().substring(0, 10),
  );
  final _customerController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _amountController = TextEditingController();

  bool _hasVat = true;
  bool _isCashSale = true;
  bool _saving = false;

  static const double vatRate = 0.15;

  double get _baseAmount =>
      double.tryParse(_amountController.text.trim()) ?? 0;

  double get _vatAmount => _hasVat ? _baseAmount * vatRate : 0;

  double get _totalAmount => _baseAmount + _vatAmount;

  String _money(double value) => value.toStringAsFixed(2);

  @override
  void dispose() {
    _invoiceController.dispose();
    _dateController.dispose();
    _customerController.dispose();
    _descriptionController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sales Management'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Sales Invoice',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),

                TextFormField(
                  controller: _invoiceController,
                  decoration: const InputDecoration(
                    labelText: 'Invoice Number',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.receipt_long),
                  ),
                  validator: (value) =>
                      value == null || value.trim().isEmpty
                          ? 'Enter invoice number'
                          : null,
                ),
                const SizedBox(height: 12),

                TextFormField(
                  controller: _dateController,
                  decoration: const InputDecoration(
                    labelText: 'Invoice Date (YYYY-MM-DD)',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.calendar_today),
                  ),
                  validator: (value) =>
                      value == null || value.trim().isEmpty
                          ? 'Enter invoice date'
                          : null,
                ),
                const SizedBox(height: 12),

                TextFormField(
                  controller: _customerController,
                  decoration: const InputDecoration(
                    labelText: 'Customer Name',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.person),
                  ),
                  validator: (value) =>
                      value == null || value.trim().isEmpty
                          ? 'Enter customer name'
                          : null,
                ),
                const SizedBox(height: 12),

                TextFormField(
                  controller: _descriptionController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Sales Description',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.description),
                  ),
                  validator: (value) =>
                      value == null || value.trim().isEmpty
                          ? 'Enter sales description'
                          : null,
                ),
                const SizedBox(height: 12),

                TextFormField(
                  controller: _amountController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Sales Amount Before VAT (Birr)',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.payments),
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: (value) {
                    final amount = double.tryParse(value?.trim() ?? '');
                    if (amount == null || amount <= 0) {
                      return 'Enter a valid amount greater than zero';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),

                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('VAT Applicable (15%)'),
                  value: _hasVat,
                  onChanged: (value) {
                    setState(() => _hasVat = value);
                  },
                ),

                const Divider(),

                RadioListTile<bool>(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Cash Sale'),
                  value: true,
                  groupValue: _isCashSale,
                  onChanged: (value) {
                    setState(() => _isCashSale = value ?? true);
                  },
                ),
                RadioListTile<bool>(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Credit Sale'),
                  value: false,
                  groupValue: _isCashSale,
                  onChanged: (value) {
                    setState(() => _isCashSale = value ?? true);
                  },
                ),

                const SizedBox(height: 12),

                _summaryRow('Sales Amount', _baseAmount),
                _summaryRow('VAT Amount', _vatAmount),
                const Divider(thickness: 1.5),
                _summaryRow(
                  'Total Invoice Amount',
                  _totalAmount,
                  bold: true,
                ),

                const SizedBox(height: 20),

                ElevatedButton.icon(
                  onPressed: _saving ? null : _saveSale,
                  icon: const Icon(Icons.save),
                  label: Text(
                    _saving ? 'Saving...' : 'SAVE SALES INVOICE',
                  ),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _summaryRow(
    String title,
    double amount, {
    bool bold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            'Br ${_money(amount)}',
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
  
  Future<void> _saveSale() async {
    if (!_formKey.currentState!.validate()) return;

    final parsedDate = DateTime.tryParse(_dateController.text.trim());
    if (parsedDate == null) {
      _showMessage('Invalid date. Use YYYY-MM-DD.');
      return;
    }

    final amount = _baseAmount;
    final vat = _vatAmount;
    final total = _totalAmount;

    setState(() => _saving = true);

    try {
      final dbHelper = DatabaseHelper.instance;

      // 1. Save the sales source document.
      await dbHelper.saveSourceDocument(
        sourceType: 'Sales',
        referenceNo: _invoiceController.text.trim(),
        documentDate: _dateController.text.trim(),
        partyName: _customerController.text.trim(),
        description: _descriptionController.text.trim(),
        totalAmount: total,
        vatAmount: vat,
        status: 'Posted',
      );

      // 2. Debit Cash or Accounts Receivable.
      // Confirm these codes against your Chart of Accounts.
      await dbHelper.postJournalLine(
        date: _dateController.text.trim(),
        referenceNo: _invoiceController.text.trim(),
        accountCode: _isCashSale ? '1000' : '1100',
        description: _isCashSale
            ? 'Cash sales - ${_customerController.text.trim()}'
            : 'Credit sales - ${_customerController.text.trim()}',
        debit: total,
        credit: 0,
        sourceType: 'Sales',
      );

      // 3. Credit Sales Revenue.
      await dbHelper.postJournalLine(
        date: _dateController.text.trim(),
        referenceNo: _invoiceController.text.trim(),
        accountCode: '4000',
        description: 'Sales Revenue - ${_invoiceController.text.trim()}',
        debit: 0,
        credit: amount,
        sourceType: 'Sales',
      );

      // 4. Credit VAT Payable when VAT applies.
      if (vat > 0) {
        await dbHelper.postJournalLine(
          date: _dateController.text.trim(),
          referenceNo: _invoiceController.text.trim(),
          accountCode: '2200',
          description: 'Output VAT - ${_invoiceController.text.trim()}',
          debit: 0,
          credit: vat,
          sourceType: 'Sales',
        );
      }

      if (!mounted) return;

      _showMessage('Sales invoice saved successfully.');

      setState(() {
        _invoiceController.clear();
        _customerController.clear();
        _descriptionController.clear();
        _amountController.clear();
        _dateController.text =
            DateTime.now().toIso8601String().substring(0, 10);
        _hasVat = true;
        _isCashSale = true;
      });
    } catch (e) {
      _showMessage('Error saving sales invoice: $e');
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }
}
