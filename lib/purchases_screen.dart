import 'package:flutter/material.dart';
import 'database_helper.dart';

class PurchasesScreen extends StatefulWidget {
  const PurchasesScreen({super.key});

  @override
  State<PurchasesScreen> createState() => _PurchasesScreenState();
}

class _PurchasesScreenState extends State<PurchasesScreen> {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  List<Map<String, dynamic>> _purchases = [];
  List<Map<String, dynamic>> _vendors = [];
  List<Map<String, dynamic>> _inventory = [];
  List<Map<String, dynamic>> _expenseAccounts = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final db = await _dbHelper.database;
    final purList = await db.query(
      'transactions',
      where: "trans_type = 'Purchase'",
      orderBy: 'date DESC, id DESC',
    );
    final vendList = await db.query(
      'parties',
      where: "party_type = 'Vendor'",
      orderBy: 'name ASC',
    );
    final invList = await db.query(
      'inventory',
      orderBy: 'description ASC',
    );
    final accList = await db.query(
      'chart_of_accounts',
      orderBy: 'account_id ASC',
    );

    setState(() {
      _purchases = purList;
      _vendors = vendList;
      _inventory = invList;
      _expenseAccounts = accList;
    });
  }
    Future<Map<String, dynamic>?> _showQuickAddVendorDialog() async {
    final nameCtrl = TextEditingController();
    final tinCtrl = TextEditingController();
    final addrCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    bool hasValidLicense = true;

    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Quick Add New Vendor'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Vendor / Supplier Name *',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: tinCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Vendor TIN Number',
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
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Valid License & TIN'),
                  subtitle: Text(hasValidLicense ? '3% WHT Rate' : '30% WHT Penalty'),
                  value: hasValidLicense,
                  onChanged: (val) => setDialogState(() => hasValidLicense = val),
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
                final newVendor = {
                  'party_type': 'Vendor',
                  'name': nameCtrl.text.trim(),
                  'tin': tinCtrl.text.trim(),
                  'address': addrCtrl.text.trim(),
                  'phone': phoneCtrl.text.trim(),
                  'credit_limit': 0.0,
                  'has_valid_license': hasValidLicense ? 1 : 0,
                };
                final id = await db.insert('parties', newVendor);
                newVendor['id'] = id;
                await _loadData();
                if (context.mounted) Navigator.pop(context, newVendor);
              },
              child: const Text('Save & Select'),
            ),
          ],
        ),
      ),
    );
    }
    void _showPurchaseDialog([Map<String, dynamic>? existing]) {
    final dateCtrl = TextEditingController(
      text: existing?['date'] ?? DateTime.now().toIso8601String().split('T').first,
    );
    final refCtrl = TextEditingController(
      text: existing?['reference_no'] ?? 'PUR-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
    );
    final vendNameCtrl = TextEditingController(text: existing?['party_name'] ?? '');
    final vendTinCtrl = TextEditingController(text: existing?['party_tin'] ?? '');
    final descCtrl = TextEditingController(text: existing?['description'] ?? '');
    final qtyCtrl = TextEditingController(text: (existing?['quantity'] ?? 1).toString());
    final costCtrl = TextEditingController(text: (existing?['unit_price'] ?? 0).toString());

    String selectedVendorMode = _vendors.any((v) => v['name'] == existing?['party_name'])
        ? existing!['party_name'].toString()
        : (_vendors.isNotEmpty && existing == null ? _vendors.first['name'].toString() : 'NEW_MANUAL');

    double whtRate = ((existing?['wht_rate'] ?? 0) as num).toDouble();

    if (existing == null && _vendors.isNotEmpty) {
      vendNameCtrl.text = _vendors.first['name'].toString();
      vendTinCtrl.text = (_vendors.first['tin'] ?? '').toString();
    }

    String itemCategory = existing?['item_category'] ?? 'Inventory';
    if (!['Inventory', 'Operating Expense', 'Fixed Asset'].contains(itemCategory)) {
      itemCategory = 'Inventory';
    }

    String selectedItemCode = 'CUSTOM';
    if (existing == null && itemCategory == 'Inventory' && _inventory.isNotEmpty) {
      selectedItemCode = _inventory.first['item_code'].toString();
      descCtrl.text = _inventory.first['description'].toString();
      costCtrl.text = _inventory.first['unit_cost'].toString();
    }

    String selectedExpenseAcc = 'CUSTOM_EXP';
    String vatType = existing?['vat_type'] ?? '15% Standard';
    String paymentMethod = existing?['payment_method'] ?? 'Cash / Bank';

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final qty = double.tryParse(qtyCtrl.text) ?? 0.0;
          final unitCost = double.tryParse(costCtrl.text) ?? 0.0;
          final subtotal = qty * unitCost;
          final vatAmt = vatType == '15% Standard' ? subtotal * 0.15 : 0.0;
          final whtAmt = subtotal * (whtRate / 100.0);
          final netPayable = subtotal + vatAmt - whtAmt;

          return AlertDialog(
            title: Text(existing == null ? 'Record Purchase / Expense' : 'Edit Purchase / Expense'),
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
                            labelText: 'Invoice / Receipt No.',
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
                          value: selectedVendorMode,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Select Vendor (Maintain)',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            ..._vendors.map((v) => DropdownMenuItem<String>(
                                  value: v['name'].toString(),
                                  child: Text('${v['name']} (${v['tin'] ?? 'No TIN'})'),
                                )),
                            const DropdownMenuItem<String>(
                              value: 'NEW_MANUAL',
                              child: Text('-- Manual / One-Time Supplier --'),
                            ),
                          ],
                          onChanged: (val) {
                            if (val != null) {
                              setDialogState(() {
                                selectedVendorMode = val;
                                if (val != 'NEW_MANUAL') {
                                  final v = _vendors.firstWhere((e) => e['name'] == val);
                                  vendNameCtrl.text = v['name'].toString();
                                  vendTinCtrl.text = (v['tin'] ?? '').toString();
                                  if (whtRate > 0) {
                                    whtRate = ((v['has_valid_license'] ?? 1) == 1) ? 3.0 : 30.0;
                                  }
                                } else {
                                  vendNameCtrl.clear();
                                  vendTinCtrl.clear();
                                }
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton.filled(
                        tooltip: 'Add & Save New Vendor',
                        icon: const Icon(Icons.person_add),
                        onPressed: () async {
                          final added = await _showQuickAddVendorDialog();
                          if (added != null) {
                            setDialogState(() {
                              selectedVendorMode = added['name'].toString();
                              vendNameCtrl.text = added['name'].toString();
                              vendTinCtrl.text = (added['tin'] ?? '').toString();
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
                          controller: vendNameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Vendor Name *',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: vendTinCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Vendor TIN',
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
                      labelText: 'Purchase Category',
                      border: OutlineInputBorder(),
                    ),
                    items: ['Inventory', 'Operating Expense', 'Fixed Asset']
                        .map((cat) => DropdownMenuItem(value: cat, child: Text(cat)))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() {
                          itemCategory = val;
                          selectedItemCode = 'CUSTOM';
                          selectedExpenseAcc = 'CUSTOM_EXP';
                        });
                      }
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
                          labelText: 'Select Inventory Item (Maintain)',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          ..._inventory.map((inv) => DropdownMenuItem<String>(
                                value: inv['item_code'].toString(),
                                child: Text('${inv['item_code']} - ${inv['description']} (Stock: ${inv['qty_on_hand']})'),
                              )),
                          const DropdownMenuItem<String>(
                            value: 'CUSTOM',
                            child: Text('-- Type New / Unlisted Inventory Item --'),
                          ),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() {
                              selectedItemCode = val;
                              if (val != 'CUSTOM') {
                                final item = _inventory.firstWhere((i) => i['item_code'] == val);
                                descCtrl.text = item['description'].toString();
                                costCtrl.text = item['unit_cost'].toString();
                                vatType = (item['vat_type'] ?? '15% Standard').toString();
                              }
                            });
                          }
                        },
                      ),
                    ),
                  if (itemCategory == 'Operating Expense' && _expenseAccounts.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: DropdownButtonFormField<String>(
                        value: selectedExpenseAcc,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Select Operating Expense (Chart of Accounts)',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          ..._expenseAccounts.map((acc) => DropdownMenuItem<String>(
                                value: acc['account_id'].toString(),
                                child: Text('${acc['account_id']} - ${acc['description']}'),
                              )),
                          const DropdownMenuItem<String>(
                            value: 'CUSTOM_EXP',
                            child: Text('-- Type New Expense Description --'),
                          ),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() {
                              selectedExpenseAcc = val;
                              if (val != 'CUSTOM_EXP') {
                                final acc = _expenseAccounts.firstWhere((a) => a['account_id'] == val);
                                descCtrl.text = acc['description'].toString();
                              }
                            });
                          }
                        },
                      ),
                    ),
                                    TextField(
                    controller: descCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Item / Operating Expense / Asset Description *',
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
                          controller: costCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setDialogState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Unit Cost / Amount (ETB)',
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
                            labelText: 'Input VAT Type',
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
                        child: DropdownButtonFormField<double>(
                          value: whtRate,
                          decoration: const InputDecoration(
                            labelText: 'Withholding Tax',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(value: 0.0, child: Text('0% (No WHT)')),
                            DropdownMenuItem(value: 3.0, child: Text('3% WHT (Valid TIN)')),
                            DropdownMenuItem(value: 30.0, child: Text('30% WHT (No License)')),
                          ],
                          onChanged: (val) {
                            if (val != null) setDialogState(() => whtRate = val);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: paymentMethod,
                    decoration: const InputDecoration(
                      labelText: 'Payment / Payable Account',
                      border: OutlineInputBorder(),
                    ),
                    items: ['Cash / Bank', 'Accounts Payable (Credit)']
                        .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setDialogState(() => paymentMethod = val);
                    },
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Subtotal: ${subtotal.toStringAsFixed(2)} | Input VAT: ${vatAmt.toStringAsFixed(2)} | WHT: -${whtAmt.toStringAsFixed(2)}\n'
                      'Net Paid / Payable: ${netPayable.toStringAsFixed(2)} ETB',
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
                    'trans_type': 'Purchase',
                    'date': dateCtrl.text.trim(),
                    'reference_no': refCtrl.text.trim(),
                    'party_name': vendNameCtrl.text.trim().isEmpty ? 'Cash Supplier' : vendNameCtrl.text.trim(),
                    'party_tin': vendTinCtrl.text.trim(),
                    'item_category': itemCategory,
                    'description': descCtrl.text.trim(),
                    'quantity': qty,
                    'unit_price': unitCost,
                    'subtotal': subtotal,
                    'vat_type': vatType,
                    'vat_amount': vatAmt,
                    'wht_rate': whtRate,
                    'wht_amount': whtAmt,
                    'total_amount': netPayable,
                    'payment_method': paymentMethod,
                  };

                  if (existing == null) {
                    await db.insert('transactions', data);
                    if (itemCategory == 'Inventory' && selectedItemCode != 'CUSTOM') {
                      final invItem = _inventory.firstWhere((i) => i['item_code'] == selectedItemCode);
                      final newQty = ((invItem['qty_on_hand'] as num?)?.toDouble() ?? 0.0) + qty;
                      final prevAmt = (invItem['on_hand_amount'] as num?)?.toDouble() ?? 0.0;
                      await db.update(
                        'inventory',
                        {
                          'qty_on_hand': newQty,
                          'unit_cost': unitCost > 0 ? unitCost : invItem['unit_cost'],
                          'on_hand_amount': prevAmt + subtotal,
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
                child: const Text('Save Purchase'),
              ),
            ],
          );
        },
      ),
    );
    }
    Future<void> _deletePurchase(int id) async {
    final db = await _dbHelper.database;
    await db.delete('transactions', where: 'id = ?', whereArgs: [id]);
    _loadData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Purchases & Operating Expenses')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showPurchaseDialog(),
        icon: const Icon(Icons.add),
        label: const Text('New Purchase / Expense'),
      ),
      body: _purchases.isEmpty
          ? const Center(child: Text('No purchases or operating expenses recorded yet.'))
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _purchases.length,
              itemBuilder: (context, index) {
                final p = _purchases[index];
                return Card(
                  child: ListTile(
                    title: Text(
                      '${p['reference_no']} - ${p['party_name']} [${p['item_category']}]',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      'Date: ${p['date']} | ${p['description']} (Qty: ${p['quantity']})\n'
                      'Sub: ${p['subtotal']} | Input VAT: ${p['vat_amount']} | WHT (${p['wht_rate']}%): ${p['wht_amount']} | Net: ${p['total_amount']} ETB',
                    ),
                    isThreeLine: true,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit, color: Colors.blue),
                          onPressed: () => _showPurchaseDialog(p),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () => _deletePurchase(p['id']),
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
