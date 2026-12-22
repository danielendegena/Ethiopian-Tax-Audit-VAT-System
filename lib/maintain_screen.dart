import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'database_helper.dart';

class MaintainScreen extends StatefulWidget {
  const MaintainScreen({super.key});

  @override
  State<MaintainScreen> createState() => _MaintainScreenState();
}

class _MaintainScreenState extends State<MaintainScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  List<Map<String, dynamic>> _accounts = [];
  List<Map<String, dynamic>> _customers = [];
  List<Map<String, dynamic>> _vendors = [];
  List<Map<String, dynamic>> _inventory = [];
  List<Map<String, dynamic>> _fixedAssets = [];
  List<Map<String, dynamic>> _employees = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 6, vsync: this);
    _refreshAllData();
  }

  Future<void> _refreshAllData() async {
    final db = await _dbHelper.database;
    final acc = await db.query('chart_of_accounts', orderBy: 'account_id ASC');
    final cust = await db.query('parties', where: "party_type = 'Customer'", orderBy: 'name ASC');
    final vend = await db.query('parties', where: "party_type = 'Vendor'", orderBy: 'name ASC');
    final inv = await db.query('inventory', orderBy: 'item_code ASC');
    final assets = await db.query('fixed_assets', orderBy: 'id DESC');
    final emps = await db.query('employees', orderBy: 'emp_id ASC');

    setState(() {
      _accounts = acc;
      _customers = cust;
      _vendors = vend;
      _inventory = inv;
      _fixedAssets = assets;
      _employees = emps;
    });
  }

  // ==================== 1. CHART OF ACCOUNTS ====================
  void _showAccountDialog([Map<String, dynamic>? existing]) {
    final idCtrl = TextEditingController(text: existing?['account_id'] ?? '');
    final descCtrl = TextEditingController(text: existing?['description'] ?? '');
    final balCtrl = TextEditingController(text: (existing?['beginning_balance'] ?? 0).toString());

    String accountType = existing?['account_type'] ?? 'Cash';
    String ifrsCategory = existing?['ifrs_category'] ?? 'Current Asset';
    String normalBalance = existing?['normal_balance'] ?? 'Debit';

    final accountTypes = [
      'Cash',
      'Accounts Receivable',
      'Inventory',
      'Other Current Asset',
      'Fixed Asset',
      'Accumulated Depreciation',
      'Accounts Payable',
      'Tax / VAT / WHT Payable',
      'Long-Term Liability',
      'Equity / Capital',
      'Sales / Revenue',
      'Cost of Goods Sold',
      'Operating Expense',
    ];

    final ifrsCategories = [
      'Current Asset',
      'Non-Current Asset',
      'Current Liability',
      'Non-Current Liability',
      'Equity / Capital',
      'Revenue / Income',
      'Expense / COGS',
    ];

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Add Chart of Account' : 'Edit Chart of Account'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: idCtrl,
                  decoration: const InputDecoration(labelText: 'Account ID (e.g. 1000) *', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(labelText: 'Description (e.g. Cash on Hand) *', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: accountTypes.contains(accountType) ? accountType : accountTypes.first,
                  decoration: const InputDecoration(labelText: 'Account Type', border: OutlineInputBorder()),
                  items: accountTypes.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => accountType = val);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: ifrsCategories.contains(ifrsCategory) ? ifrsCategory : ifrsCategories.first,
                  decoration: const InputDecoration(labelText: 'IFRS Classification', border: OutlineInputBorder()),
                  items: ifrsCategories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => ifrsCategory = val);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: normalBalance,
                  decoration: const InputDecoration(labelText: 'Normal Balance (Debit/Credit)', border: OutlineInputBorder()),
                  items: ['Debit', 'Credit'].map((b) => DropdownMenuItem(value: b, child: Text(b))).toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => normalBalance = val);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: balCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Beginning Balance (ETB)', border: OutlineInputBorder()),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (idCtrl.text.trim().isEmpty || descCtrl.text.trim().isEmpty) return;
                final db = await _dbHelper.database;
                final data = {
                  'account_id': idCtrl.text.trim(),
                  'description': descCtrl.text.trim(),
                  'account_type': accountType,
                  'ifrs_category': ifrsCategory,
                  'normal_balance': normalBalance,
                  'beginning_balance': double.tryParse(balCtrl.text) ?? 0.0,
                };
                if (existing == null) {
                  await db.insert('chart_of_accounts', data, conflictAlgorithm: ConflictAlgorithm.replace);
                } else {
                  await db.update('chart_of_accounts', data, where: 'id = ?', whereArgs: [existing['id']]);
                }
                if (context.mounted) Navigator.pop(context);
                _refreshAllData();
              },
              child: const Text('Save Account'),
            ),
          ],
        ),
      ),
    );
  }
    // ==================== 2. CUSTOMERS & VENDORS ====================
  void _showPartyDialog(String partyType, [Map<String, dynamic>? existing]) {
    final nameCtrl = TextEditingController(text: existing?['name'] ?? '');
    final tinCtrl = TextEditingController(text: existing?['tin'] ?? '');
    final addressCtrl = TextEditingController(text: existing?['address'] ?? '');
    final phoneCtrl = TextEditingController(text: existing?['phone'] ?? '');
    final creditCtrl = TextEditingController(text: (existing?['credit_limit'] ?? 0).toString());
    bool hasValidLicense = (existing?['has_valid_license'] ?? 1) == 1;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Add $partyType' : 'Edit $partyType'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(labelText: '$partyType Name *', border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: tinCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'TIN Number', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: addressCtrl,
                  decoration: const InputDecoration(labelText: 'Address (City, Sub-city, Woreda)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  decoration: const InputDecoration(labelText: 'Phone Number', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                if (partyType == 'Customer')
                  TextField(
                    controller: creditCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Credit Limit (ETB)', border: OutlineInputBorder()),
                  ),
                if (partyType == 'Vendor')
                  SwitchListTile(
                    title: const Text('Valid Business License & TIN'),
                    subtitle: Text(hasValidLicense ? '3% Withholding Tax applies' : '30% WHT penalty applies'),
                    value: hasValidLicense,
                    onChanged: (val) => setDialogState(() => hasValidLicense = val),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final db = await _dbHelper.database;
                final data = {
                  'party_type': partyType,
                  'name': nameCtrl.text.trim(),
                  'tin': tinCtrl.text.trim(),
                  'address': addressCtrl.text.trim(),
                  'phone': phoneCtrl.text.trim(),
                  'credit_limit': double.tryParse(creditCtrl.text) ?? 0.0,
                  'has_valid_license': hasValidLicense ? 1 : 0,
                };
                if (existing == null) {
                  await db.insert('parties', data);
                } else {
                  await db.update('parties', data, where: 'id = ?', whereArgs: [existing['id']]);
                }
                if (context.mounted) Navigator.pop(context);
                _refreshAllData();
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== 3. INVENTORY (WITH ON-HAND AMOUNT) ====================
  void _showInventoryDialog([Map<String, dynamic>? existing]) {
    final codeCtrl = TextEditingController(text: existing?['item_code'] ?? '');
    final descCtrl = TextEditingController(text: existing?['description'] ?? '');
    final costCtrl = TextEditingController(text: (existing?['unit_cost'] ?? 0).toString());
    final priceCtrl = TextEditingController(text: (existing?['selling_price'] ?? 0).toString());
    final qtyCtrl = TextEditingController(text: (existing?['qty_on_hand'] ?? 0).toString());
    final amountCtrl = TextEditingController(text: (existing?['on_hand_amount'] ?? 0).toString());
    String vatType = existing?['vat_type'] ?? '15% Standard';

    void recalculateAmount() {
      final qty = double.tryParse(qtyCtrl.text) ?? 0.0;
      final cost = double.tryParse(costCtrl.text) ?? 0.0;
      amountCtrl.text = (qty * cost).toStringAsFixed(2);
    }

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Add Inventory Item' : 'Edit Inventory Item'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: codeCtrl,
                  decoration: const InputDecoration(labelText: 'Item Code / SKU *', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(labelText: 'Item Description *', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: costCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => recalculateAmount(),
                  decoration: const InputDecoration(labelText: 'Unit Cost (ETB)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: priceCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Selling Price (ETB)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: qtyCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => recalculateAmount(),
                  decoration: const InputDecoration(labelText: 'Quantity On Hand', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'On-Hand Total Amount / Value (ETB)',
                    border: OutlineInputBorder(),
                    fillColor: Color(0xFFF1F8E9),
                    filled: true,
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: vatType,
                  decoration: const InputDecoration(labelText: 'VAT Category', border: OutlineInputBorder()),
                  items: ['15% Standard', '0% Zero-Rated', 'Exempt']
                      .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => vatType = val);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (codeCtrl.text.trim().isEmpty || descCtrl.text.trim().isEmpty) return;
                final db = await _dbHelper.database;
                final data = {
                  'item_code': codeCtrl.text.trim(),
                  'description': descCtrl.text.trim(),
                  'unit_cost': double.tryParse(costCtrl.text) ?? 0.0,
                  'selling_price': double.tryParse(priceCtrl.text) ?? 0.0,
                  'qty_on_hand': double.tryParse(qtyCtrl.text) ?? 0.0,
                  'on_hand_amount': double.tryParse(amountCtrl.text) ?? 0.0,
                  'vat_type': vatType,
                };
                if (existing == null) {
                  await db.insert('inventory', data, conflictAlgorithm: ConflictAlgorithm.replace);
                } else {
                  await db.update('inventory', data, where: 'id = ?', whereArgs: [existing['id']]);
                }
                if (context.mounted) Navigator.pop(context);
                _refreshAllData();
              },
              child: const Text('Save Item'),
            ),
          ],
        ),
      ),
    );
  }
    // ==================== 4. FIXED ASSETS (LINKED TO CHART OF ACCOUNTS) ====================
  void _showFixedAssetDialog([Map<String, dynamic>? existing]) {
    if (_accounts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please register Fixed Asset accounts in Chart of Accounts first!')),
      );
      return;
    }

    String selectedAccountId = existing?['asset_account_id'] ?? _accounts.first['account_id'].toString();
    if (!_accounts.any((a) => a['account_id'].toString() == selectedAccountId)) {
      selectedAccountId = _accounts.first['account_id'].toString();
    }

    final nameCtrl = TextEditingController(
      text: existing?['asset_name'] ?? _accounts.first['description'].toString(),
    );
    final dateCtrl = TextEditingController(
      text: existing?['purchase_date'] ?? DateTime.now().toIso8601String().split('T').first,
    );
    final costCtrl = TextEditingController(text: (existing?['cost'] ?? 0).toString());
    final rateCtrl = TextEditingController(text: (existing?['depreciation_rate'] ?? 20).toString());
    final accumCtrl = TextEditingController(text: (existing?['accumulated_depreciation'] ?? 0).toString());

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Add Fixed Asset (COA Linked)' : 'Edit Fixed Asset'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: selectedAccountId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Select Asset Account (from Chart of Accounts) *',
                    border: OutlineInputBorder(),
                  ),
                  items: _accounts.map((acc) {
                    return DropdownMenuItem<String>(
                      value: acc['account_id'].toString(),
                      child: Text('${acc['account_id']} - ${acc['description']}'),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      final matched = _accounts.firstWhere((a) => a['account_id'].toString() == val);
                      setDialogState(() {
                        selectedAccountId = val;
                        nameCtrl.text = matched['description'].toString();
                      });
                    }
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Asset Name / Specific Description *',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: dateCtrl,
                  decoration: const InputDecoration(labelText: 'Acquisition Date (YYYY-MM-DD)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: costCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Acquisition Cost (ETB) *', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: rateCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Annual Tax Depreciation Rate (%)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: accumCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Accumulated Depreciation (ETB)', border: OutlineInputBorder()),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final db = await _dbHelper.database;
                final data = {
                  'asset_account_id': selectedAccountId,
                  'asset_name': nameCtrl.text.trim(),
                  'purchase_date': dateCtrl.text.trim(),
                  'cost': double.tryParse(costCtrl.text) ?? 0.0,
                  'depreciation_rate': double.tryParse(rateCtrl.text) ?? 0.0,
                  'accumulated_depreciation': double.tryParse(accumCtrl.text) ?? 0.0,
                };
                if (existing == null) {
                  await db.insert('fixed_assets', data);
                } else {
                  await db.update('fixed_assets', data, where: 'id = ?', whereArgs: [existing['id']]);
                }
                if (context.mounted) Navigator.pop(context);
                _refreshAllData();
              },
              child: const Text('Save Fixed Asset'),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== 5. EMPLOYEES (LINKED TO PAYROLL) ====================
  void _showEmployeeDialog([Map<String, dynamic>? existing]) {
    final idCtrl = TextEditingController(text: existing?['emp_id'] ?? '');
    final nameCtrl = TextEditingController(text: existing?['full_name'] ?? '');
    final posCtrl = TextEditingController(text: existing?['position'] ?? '');
    final salaryCtrl = TextEditingController(text: (existing?['basic_salary'] ?? 0).toString());
    final transCtrl = TextEditingController(text: (existing?['transport_allowance'] ?? 0).toString());
    final otherCtrl = TextEditingController(text: (existing?['other_allowance'] ?? 0).toString());
    final oteCtrl = TextEditingController(text: (existing?['overtime_earnings'] ?? 0).toString());

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(existing == null ? 'Add Employee' : 'Edit Employee'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: idCtrl,
                decoration: const InputDecoration(labelText: 'Employee ID *', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Full Name *', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: posCtrl,
                decoration: const InputDecoration(labelText: 'Job Title / Position', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: salaryCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Monthly Basic Salary (ETB) *', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: transCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Non-Taxable Transport Allowance (ETB)', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: otherCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Taxable Allowance (ETB)', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: oteCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Default Overtime Earnings / OTE (ETB)', border: OutlineInputBorder()),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (idCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty) return;
              final db = await _dbHelper.database;
              final data = {
                'emp_id': idCtrl.text.trim(),
                'full_name': nameCtrl.text.trim(),
                'position': posCtrl.text.trim(),
                'basic_salary': double.tryParse(salaryCtrl.text) ?? 0.0,
                'transport_allowance': double.tryParse(transCtrl.text) ?? 0.0,
                'other_allowance': double.tryParse(otherCtrl.text) ?? 0.0,
                'overtime_earnings': double.tryParse(oteCtrl.text) ?? 0.0,
              };
              if (existing == null) {
                await db.insert('employees', data, conflictAlgorithm: ConflictAlgorithm.replace);
              } else {
                await db.update('employees', data, where: 'id = ?', whereArgs: [existing['id']]);
              }
              if (context.mounted) Navigator.pop(context);
              _refreshAllData();
            },
            child: const Text('Save Employee'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteRecord(String table, int id) async {
    final db = await _dbHelper.database;
    await db.delete(table, where: 'id = ?', whereArgs: [id]);
    _refreshAllData();
  }
    @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Maintain Master Records'),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(text: 'Chart of Accounts'),
            Tab(text: 'Customers'),
            Tab(text: 'Vendors'),
            Tab(text: 'Inventory'),
            Tab(text: 'Fixed Assets'),
            Tab(text: 'Employees'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildAccountsTab(),
          _buildPartiesTab('Customer', _customers),
          _buildPartiesTab('Vendor', _vendors),
          _buildInventoryTab(),
          _buildFixedAssetsTab(),
          _buildEmployeesTab(),
        ],
      ),
    );
  }

  Widget _buildAccountsTab() {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAccountDialog(),
        icon: const Icon(Icons.add),
        label: const Text('New Account'),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _accounts.length,
        itemBuilder: (context, index) {
          final acc = _accounts[index];
          return Card(
            child: ListTile(
              title: Text('${acc['account_id']} - ${acc['description']}', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('Type: ${acc['account_type']} | IFRS: ${acc['ifrs_category']} (${acc['normal_balance']}) | Bal: ${acc['beginning_balance']} ETB'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _showAccountDialog(acc)),
                  IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => _deleteRecord('chart_of_accounts', acc['id'])),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPartiesTab(String type, List<Map<String, dynamic>> list) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showPartyDialog(type),
        icon: const Icon(Icons.add),
        label: Text('New $type'),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: list.length,
        itemBuilder: (context, index) {
          final item = list[index];
          return Card(
            child: ListTile(
              title: Text(item['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(
                'TIN: ${item['tin'] ?? 'N/A'} | Addr: ${item['address'] ?? ''}\n'
                '${type == 'Customer' ? 'Credit Limit: ${item['credit_limit']} ETB' : ((item['has_valid_license'] ?? 1) == 1 ? 'Valid License (3% WHT)' : 'No License (30% WHT)')}',
              ),
              isThreeLine: true,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _showPartyDialog(type, item)),
                  IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => _deleteRecord('parties', item['id'])),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildInventoryTab() {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showInventoryDialog(),
        icon: const Icon(Icons.add),
        label: const Text('New Item'),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _inventory.length,
        itemBuilder: (context, index) {
          final item = _inventory[index];
          return Card(
            child: ListTile(
              title: Text('${item['item_code']} - ${item['description']}', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(
                'Qty On Hand: ${item['qty_on_hand']} | On-Hand Amount: ${item['on_hand_amount']} ETB\n'
                'Cost: ${item['unit_cost']} | Sell Price: ${item['selling_price']} | ${item['vat_type']}',
              ),
              isThreeLine: true,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _showInventoryDialog(item)),
                  IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => _deleteRecord('inventory', item['id'])),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFixedAssetsTab() {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showFixedAssetDialog(),
        icon: const Icon(Icons.add),
        label: const Text('New Fixed Asset'),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _fixedAssets.length,
        itemBuilder: (context, index) {
          final asset = _fixedAssets[index];
          return Card(
            child: ListTile(
              title: Text('[${asset['asset_account_id']}] ${asset['asset_name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(
                'Cost: ${asset['cost']} ETB | Rate: ${asset['depreciation_rate']}% | Accum Dep: ${asset['accumulated_depreciation']} ETB',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _showFixedAssetDialog(asset)),
                  IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => _deleteRecord('fixed_assets', asset['id'])),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmployeesTab() {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showEmployeeDialog(),
        icon: const Icon(Icons.add),
        label: const Text('New Employee'),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _employees.length,
        itemBuilder: (context, index) {
          final emp = _employees[index];
          return Card(
            child: ListTile(
              title: Text('${emp['emp_id']} - ${emp['full_name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(
                'Basic: ${emp['basic_salary']} ETB | Transport: ${emp['transport_allowance']} | OTE: ${emp['overtime_earnings']}',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _showEmployeeDialog(emp)),
                  IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => _deleteRecord('employees', emp['id'])),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
