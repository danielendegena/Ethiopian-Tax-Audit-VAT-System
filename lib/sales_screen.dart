import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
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
  List<Map<String, dynamic>> _accounts = [];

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
      _sales = salesList;
      _customers = custList;
      _inventory = invList;
      _accounts = accList;
    });
  }

  Future<String?> _showQuickAddAccountDialog() async {
    final idCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    String accType = 'Revenue';

    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Add New Account (COA)'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: idCtrl,
                decoration: const InputDecoration(
                    labelText: 'Account ID (e.g. 4010) *',
                    border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                    labelText: 'Sale Item / Revenue Account Name *',
                    border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: accType,
                decoration: const InputDecoration(
                    labelText: 'Account Type', border: OutlineInputBorder()),
                items: const [
                  DropdownMenuItem(value: 'Revenue', child: Text('Revenue')),
                  DropdownMenuItem(value: 'Asset', child: Text('Asset')),
                ],
                onChanged: (v) => setS(() => accType = v!),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, null),
                child: const Text('Cancel')),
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
                    conflictAlgorithm: ConflictAlgorithm.replace);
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
    Future<Map<String, dynamic>?> _showQuickAddCustomerDialog() async {
    final nameCtrl = TextEditingController();
    final tinCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();

    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Quick Add Customer'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Customer Name *',
                      border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(
                  controller: tinCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'TIN Number', border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(
                  controller: emailCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Email', border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(
                  controller: phoneCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Phone', border: OutlineInputBorder())),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, null),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              final db = await _dbHelper.database;
              final cust = {
                'party_type': 'Customer',
                'name': nameCtrl.text.trim(),
                'tin': tinCtrl.text.trim(),
                'email': emailCtrl.text.trim(),
                'phone': phoneCtrl.text.trim(),
                'address': 'Addis Ababa',
                'credit_limit': 0.0,
                'has_valid_license': 1,
              };
              final id = await db.insert('parties', cust);
              cust['id'] = id;
              await _loadData();
              if (ctx.mounted) Navigator.pop(ctx, cust);
            },
            child: const Text('Save & Select'),
          ),
        ],
      ),
    );
  }

  void _showSaleDialog([Map<String, dynamic>? existing]) {
    final dateCtrl = TextEditingController(
      text: existing?['date'] ??
          DateTime.now().toIso8601String().split('T').first,
    );
    final fsCtrl = TextEditingController(
      text: existing?['fs_no'] ??
          'FS-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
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

    int? selectedCustomerId = existing?['party_id'] ??
        (_customers.isNotEmpty ? _customers.first['id'] as int : null);
    int? selectedInventoryId = existing?['inventory_id'] ??
        (_inventory.isNotEmpty ? _inventory.first['id'] as int : null);
    String selectedAccountId = existing?['account_id'] ??
        (_accounts.any((a) => a['account_id'] == '4000')
            ? '4000'
            : (_accounts.isNotEmpty
                ? _accounts.first['account_id'].toString()
                : '4000'));

    String vatType = existing?['vat_type'] ?? 'Standard 15%';
    bool hasWht3 = ((existing?['wht_amount'] as num?)?.toDouble() ?? 0.0) > 0;
    String paymentMethod = existing?['payment_method'] ?? 'Cash';

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final double baseAmt = double.tryParse(amountCtrl.text) ?? 0.0;
          final double vatAmt =
              vatType == 'Standard 15%' ? baseAmt * 0.15 : 0.0;
          final double whtAmt = hasWht3 ? baseAmt * 0.03 : 0.0;
          final double netReceivable = (baseAmt + vatAmt) - whtAmt;

          final double paidAmt = paidCtrl.text.isEmpty
              ? netReceivable
              : (double.tryParse(paidCtrl.text) ?? 0.0);
          final double balanceDue =
              (netReceivable - paidAmt) < 0 ? 0.0 : (netReceivable - paidAmt);

          return AlertDialog(
            title: Text(existing == null ? 'New Sale / Invoice' : 'Edit Sale'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value: _customers
                                  .any((c) => c['id'] == selectedCustomerId)
                              ? selectedCustomerId
                              : null,
                          decoration: const InputDecoration(
                            labelText: 'Customer (Default Selected)',
                            border: OutlineInputBorder(),
                          ),
                          items: _customers
                              .map((c) => DropdownMenuItem<int>(
                                    value: c['id'] as int,
                                    child: Text('${c['name']}'),
                                  ))
                              .toList(),
                          onChanged: (val) =>
                              setDialogState(() => selectedCustomerId = val),
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton.filled(
                        icon: const Icon(Icons.person_add),
                        onPressed: () async {
                          final added = await _showQuickAddCustomerDialog();
                          if (added != null) {
                            setDialogState(
                                () => selectedCustomerId = added['id'] as int);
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
                          controller: fsCtrl,
                          decoration: const InputDecoration(
                            labelText: 'FS / Invoice No. *',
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
                            labelText: 'Sale Item / COA Account *',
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
                        tooltip: 'Add New Account/Item to COA',
                        onPressed: () async {
                          final newId = await _showQuickAddAccountDialog();
                          if (newId != null) {
                            setDialogState(() => selectedAccountId = newId);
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
                        child: DropdownButtonFormField<int>(
                          value: _inventory
                                  .any((i) => i['id'] == selectedInventoryId)
                              ? selectedInventoryId
                              : null,
                          decoration: const InputDecoration(
                            labelText: 'Inventory Stock Item',
                            border: OutlineInputBorder(),
                          ),
                          items: _inventory
                              .map((i) => DropdownMenuItem<int>(
                                    value: i['id'] as int,
                                    child: Text(
                                        '${i['description']} (${i['quantity']})'),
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
                            labelText: 'Output VAT',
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
                        child: CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('3% WHT'),
                          value: hasWht3,
                          onChanged: (v) =>
                              setDialogState(() => hasWht3 = v ?? false),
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
                            labelText: 'Partial Received (Paid)',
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
                                value: 'Credit', child: Text('Credit (A/R)')),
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
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        _row('Output VAT (15%):',
                            'ETB ${vatAmt.toStringAsFixed(2)}'),
                        _row('Less 3% WHT:',
                            '- ETB ${whtAmt.toStringAsFixed(2)}'),
                        const Divider(),
                        _row('Total Invoice Net:',
                            'ETB ${netReceivable.toStringAsFixed(2)}',
                            bold: true),
                        _row('Received Now:',
                            'ETB ${paidAmt.toStringAsFixed(2)}'),
                        _row('Remaining Balance (A/R):',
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

                  final cust = _customers.firstWhere(
                    (c) => c['id'] == selectedCustomerId,
                    orElse: () => {'name': 'Walk-in Customer', 'tin': ''},
                  );
                  final acc = _accounts.firstWhere(
                    (a) => a['account_id'].toString() == selectedAccountId,
                    orElse: () => {'account_name': 'Sales Revenue'},
                  );

                  final double qty = double.tryParse(qtyCtrl.text) ?? 1.0;
                  final String fsNo = fsCtrl.text.trim();
                  final String dateStr = dateCtrl.text.trim();
                  final String descStr = descCtrl.text.trim().isEmpty
                      ? acc['account_name'].toString()
                      : descCtrl.text.trim();

                  final row = {
                    'trans_type': 'Sale',
                    'date': dateStr,
                    'reference_no': fsNo,
                    'fs_no': fsNo,
                    'party_id': selectedCustomerId,
                    'party_name': cust['name'],
                    'party_tin': cust['tin'] ?? '',
                    'inventory_id': selectedInventoryId,
                    'account_id': selectedAccountId,
                    'category_name': acc['account_name'],
                    'description': descStr,
                    'quantity': qty,
                    'vat_type': vatType,
                    'base_amount': baseAmt,
                    'vat_amount': vatAmt,
                    'wht_amount': whtAmt,
                    'total_amount': netReceivable,
                    'paid_amount': paidAmt,
                    'balance_due': balanceDue,
                    'payment_method': paymentMethod,
                  };

                  if (existing == null) {
                    await db.insert('transactions', row);

                    if (selectedInventoryId != null) {
                      final inv = _inventory.firstWhere(
                          (i) => i['id'] == selectedInventoryId);
                      final oldQty =
                          (inv['quantity'] as num?)?.toDouble() ?? 0.0;
                      await db.update(
                        'inventory',
                        {'quantity': (oldQty - qty) < 0 ? 0 : (oldQty - qty)},
                        where: 'id = ?',
                        whereArgs: [selectedInventoryId],
                      );
                    }

                    await _dbHelper.saveSourceDocument(
                      docDate: dateStr,
                      docType: vatAmt > 0
                          ? 'VAT Sales Invoice'
                          : 'Non-VAT Sales Receipt',
                      fsNo: fsNo,
                      referenceNo: fsNo,
                      partyName: cust['name'].toString(),
                      partyTin: cust['tin']?.toString() ?? '',
                      description: descStr,
                      hasVat: vatAmt > 0,
                      baseAmount: baseAmt,
                      vatAmount: vatAmt,
                      whtAmount: whtAmt,
                      netAmount: netReceivable,
                      paidAmount: paidAmt,
                      balanceDue: balanceDue,
                      paymentMethod: paymentMethod,
                    );

                    if (paidAmt > 0) {
                      await _dbHelper.postJournalLine(
                        date: dateStr,
                        referenceNo: fsNo,
                        fsNo: fsNo,
                        accountId: paymentMethod == 'Bank' ? '1010' : '1000',
                        accountName: paymentMethod == 'Bank'
                            ? 'Cash at Bank'
                            : 'Cash on Hand',
                        description: 'Sale Cash/Bank Received - $fsNo',
                        debit: paidAmt,
                        credit: 0,
                        sourceType: 'Sale',
                      );
                    }
                    if (balanceDue > 0) {
                      await _dbHelper.postJournalLine(
                        date: dateStr,
                        referenceNo: fsNo,
                        fsNo: fsNo,
                        accountId: '1100',
                        accountName: 'Accounts Receivable',
                        description: 'Partial Sale Receivable - $fsNo',
                        debit: balanceDue,
                        credit: 0,
                        sourceType: 'Sale',
                      );
                    }
                    if (whtAmt > 0) {
                      await _dbHelper.postJournalLine(
                        date: dateStr,
                        referenceNo: fsNo,
                        fsNo: fsNo,
                        accountId: '1200',
                        accountName: 'Withholding Tax Receivable (3%)',
                        description: '3% WHT Deducted by Customer - $fsNo',
                        debit: whtAmt,
                        credit: 0,
                        sourceType: 'Sale',
                      );
                    }
                    await _dbHelper.postJournalLine(
                      date: dateStr,
                      referenceNo: fsNo,
                      fsNo: fsNo,
                      accountId: selectedAccountId,
                      accountName: acc['account_name'].toString(),
                      description: descStr,
                      debit: 0,
                      credit: baseAmt,
                      sourceType: 'Sale',
                    );
                    if (vatAmt > 0) {
                      await _dbHelper.postJournalLine(
                        date: dateStr,
                        referenceNo: fsNo,
                        fsNo: fsNo,
                        accountId: '2100',
                        accountName: 'VAT Payable (Output VAT)',
                        description: 'Output VAT 15% - $fsNo',
                        debit: 0,
                        credit: vatAmt,
                        sourceType: 'Sale',
                      );
                    }
                  } else {
                    await db.update('transactions', row,
                        where: 'id = ?', whereArgs: [existing['id']]);
                  }

                  await _loadData();
                  if (context.mounted) Navigator.pop(context);
                },
                child: Text(existing == null ? 'Process Sale' : 'Update'),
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
      appBar: AppBar(title: const Text('Sales & Invoicing')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showSaleDialog(),
        icon: const Icon(Icons.add),
        label: const Text('New Sale'),
      ),
      body: _sales.isEmpty
          ? const Center(child: Text('No sales yet. Tap "New Sale" to record.'))
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _sales.length,
              itemBuilder: (ctx, i) {
                final s = _sales[i];
                return Card(
                  child: ListTile(
                    title: Text('${s['party_name']} • ${s['fs_no'] ?? ''}',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                      '${s['date']} | ${s['description']}\n'
                      'Total: ETB ${(s['total_amount'] as num).toStringAsFixed(2)} | '
                      'Paid: ${(s['paid_amount'] as num).toStringAsFixed(2)} | '
                      'Due: ${(s['balance_due'] as num).toStringAsFixed(2)}',
                    ),
                    isThreeLine: true,
                    trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit, color: Colors.blue),
                          onPressed: () => _showSaleDialog(s),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () async {
                            final db = await _dbHelper.database;
                            await db.delete(
                              'transactions',
                              where: 'id = ?',
                              whereArgs: [s['id']],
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
