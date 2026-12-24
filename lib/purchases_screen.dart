
import 'package:flutter/material.dart';
import 'database_helper.dart';

class PurchaseScreen extends StatefulWidget {
  const PurchaseScreen({super.key});

  @override
  State<PurchaseScreen> createState() => _PurchaseScreenState();
}

class _PurchaseScreenState extends State<PurchaseScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController supplierController =
      TextEditingController();
  final TextEditingController invoiceController =
      TextEditingController();
  final TextEditingController amountController =
      TextEditingController();
  final TextEditingController vatController =
      TextEditingController();
  final TextEditingController paidController =
      TextEditingController();

  DateTime purchaseDate = DateTime.now();

  bool isLoading = false;

  double get purchaseAmount =>
      double.tryParse(amountController.text) ?? 0;

  double get vatAmount =>
      double.tryParse(vatController.text) ?? 0;

  double get paidAmount =>
      double.tryParse(paidController.text) ?? 0;

  double get totalAmount => purchaseAmount + vatAmount;

  double get payableAmount =>
      totalAmount - paidAmount;

  @override
  void dispose() {
    supplierController.dispose();
    invoiceController.dispose();
    amountController.dispose();
    vatController.dispose();
    paidController.dispose();
    super.dispose();
  }

  Future<void> selectPurchaseDate() async {
    final DateTime? selected = await showDatePicker(
      context: context,
      initialDate: purchaseDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (selected != null) {
      setState(() {
        purchaseDate = selected;
      });
    }
  }

  void calculateVAT() {
    final amount =
        double.tryParse(amountController.text) ?? 0;

    setState(() {
      vatController.text = (amount * 0.15).toStringAsFixed(2);
    });
  }

  Future<void> savePurchase() async {
    if (!_formKey.currentState!.validate()) return;

    if (paidAmount > totalAmount) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Paid amount cannot exceed total purchase.'),
        ),
      );
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      final db = await DatabaseHelper.instance.database;

      await db.insert('purchases', {
        'supplier_name': supplierController.text.trim(),
        'invoice_number': invoiceController.text.trim(),
        'purchase_date': purchaseDate.toIso8601String(),
        'amount': purchaseAmount,
        'vat_amount': vatAmount,
        'total_amount': totalAmount,
        'paid_amount': paidAmount,
        'balance': payableAmount,
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Purchase saved successfully.'),
        ),
      );

      _clearForm();

    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Purchase saving error: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  void _clearForm() {
    supplierController.clear();
    invoiceController.clear();
    amountController.clear();
    vatController.clear();
    paidController.clear();

    setState(() {
      purchaseDate = DateTime.now();
    });
  }
  
  Widget buildTextField({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    bool number = false,
    bool requiredField = true,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: TextFormField(
        controller: controller,
        keyboardType: number
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        validator: (value) {
          if (requiredField &&
              (value == null || value.trim().isEmpty)) {
            return 'Please enter $label';
          }

          if (number && requiredField) {
            if (double.tryParse(value!) == null) {
              return 'Enter a valid number';
            }
          }

          return null;
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Purchase Management'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Purchase Registration',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 15),

              buildTextField(
                label: 'Supplier Name',
                controller: supplierController,
                icon: Icons.business,
              ),

              buildTextField(
                label: 'Invoice Number',
                controller: invoiceController,
                icon: Icons.receipt_long,
              ),

              Card(
                child: ListTile(
                  leading: const Icon(Icons.calendar_month),
                  title: const Text('Purchase Date'),
                  subtitle: Text(
                    '${purchaseDate.year}-'
                    '${purchaseDate.month.toString().padLeft(2, '0')}-'
                    '${purchaseDate.day.toString().padLeft(2, '0')}',
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.edit_calendar),
                    onPressed: selectPurchaseDate,
                  ),
                ),
              ),

              const SizedBox(height: 15),

              buildTextField(
                label: 'Purchase Amount',
                controller: amountController,
                icon: Icons.payments,
                number: true,
              ),

              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: calculateVAT,
                  icon: const Icon(Icons.calculate),
                  label: const Text('Calculate VAT 15%'),
                ),
              ),

              buildTextField(
                label: 'Input VAT (15%)',
                controller: vatController,
                icon: Icons.percent,
                number: true,
              ),

              buildTextField(
                label: 'Paid Amount',
                controller: paidController,
                icon: Icons.account_balance_wallet,
                number: true,
              ),

              const SizedBox(height: 20),

              Card(
                color: Colors.blue.withValues(alpha: 0.08),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _summaryRow(
                        'Purchase Amount',
                        purchaseAmount,
                      ),
                      _summaryRow(
                        'Input VAT',
                        vatAmount,
                      ),
                      const Divider(),
                      _summaryRow(
                        'Total Purchase',
                        totalAmount,
                        bold: true,
                      ),
                      _summaryRow(
                        'Paid Amount',
                        paidAmount,
                      ),
                      const Divider(),
                      _summaryRow(
                        'Accounts Payable',
                        payableAmount,
                        bold: true,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: isLoading ? null : savePurchase,
                  icon: isLoading
                      ? const CircularProgressIndicator()
                      : const Icon(Icons.save),
                  label: Text(
                    isLoading ? 'Saving...' : 'SAVE PURCHASE',
                  ),
                ),
              ),

              const SizedBox(height: 12),

              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _clearForm,
                  icon: const Icon(Icons.refresh),
                  label: const Text('CLEAR FORM'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summaryRow(
    String label,
    double amount, {
    bool bold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight:
                  bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            amount.toStringAsFixed(2),
            style: TextStyle(
              fontWeight:
                  bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}
