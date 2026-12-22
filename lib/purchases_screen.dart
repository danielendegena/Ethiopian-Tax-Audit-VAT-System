import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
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
  List<Map<String, dynamic>> _accounts = [];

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
      orderBy: 'id ASC',
    );
    final invList = await db.query(
      'inventory',
      orderBy: 'id ASC',
    );
    final accList = await db.query(
      'chart_of_accounts',
      orderBy: 'account_id ASC',
    );

    setState(() {
      _purchases = purList;
      _vendors = vendList;
      _inventory = invList;
      _accounts = accList;
    });
  }

  Future<String?> _showQuickAddAccountDialog() async {
    final idCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    String accType = 'Expense';

    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Add New Purchase Category (COA)'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: idCtrl,
                decoration: const InputDecoration(
                  labelText: 'Account ID (e.g. 5310) *',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Purchase / Expense Category Name *',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: accType,
                decoration: const InputDecoration(
                  labelText: 'Account Type',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'Expense', child: Text('Expense')),
                  DropdownMenuItem(value: 'Asset', child: Text('Asset / Stock')),
                ],
                onChanged: (v) => setS(() => accType = v!),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, null),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (idCtrl.text.trim().isEmpty ||
                    nameCtrl.text.trim().isEmpty) return;
                final db = await _dbHelper.database;
                await db.insert(
                  'chart_of_accounts',
                  {
                    'account_id': idCtrl.text.trim(),
                    'account_name': nameCtrl.text.trim(),
                    'account_type': accType,
                  },
                  conflictAlgorithm: ConflictAlgorithm.replace,
                );
                await _loadData();
                if (ctx.mounted) Navigator.pop(ctx, idCtrl.text.trim());
              },
              child: const Text('Save & Select'),
            ),
          ],
        ),
      ),
    );
  }
    Future<Map<String, dynamic>?> _showQuickAddVendorDialog() async {
    final nameCtrl = TextEditingController();
    final tinCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    bool hasValidLicense = true;

    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Quick Add Vendor'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Vendor Name *',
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
                  controller: emailCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Email',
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
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Valid Trade License'),
                  subtitle: Text(hasValidLicense ? '3% WHT' : '30% WHT'),
                  value: hasValidLicense,
                  onChanged: (v) => setS(() => hasValidLicense = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, null),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final db = await _dbHelper.database;
                final vend = {
                  'party_type': 'Vendor',
                  'name': nameCtrl.text.trim(),
                  'tin': tinCtrl.text.trim(),
                  'email': emailCtrl.text.trim(),
                  'phone': phoneCtrl.text.trim(),
                  'address': 'Addis Ababa',
                  'credit_limit': 0.0,
                  'has_valid_license': hasValidLicense ? 1 : 0,
                };
                final id = await db.insert('parties', vend);
                vend['id'] = id;
                await _loadData();
                if (ctx.mounted) Navigator.pop(ctx, vend);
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
      text: existing?['date'] ??
          DateTime.now().toIso8601String().split('T').first,
    );
    final refCtrl = TextEditingController(
      text: existing?['fs_no'] ??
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
    final paidCtrl = TextEditingController(
      text: (existing?['paid_amount'] ?? '').toString(),
    );

    int? selectedVendorId = existing?['party_id'] ??
        (_vendors.isNotEmpty ? _vendors.first['id'] as int : null);
    int? selectedInventoryId = existing?['inventory_id'];
    String selectedAccountId = existing?['account_id'] ??
        (_accounts.any((a) => a['account_id'] == '1300')
            ? '1300'
            : (_accounts.isNotEmpty
                ? _accounts.first['account_id'].toString()
                : '5300'));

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
          final double netPayable = (baseAmt + vatAmt) - whtAmt;

          final double paidAmt = paidCtrl.text.isEmpty
              ? netPayable
              : (double.tryParse(paidCtrl.text) ?? 0.0);
          final double balanceDue =
              (netPayable - paidAmt) < 0 ? 0.0 : (netPayable - paidAmt);

          return AlertDialog(
            title: Text(
                existing == null ? 'New Purchase / Expense' : 'Edit Purchase'),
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
                            labelText: 'Vendor (Default Selected)',
                            border: OutlineInputBorder(),
                          ),
                          items: _vendors
                              .map((v) => DropdownMenuItem<int>(
                                    value: v['id'] as int,
                                    child: Text('${v['name']}'),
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
                      const SizedBox(width: 6),
                      IconButton.filled(
                        icon: const Icon(Icons.person_add),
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
                            labelText: 'FS / Receipt No. *',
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
                          value: _accounts.any((a) =>
                                  a['account_id'].toString() ==
                                  selectedAccountId)
                              ? selectedAccountId
                              : null,
                          decoration: const InputDecoration(
                            labelText: 'Purchase Category (COA) *',
                            border: OutlineInputBorder(),
                          ),
                          items: _accounts
                              .map((acc) => DropdownMenuItem<String>(
                                    value: acc['account_id'].toString(),
                                    child: Text(
                                        '${acc['account_id']} - ${acc['account_name']}'),
                                  ))
                              .toList(),
                          onChanged: (val) =>
                              setDialogState(() => selectedAccountId = val!),
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton.filled(
                        icon: const Icon(Icons.add),
                        tooltip: 'Add New Purchase Category to COA',
                        onPressed: () async {
                          final newId = await _showQuickAddAccountDialog();
                          if (newId != null) {
                            setDialogState(() => selectedAccountId = newId);
                          }
                        },
                      ),
                    ],
                  ),
                                    if (selectedAccountId == '1300' && _inventory.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: DropdownButtonFormField<int>(
                            value: selectedInventoryId ??
                                (_inventory.first['id'] as int),
                            decoration: const InputDecoration(
                              labelText: 'Stock Item to Increase',
                              border: OutlineInputBorder(),
                            ),
                            items: _inventory
                                .map((i) => DropdownMenuItem<int>(
                                      value: i['id'] as int,
                                      child: Text('${i['description']}'),
                                    ))
                                .toList(),
                            onChanged: (val) =>
                                setDialogState(() => selectedInventoryId = val),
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
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: descCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Description / Memo',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: amountCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Taxable Base Amount *',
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
                                value: 'Exempt', child: Text('Exempt (No VAT)')),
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
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: paidCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Partial Pay (Paid Now)',
                            hintText: 'Leave blank for Full',
                            border: OutlineInputBorder(),
                          ),
                          onChanged: (_) => setDialogState(() {}),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: paymentMethod,
                          decoration: const InputDecoration(
                            labelText: 'Payment Mode',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(
                                value: 'Cash', child: Text('Cash')),
                            DropdownMenuItem(
                                value: 'Bank', child: Text('Bank Transfer')),
                            DropdownMenuItem(
                                value: 'Credit', child: Text('Credit (A/P)')),
                          ],
                          onChanged: (val) =>
                              setDialogState(() => paymentMethod = val!),
                        ),
                      ),
                    ],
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
                        _row('Input VAT (15%):',
                            'ETB ${vatAmt.toStringAsFixed(2)}'),
                        _row('Less WHT Deducted:',
                            '- ETB ${whtAmt.toStringAsFixed(2)}'),
                        const Divider(),
                        _row('Total Net Payable:',
                            'ETB ${netPayable.toStringAsFixed(2)}',
                            bold: true),
                        _row('Paid Now:',
                            'ETB ${paidAmt.toStringAsFixed(2)}'),
                        _row('Remaining Balance (A/P):',
                            'ETB ${balanceDue.toStringAsFixed(2)}',
                            bold: true),
                      ],
                    ),
                  ),
                ],
              ),
            ),
                        actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () async {
                  if (baseAmt <= 0) return;
                  final db = await _dbHelper.database;

                  final vend = _vendors.firstWhere(
                    (v) => v['id'] == selectedVendorId,
                    orElse: () => {'name': 'General Supplier', 'tin': ''},
                  );
                  final acc = _accounts.firstWhere(
                    (a) => a['account_id'].toString() == selectedAccountId,
                    orElse: () => {'account_name': 'Operating Expense'},
                  );

                  final double qty = double.tryParse(qtyCtrl.text) ?? 1.0;
                  final String fsNo = refCtrl.text.trim();
                  final String dateStr = dateCtrl.text.trim();
                  final String descStr = descCtrl.text.trim().isEmpty
                      ? acc['account_name'].toString()
                      : descCtrl.text.trim();

                  final row = {
                    'trans_type': 'Purchase',
                    'date': dateStr,
                    'reference_no': fsNo,
                    'fs_no': fsNo,
                    'party_id': selectedVendorId,
                    'party_name': vend['name'],
                    'party_tin': vend['tin'] ?? '',
                    'inventory_id': selectedAccountId == '1300'
                        ? (selectedInventoryId ??
                            (_inventory.isNotEmpty
                                ? _inventory.first['id']
                                : null))
                        : null,
                    'account_id': selectedAccountId,
                    'category_name': acc['account_name'],
                    'description': descStr,
                    'quantity': qty,
                    'vat_type': vatType,
                    'base_amount': baseAmt,
                    'vat_amount': vatAmt,
                    'wht_amount': whtAmt,
                    'total_amount': netPayable,
                    'paid_amount': paidAmt,
                    'balance_due': balanceDue,
                    'payment_method': paymentMethod,
                  };

                  if (existing == null) {
                    await db.insert('transactions', row);

                    if (selectedAccountId == '1300' && _inventory.isNotEmpty) {
                      final invId =
                          selectedInventoryId ?? (_inventory.first['id'] as int);
                      final inv =
                          _inventory.firstWhere((i) => i['id'] == invId);
                      final oldQty =
                          (inv['quantity'] as num?)?.toDouble() ?? 0.0;
                      await db.update(
                        'inventory',
                        {'quantity': oldQty + qty},
                        where: 'id = ?',
                        whereArgs: [invId],
                      );
                    }

                    await _dbHelper.saveSourceDocument(
                      docDate: dateStr,
                      docType: vatAmt > 0
                          ? 'VAT Purchase / Expense Voucher'
                          : 'Non-VAT Purchase / Expense Voucher',
                      fsNo: fsNo,
                      referenceNo: fsNo,
                      partyName: vend['name'].toString(),
                      partyTin: vend['tin']?.toString() ?? '',
                      description: descStr,
                      hasVat: vatAmt > 0,
                      baseAmount: baseAmt,
                      vatAmount: vatAmt,
                      whtAmount: whtAmt,
                      netAmount: netPayable,
                      paidAmount: paidAmt,
                      balanceDue: balanceDue,
                      paymentMethod: paymentMethod,
                    );

                    await _dbHelper.postJournalLine(
                      date: dateStr,
                      referenceNo: fsNo,
                      fsNo: fsNo,
                      accountId: selectedAccountId,
                      accountName: acc['account_name'].toString(),
                      description: descStr,
                      debit: baseAmt,
                      credit: 0,
                      sourceType: 'Purchase',
                    );
                    if (vatAmt > 0) {
                      await _dbHelper.postJournalLine(
                        date: dateStr,
                        referenceNo: fsNo,
                        fsNo: fsNo,
                        accountId: '1400',
                        accountName: 'VAT Receivable (Input VAT)',
                        description: 'Input VAT 15% - $fsNo',
                        debit: vatAmt,
                        credit: 0,
                        sourceType: 'Purchase',
                      );
                    }
                    if (whtAmt > 0) {
                      await _dbHelper.postJournalLine(
                        date: dateStr,
                        referenceNo: fsNo,
                        fsNo: fsNo,
                        accountId: '2200',
                        accountName: 'Withholding Tax Payable',
                        description: 'WHT Withheld from Vendor - $fsNo',
                        debit: 0,
                        credit: whtAmt,
                        sourceType: 'Purchase',
                      );
                    }
                    if (paidAmt > 0) {
                      await _dbHelper.postJournalLine(
                        date: dateStr,
                        referenceNo: fsNo,
                        fsNo: fsNo,
                        accountId: paymentMethod == 'Bank' ? '1010' : '1000',
                        accountName: paymentMethod == 'Bank'
                            ? 'Cash at Bank'
                            : 'Cash on Hand',
                        description: 'Purchase Cash/Bank Paid - $fsNo',
                        debit: 0,
                        credit: paidAmt,
                        sourceType: 'Purchase',
                      );
                    }
                    if (balanceDue > 0) {
                      await _dbHelper.postJournalLine(
                        date: dateStr,
                        referenceNo: fsNo,
                        fsNo: fsNo,
                        accountId: '2000',
                        accountName: 'Accounts Payable',
                        description: 'Partial Purchase Payable - $fsNo',
                        debit: 0,
                        credit: balanceDue,
                        sourceType: 'Purchase',
                      );
                    }
                  } else {
                    await db.update('transactions', row,
                        where: 'id = ?', whereArgs: [existing['id']]);
                  }

                  await _loadData();
                  if (context.mounted) Navigator.pop(context);
                },
                child: Text(existing == null ? 'Process Purchase' : 'Update'),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _row(String l, String v, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(l,
              style: TextStyle(
                  fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
          Text(v,
              style: TextStyle(
                  fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Purchases & Expenses')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showPurchaseDialog(),
        icon: const Icon(Icons.add),
        label: const Text('New Purchase'),
      ),
      body: _purchases.isEmpty
          ? const Center(
              child: Text('No purchases yet. Tap "New Purchase" to record.'))
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _purchases.length,
              itemBuilder: (ctx, i) {
                final p = _purchases[i];
                return Card(
                  child: ListTile(
                    title: Text('${p['party_name']} • ${p['fs_no'] ?? ''}',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                      '${p['date']} | ${p['category_name'] ?? p['description']}\n'
                      'Total: ETB ${(p['total_amount'] as num).toStringAsFixed(2)} | '
                      'Paid: ${(p['paid_amount'] as num).toStringAsFixed(2)} | '
                      'Due: ${(p['balance_due'] as num).toStringAsFixed(2)}',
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
                          onPressed: () async {
                            final db = await _dbHelper.database;
                            await db.delete(
                              'transactions',
                              where: 'id = ?',
                              whereArgs: [p['id']],
                            );
                            await _loadData();
                            },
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
