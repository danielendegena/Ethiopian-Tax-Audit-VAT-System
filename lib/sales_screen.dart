import 'package:flutter/material.dart';
import 'database_helper.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key});

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  List<Map<String, dynamic>> _sales = [];
  List<Map<String, dynamic>> _customers = [];
  List<Map<String, dynamic>> _inventory = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final db = await _dbHelper.database;
    final salesList = await db.query(
      'transactions',
      where: "trans_type = 'Sale'",
      orderBy: 'date DESC, id DESC',
    );
    final custList = await db.query(
      'parties',
      where: "party_type = 'Customer'",
      orderBy: 'name ASC',
    );
    final invList = await db.query(
      'inventory',
      orderBy: 'description ASC',
    );

    setState(() {
      _sales = salesList;
      _customers = custList;
      _inventory = invList;
    });
  }
   Future<Map<String, dynamic>?> _showQuickAddCustomerDialog() async {
    final nameCtrl = TextEditingController();
    final tinCtrl = TextEditingController();
    final addrCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();

    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Quick Add New Customer'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Customer Name *',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: tinCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'TIN Number',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: addrCtrl,
                decoration: const InputDecoration(
                  labelText: 'Address',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                decoration: const InputDecoration(
                  labelText: 'Phone',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, null),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              final db = await _dbHelper.database;
              final newCust = {
                'party_type': 'Customer',
                'name': nameCtrl.text.trim(),
                'tin': tinCtrl.text.trim(),
                'address': addrCtrl.text.trim(),
                'phone': phoneCtrl.text.trim(),
                'credit_limit': 0.0,
                'has_valid_license': 1,
              };
              final id = await db.insert('parties', newCust);
              newCust['id'] = id;
              await _loadData();
              if (context.mounted) Navigator.pop(context, newCust);
            },
            child: const Text('Save & Select'),
          ),
        ],
      ),
    );
  }
    void _showSalesDialog([Map<String, dynamic>? existing]) {
    final dateCtrl = TextEditingController(
      text: existing?['date'] ?? DateTime.now().toIso8601String().split('T').first,
    );
    final refCtrl = TextEditingController(
      text: existing?['reference_no'] ?? 'FS-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
    );
    final custNameCtrl = TextEditingController(text: existing?['party_name'] ?? '');
    final custTinCtrl = TextEditingController(text: existing?['party_tin'] ?? '');
    final descCtrl = TextEditingController(text: existing?['description'] ?? '');
    final qtyCtrl = TextEditingController(text: (existing?['quantity'] ?? 1).toString());
    final priceCtrl = TextEditingController(text: (existing?['unit_price'] ?? 0).toString());

    String selectedCustomerMode = _customers.any((c) => c['name'] == existing?['party_name'])
        ? existing!['party_name'].toString()
        : (_customers.isNotEmpty && existing == null ? _customers.first['name'].toString() : 'NEW_MANUAL');

    if (existing == null && _customers.isNotEmpty) {
      custNameCtrl.text = _customers.first['name'].toString();
      custTinCtrl.text = (_customers.first['tin'] ?? '').toString();
    }

    String itemCategory = existing?['item_category'] ?? 'Inventory';
    String selectedItemCode = 'CUSTOM';
    if (existing == null && _inventory.isNotEmpty) {
      selectedItemCode = _inventory.first['item_code'].toString();
      descCtrl.text = _inventory.first['description'].toString();
      priceCtrl.text = _inventory.first['selling_price'].toString();
    }

    String vatType = existing?['vat_type'] ?? '15% Standard';
    bool apply3PercentWht = ((existing?['wht_rate'] ?? 0) as num) > 0;
    String paymentMethod = existing?['payment_method'] ?? 'Cash / Bank';

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final qty = double.tryParse(qtyCtrl.text) ?? 0.0;
          final unitPrice = double.tryParse(priceCtrl.text) ?? 0.0;
          final subtotal = qty * unitPrice;
          final vatAmt = vatType == '15% Standard' ? subtotal * 0.15 : 0.0;
          final whtAmt = apply3PercentWht ? subtotal * 0.03 : 0.0;
          final netTotal = subtotal + vatAmt - whtAmt;

          return AlertDialog(
            title: Text(existing == null ? 'Record Sales Invoice' : 'Edit Sales Invoice'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: dateCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Date (YYYY-MM-DD)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: refCtrl,
                          decoration: const InputDecoration(
                            labelText: 'FS / Receipt No.',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: selectedCustomerMode,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Select Customer (Maintain)',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            ..._customers.map((c) => DropdownMenuItem<String>(
                                  value: c['name'].toString(),
                                  child: Text('${c['name']} (${c['tin'] ?? 'No TIN'})'),
                                )),
                            const DropdownMenuItem<String>(
                              value: 'NEW_MANUAL',
                              child: Text('-- Walk-in / Manual Customer --'),
                            ),
                          ],
                          onChanged: (val) {
                            if (val != null) {
                              setDialogState(() {
                                selectedCustomerMode = val;
                                if (val != 'NEW_MANUAL') {
                                  final c = _customers.firstWhere((e) => e['name'] == val);
                                  custNameCtrl.text = c['name'].toString();
                                  custTinCtrl.text = (c['tin'] ?? '').toString();
                                } else {
                                  custNameCtrl.clear();
                                  custTinCtrl.clear();
                                }
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton.filled(
                        tooltip: 'Add & Save New Customer',
                        icon: const Icon(Icons.person_add),
                        onPressed: () async {
                          final added = await _showQuickAddCustomerDialog();
                          if (added != null) {
                            setDialogState(() {
                              selectedCustomerMode = added['name'].toString();
                              custNameCtrl.text = added['name'].toString();
                              custTinCtrl.text = (added['tin'] ?? '').toString();
                            });
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: custNameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Customer Name *',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: custTinCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Customer TIN',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: itemCategory,
                    decoration: const InputDecoration(
                      labelText: 'Sale Item Type',
                      border: OutlineInputBorder(),
                    ),
                    items: ['Inventory', 'Fixed Asset / Capital Good', 'Service / Other']
                        .map((cat) => DropdownMenuItem(value: cat, child: Text(cat)))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setDialogState(() => itemCategory = val);
                    },
                  ),
                  const SizedBox(height: 10),
                  if (itemCategory == 'Inventory' && _inventory.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: DropdownButtonFormField<String>(
                        value: selectedItemCode,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Select Item (from Maintain Inventory)',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          ..._inventory.map((inv) => DropdownMenuItem<String>(
                                value: inv['item_code'].toString(),
                                child: Text('${inv['item_code']} - ${inv['description']} (Stock: ${inv['qty_on_hand']})'),
                              )),
                          const DropdownMenuItem<String>(
                            value: 'CUSTOM',
                            child: Text('-- Type New / Custom Item Description --'),
                          ),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() {
                              selectedItemCode = val;
                              if (val != 'CUSTOM') {
                                final item = _inventory.firstWhere((i) => i['item_code'] == val);
                                descCtrl.text = item['description'].toString();
                                priceCtrl.text = item['selling_price'].toString();
                                vatType = (item['vat_type'] ?? '15% Standard').toString();
                              }
                            });
                          }
                        },
                      ),
                    ),
                                    TextField(
                    controller: descCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Item / Capital Good Description *',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: qtyCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setDialogState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Quantity',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: priceCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setDialogState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Unit Price (ETB)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: vatType,
                          decoration: const InputDecoration(
                            labelText: 'VAT Category',
                            border: OutlineInputBorder(),
                          ),
                          items: ['15% Standard', '0% Zero-Rated', 'Exempt']
                              .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                              .toList(),
                          onChanged: (val) {
                            if (val != null) setDialogState(() => vatType = val);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: paymentMethod,
                          decoration: const InputDecoration(
                            labelText: 'Payment / AR',
                            border: OutlineInputBorder(),
                          ),
                          items: ['Cash / Bank', 'Accounts Receivable (Credit)', 'Note Receivable']
                              .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                              .toList(),
                          onChanged: (val) {
                            if (val != null) setDialogState(() => paymentMethod = val);
                          },
                        ),
                      ),
                    ],
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Customer Withheld 3% WHT (Supply > 20k / Service > 10k)'),
                    value: apply3PercentWht,
                    onChanged: (val) => setDialogState(() => apply3PercentWht = val ?? false),
                  ),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Subtotal: ${subtotal.toStringAsFixed(2)} | VAT: ${vatAmt.toStringAsFixed(2)} | WHT: -${whtAmt.toStringAsFixed(2)}\n'
                      'Net Receivable / Cash: ${netTotal.toStringAsFixed(2)} ETB',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () async {
                  if (descCtrl.text.trim().isEmpty) return;
                  final db = await _dbHelper.database;
                  final data = {
                    'trans_type': 'Sale',
                    'date': dateCtrl.text.trim(),
                    'reference_no': refCtrl.text.trim(),
                    'party_name': custNameCtrl.text.trim().isEmpty ? 'Walk-in Customer' : custNameCtrl.text.trim(),
                    'party_tin': custTinCtrl.text.trim(),
                    'item_category': itemCategory,
                    'description': descCtrl.text.trim(),
                    'quantity': qty,
                    'unit_price': unitPrice,
                    'subtotal': subtotal,
                    'vat_type': vatType,
                    'vat_amount': vatAmt,
                    'wht_rate': apply3PercentWht ? 3.0 : 0.0,
                    'wht_amount': whtAmt,
                    'total_amount': netTotal,
                    'payment_method': paymentMethod,
                  };

                  if (existing == null) {
                    await db.insert('transactions', data);
                    // Reduce inventory stock if selected from Maintain Inventory
                    if (itemCategory == 'Inventory' && selectedItemCode != 'CUSTOM') {
                      final invItem = _inventory.firstWhere((i) => i['item_code'] == selectedItemCode);
                      final newQty = ((invItem['qty_on_hand'] as num?)?.toDouble() ?? 0.0) - qty;
                      final unitCost = (invItem['unit_cost'] as num?)?.toDouble() ?? 0.0;
                      await db.update(
                        'inventory',
                        {
                          'qty_on_hand': newQty < 0 ? 0 : newQty,
                          'on_hand_amount': (newQty < 0 ? 0 : newQty) * unitCost,
                        },
                        where: 'id = ?',
                        whereArgs: [invItem['id']],
                      );
                    }
                  } else {
                    await db.update('transactions', data, where: 'id = ?', whereArgs: [existing['id']]);
                  }

                  if (context.mounted) Navigator.pop(context);
                  _loadData();
                },
                child: const Text('Save Sale'),
              ),
            ],
          );
        },
      ),
    );
  }
    Future<void> _deleteSale(int id) async {
    final db = await _dbHelper.database;
    await db.delete('transactions', where: 'id = ?', whereArgs: [id]);
    _loadData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sales & Invoicing (VAT & WHT)')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showSalesDialog(),
        icon: const Icon(Icons.add),
        label: const Text('New Sale Invoice'),
      ),
      body: _sales.isEmpty
          ? const Center(child: Text('No sales invoices recorded yet.'))
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _sales.length,
              itemBuilder: (context, index) {
                final s = _sales[index];
                return Card(
                  child: ListTile(
                    title: Text(
                      '${s['reference_no']} - ${s['party_name']} (${s['item_category']})',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      'Date: ${s['date']} | Item: ${s['description']} (Qty: ${s['quantity']})\n'
                      'Sub: ${s['subtotal']} | VAT: ${s['vat_amount']} | WHT: ${s['wht_amount']} | Net: ${s['total_amount']} ETB',
                    ),
                    isThreeLine: true,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit, color: Colors.blue),
                          onPressed: () => _showSalesDialog(s),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () => _deleteSale(s['id']),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

  
                
  
  
