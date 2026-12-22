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
      text: existing?['reference_no'] ??
          'PUR-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
    );
    final descCtrl = TextEditingController(
      text: existing?['description'] ?? '',
    );
    final qtyCtrl = TextEditingController(
      text: (existing?['quantity'] ?? 1).toString(),
    );
    final amountCtrl = TextEditingController(
      text: (existing?['base_amount'] ?? '').toString(),
    );

    int? selectedVendorId = existing?['party_id'];
    int? selectedInventoryId = existing?['inventory_id'];
    String selectedAccountId = existing?['account_id'] ??
        (_expenseAccounts.isNotEmpty
            ? _expenseAccounts.first['account_id'].toString()
            : '5000');

    String purchaseCategory =
        existing?['inventory_id'] != null ? 'Inventory' : 'Expense';
    String vatType = existing?['vat_type'] ?? 'Standard 15%';
    String whtMode = '3% WHT';
    String paymentMethod = existing?['payment_method'] ?? 'Cash';

    if (existing != null) {
      final base = (existing['base_amount'] as num?)?.toDouble() ?? 0.0;
      final wht = (existing['wht_amount'] as num?)?.toDouble() ?? 0.0;
      if (wht <= 0) {
        whtMode = 'None';
      } else if (base > 0 && (wht / base) > 0.15) {
        whtMode = '30% WHT';
      } else {
        whtMode = '3% WHT';
      }
    }

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final double baseAmt = double.tryParse(amountCtrl.text) ?? 0.0;
          final double vatAmt =
              vatType == 'Standard 15%' ? baseAmt * 0.15 : 0.0;
          final double whtAmt = whtMode == '3% WHT'
              ? baseAmt * 0.03
              : (whtMode == '30% WHT' ? baseAmt * 0.30 : 0.0);
          final double netTotal = (baseAmt + vatAmt) - whtAmt;

          return AlertDialog(
            title: Text(existing == null ? 'Record Purchase' : 'Edit Purchase'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value: _vendors.any((v) => v['id'] == selectedVendorId)
                              ? selectedVendorId
                              : null,
                          decoration: const InputDecoration(
                            labelText: 'Select Vendor *',
                            border: OutlineInputBorder(),
                          ),
                          items: _vendors
                              .map((v) => DropdownMenuItem<int>(
                                    value: v['id'] as int,
                                    child: Text(
                                        '${v['name']} (${v['tin'] ?? 'No TIN'})'),
                                  ))
                              .toList(),
                          onChanged: (val) {
                            setDialogState(() {
                              selectedVendorId = val;
                              final v =
                                  _vendors.firstWhere((e) => e['id'] == val);
                              final hasLic =
                                  (v['has_valid_license'] ?? 1) == 1;
                              whtMode = hasLic ? '3% WHT' : '30% WHT';
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        icon: const Icon(Icons.person_add),
                        tooltip: 'Quick Add Vendor',
                        onPressed: () async {
                          final added = await _showQuickAddVendorDialog();
                          if (added != null) {
                            setDialogState(() {
                              selectedVendorId = added['id'] as int;
                              final hasLic =
                                  (added['has_valid_license'] ?? 1) == 1;
                              whtMode = hasLic ? '3% WHT' : '30% WHT';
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
                            labelText: 'Invoice / Ref No.',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                                    const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: purchaseCategory,
                    decoration: const InputDecoration(
                      labelText: 'Purchase Type',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                          value: 'Inventory', child: Text('Inventory Stock')),
                      DropdownMenuItem(
                          value: 'Expense', child: Text('Operating Expense')),
                    ],
                    onChanged: (val) =>
                        setDialogState(() => purchaseCategory = val!),
                  ),
                  const SizedBox(height: 10),
                  if (purchaseCategory == 'Inventory') ...[
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: DropdownButtonFormField<int>(
                            value: _inventory.any(
                                    (i) => i['id'] == selectedInventoryId)
                                ? selectedInventoryId
                                : null,
                            decoration: const InputDecoration(
                              labelText: 'Inventory Item',
                              border: OutlineInputBorder(),
                            ),
                            items: _inventory
                                .map((item) => DropdownMenuItem<int>(
                                      value: item['id'] as int,
                                      child: Text(
                                        '${item['description']} (Qty: ${item['quantity'] ?? 0})',
                                      ),
                                    ))
                                .toList(),
                            onChanged: (val) {
                              setDialogState(() {
                                selectedInventoryId = val;
                                final item = _inventory
                                    .firstWhere((i) => i['id'] == val);
                                descCtrl.text =
                                    item['description']?.toString() ?? '';
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: qtyCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Qty',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ] else ...[
                    DropdownButtonFormField<String>(
                      value: _expenseAccounts.any((a) =>
                              a['account_id'].toString() == selectedAccountId)
                          ? selectedAccountId
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Account (Chart of Accounts)',
                        border: OutlineInputBorder(),
                      ),
                      items: _expenseAccounts
                          .map((acc) => DropdownMenuItem<String>(
                                value: acc['account_id'].toString(),
                                child: Text(
                                    '${acc['account_id']} - ${acc['account_name'] ?? acc['description'] ?? ''}'),
                              ))
                          .toList(),
                      onChanged: (val) =>
                          setDialogState(() => selectedAccountId = val!),
                    ),
                    const SizedBox(height: 10),
                  ],
                  TextField(
                    controller: descCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: amountCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Base Amount (Before VAT) *',
                      border: OutlineInputBorder(),
                      prefixText: 'ETB ',
                    ),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: vatType,
                          decoration: const InputDecoration(
                            labelText: 'Input VAT',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(
                                value: 'Standard 15%', child: Text('15% VAT')),
                            DropdownMenuItem(
                                value: 'Zero Rated 0%', child: Text('0% VAT')),
                            DropdownMenuItem(
                                value: 'Exempt', child: Text('Exempt')),
                          ],
                          onChanged: (val) =>
                              setDialogState(() => vatType = val!),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: whtMode,
                          decoration: const InputDecoration(
                            labelText: 'WHT Rate',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(
                                value: 'None', child: Text('None (0%)')),
                            DropdownMenuItem(
                                value: '3% WHT', child: Text('3% WHT')),
                            DropdownMenuItem(
                                value: '30% WHT', child: Text('30% WHT')),
                          ],
                          onChanged: (val) =>
                              setDialogState(() => whtMode = val!),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: paymentMethod,
                    decoration: const InputDecoration(
                      labelText: 'Payment Method',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                      DropdownMenuItem(
                          value: 'Bank Transfer',
                          child: Text('Bank Transfer')),
                      DropdownMenuItem(
                          value: 'Credit (A/P)',
                          child: Text('Credit (Accounts Payable)')),
                    ],
                    onChanged: (val) =>
                        setDialogState(() => paymentMethod = val!),
                  ),
                                    const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Input VAT:'),
                            Text('ETB ${vatAmt.toStringAsFixed(2)}'),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Withholding Tax:'),
                            Text('- ETB ${whtAmt.toStringAsFixed(2)}'),
                          ],
                        ),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Net Payable:',
                                style: TextStyle(fontWeight: FontWeight.bold)),
                            Text(
                              'ETB ${netTotal.toStringAsFixed(2)}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () async {
                  if (baseAmt <= 0) return;
                  final db = await _dbHelper.database;

                  final vendor = _vendors.firstWhere(
                    (v) => v['id'] == selectedVendorId,
                    orElse: () => {'name': 'Cash Vendor', 'tin': ''},
                  );

                  final double qty = double.tryParse(qtyCtrl.text) ?? 1.0;

                  final row = {
                    'trans_type': 'Purchase',
                    'date': dateCtrl.text.trim(),
                    'reference_no': refCtrl.text.trim(),
                    'party_id': selectedVendorId,
                    'party_name': vendor['name'],
                    'party_tin': vendor['tin'] ?? '',
                    'inventory_id': purchaseCategory == 'Inventory'
                        ? selectedInventoryId
                        : null,
                    'account_id': purchaseCategory == 'Expense'
                        ? selectedAccountId
                        : '1300',
                    'description': descCtrl.text.trim(),
                    'quantity': qty,
                    'vat_type': vatType,
                    'base_amount': baseAmt,
                    'vat_amount': vatAmt,
                    'wht_amount': whtAmt,
                    'total_amount': netTotal,
                    'payment_method': paymentMethod,
                  };

                  if (existing == null) {
                    await db.insert('transactions', row);

                    if (purchaseCategory == 'Inventory' &&
                        selectedInventoryId != null) {
                      final inv = _inventory
                          .firstWhere((i) => i['id'] == selectedInventoryId);
                      final oldQty = (inv['quantity'] as num?)?.toDouble() ?? 0.0;
                      await db.update(
                        'inventory',
                        {'quantity': oldQty + qty},
                        where: 'id = ?',
                        whereArgs: [selectedInventoryId],
                      );
                    }
                  } else {
                    await db.update(
                      'transactions',
                      row,
                      where: 'id = ?',
                      whereArgs: [existing['id']],
                    );
                  }

                  await _loadData();
                  if (context.mounted) Navigator.pop(context);
                },
                child: Text(existing == null ? 'Save Purchase' : 'Update'),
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
    await _loadData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Purchases & Input VAT / WHT'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showPurchaseDialog(),
        icon: const Icon(Icons.add),
        label: const Text('New Purchase'),
      ),
      body: _purchases.isEmpty
          ? const Center(
              child: Text(
                  'No purchases recorded yet. Tap "New Purchase" to start.'),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _purchases.length,
              itemBuilder: (context, index) {
                final item = _purchases[index];
                final base = (item['base_amount'] as num?)?.toDouble() ?? 0.0;
                final vat = (item['vat_amount'] as num?)?.toDouble() ?? 0.0;
                final wht = (item['wht_amount'] as num?)?.toDouble() ?? 0.0;
                final net = (item['total_amount'] as num?)?.toDouble() ?? 0.0;

                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    title: Text(
                      '${item['party_name'] ?? 'Vendor'} • ${item['reference_no'] ?? ''}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      '${item['date']} | ${item['description'] ?? ''}\n'
                      'Base: ${base.toStringAsFixed(2)} | VAT: ${vat.toStringAsFixed(2)} | WHT: ${wht.toStringAsFixed(2)}\n'
                      'Net Payable: ETB ${net.toStringAsFixed(2)} (${item['payment_method'] ?? ''})',
                    ),
                    isThreeLine: true,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit, color: Colors.blue),
                          onPressed: () => _showPurchaseDialog(item),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () => _deletePurchase(item['id'] as int),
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
