import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'database_helper.dart';

class MaintainScreen extends StatefulWidget {
  const MaintainScreen({super.key});

  @override
  State<MaintainScreen> createState() => _MaintainScreenState();
}

class _MaintainScreenState extends State<MaintainScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  List<Map<String, dynamic>> _accounts = [];
  List<Map<String, dynamic>> _customers = [];
  List<Map<String, dynamic>> _vendors = [];
  List<Map<String, dynamic>> _inventory = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadAll();
  }

  Future<void> _loadAll() async {
    final db = await _dbHelper.database;
    final acc =
        await db.query('chart_of_accounts', orderBy: 'account_id ASC');
    final cust = await db.query('parties',
        where: "party_type = 'Customer'", orderBy: 'name ASC');
    final vend = await db.query('parties',
        where: "party_type = 'Vendor'", orderBy: 'name ASC');
    final inv = await db.query('inventory', orderBy: 'description ASC');

    setState(() {
      _accounts = acc;
      _customers = cust;
      _vendors = vend;
      _inventory = inv;
    });
  }
    void _showAccountDialog([Map<String, dynamic>? existing]) {
    final idCtrl = TextEditingController(text: existing?['account_id'] ?? '');
    final nameCtrl =
        TextEditingController(text: existing?['account_name'] ?? '');
    String accType = existing?['account_type'] ?? 'Asset';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(existing == null ? 'Add Account (COA)' : 'Edit Account'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: idCtrl,
                decoration: const InputDecoration(
                    labelText: 'Account ID (e.g. 1020) *',
                    border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                    labelText: 'Account Name *',
                    border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: accType,
                decoration: const InputDecoration(
                    labelText: 'Account Type',
                    border: OutlineInputBorder()),
                items: const [
                  DropdownMenuItem(value: 'Asset', child: Text('Asset')),
                  DropdownMenuItem(
                      value: 'Liability', child: Text('Liability')),
                  DropdownMenuItem(value: 'Equity', child: Text('Equity')),
                  DropdownMenuItem(value: 'Revenue', child: Text('Revenue')),
                  DropdownMenuItem(value: 'Expense', child: Text('Expense')),
                ],
                onChanged: (v) => setS(() => accType = v!),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (idCtrl.text.trim().isEmpty ||
                    nameCtrl.text.trim().isEmpty) return;
                final db = await _dbHelper.database;
                final data = {
                  'account_id': idCtrl.text.trim(),
                  'account_name': nameCtrl.text.trim(),
                  'account_type': accType,
                };
                if (existing == null) {
                  await db.insert('chart_of_accounts', data,
                      conflictAlgorithm: ConflictAlgorithm.replace);
                } else {
                  await db.update('chart_of_accounts', data,
                      where: 'id = ?', whereArgs: [existing['id']]);
                }
                await _loadAll();
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  void _showPartyDialog(String partyType, [Map<String, dynamic>? existing]) {
    final nameCtrl = TextEditingController(text: existing?['name'] ?? '');
    final tinCtrl = TextEditingController(text: existing?['tin'] ?? '');
    final addrCtrl = TextEditingController(text: existing?['address'] ?? '');
    final phoneCtrl = TextEditingController(text: existing?['phone'] ?? '');
    final emailCtrl = TextEditingController(text: existing?['email'] ?? '');
    final creditCtrl = TextEditingController(
        text: (existing?['credit_limit'] ?? 0).toString());
    bool hasLicense = (existing?['has_valid_license'] ?? 1) == 1;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(existing == null ? 'Add $partyType' : 'Edit $partyType'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                      labelText: '$partyType Name *',
                      border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: tinCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'TIN Number',
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                      labelText: 'Email Address',
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                      labelText: 'Phone Number',
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: addrCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Address', border: OutlineInputBorder()),
                ),
                if (partyType == 'Customer') ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: creditCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'Credit Limit (ETB)',
                        border: OutlineInputBorder()),
                  ),
                ],
                if (partyType == 'Vendor') ...[
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Valid Trade License'),
                    subtitle: Text(
                        hasLicense ? '3% WHT Rate' : '30% WHT Rate'),
                    value: hasLicense,
                    onChanged: (v) => setS(() => hasLicense = v),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final db = await _dbHelper.database;
                final data = {
                  'party_type': partyType,
                  'name': nameCtrl.text.trim(),
                  'tin': tinCtrl.text.trim(),
                  'email': emailCtrl.text.trim(),
                  'phone': phoneCtrl.text.trim(),
                  'address': addrCtrl.text.trim(),
                  'credit_limit': double.tryParse(creditCtrl.text) ?? 0.0,
                  'has_valid_license': hasLicense ? 1 : 0,
                };
                if (existing == null) {
                  await db.insert('parties', data);
                } else {
                  await db.update('parties', data,
                      where: 'id = ?', whereArgs: [existing['id']]);
                }
                await _loadAll();
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
    void _showInventoryDialog([Map<String, dynamic>? existing]) {
    final codeCtrl =
        TextEditingController(text: existing?['item_code'] ?? '');
    final descCtrl =
        TextEditingController(text: existing?['description'] ?? '');
    final catCtrl =
        TextEditingController(text: existing?['category'] ?? 'General');
    final priceCtrl = TextEditingController(
        text: (existing?['unit_price'] ?? 0).toString());
    final costCtrl = TextEditingController(
        text: (existing?['cost_price'] ?? 0).toString());
    final qtyCtrl =
        TextEditingController(text: (existing?['quantity'] ?? 0).toString());

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
            existing == null ? 'Add Inventory / Sale Item' : 'Edit Item'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: codeCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Item Code',
                      border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Item / Service Description *',
                      border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(
                  controller: catCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Category',
                      border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(
                  controller: priceCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Selling Price (ETB)',
                      border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(
                  controller: costCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Cost Price (ETB)',
                      border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(
                  controller: qtyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'On-Hand Quantity',
                      border: OutlineInputBorder())),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (descCtrl.text.trim().isEmpty) return;
              final db = await _dbHelper.database;
              final data = {
                'item_code': codeCtrl.text.trim(),
                'description': descCtrl.text.trim(),
                'category': catCtrl.text.trim(),
                'unit_price': double.tryParse(priceCtrl.text) ?? 0.0,
                'cost_price': double.tryParse(costCtrl.text) ?? 0.0,
                'quantity': double.tryParse(qtyCtrl.text) ?? 0.0,
              };
              if (existing == null) {
                await db.insert('inventory', data);
              } else {
                await db.update('inventory', data,
                    where: 'id = ?', whereArgs: [existing['id']]);
              }
              await _loadAll();
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    }
    @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Maintain Records'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Chart of Accounts'),
            Tab(text: 'Customers'),
            Tab(text: 'Vendors'),
            Tab(text: 'Inventory / Items'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildListTab(
            items: _accounts,
            onAdd: () => _showAccountDialog(),
            itemBuilder: (a) => ListTile(
              title: Text('${a['account_id']} - ${a['account_name']}',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('Type: ${a['account_type']}'),
              trailing: IconButton(
                  icon: const Icon(Icons.edit, color: Colors.blue),
                  onPressed: () => _showAccountDialog(a)),
            ),
          ),
          _buildListTab(
            items: _customers,
            onAdd: () => _showPartyDialog('Customer'),
            itemBuilder: (c) => ListTile(
              title: Text('${c['name']} (TIN: ${c['tin'] ?? 'N/A'})',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(
                  'Email: ${c['email'] ?? '-'} | Phone: ${c['phone'] ?? '-'}\nAddr: ${c['address'] ?? '-'}'),
              isThreeLine: true,
              trailing: IconButton(
                  icon: const Icon(Icons.edit, color: Colors.blue),
                  onPressed: () => _showPartyDialog('Customer', c)),
            ),
          ),
          _buildListTab(
            items: _vendors,
            onAdd: () => _showPartyDialog('Vendor'),
            itemBuilder: (v) => ListTile(
              title: Text('${v['name']} (TIN: ${v['tin'] ?? 'N/A'})',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(
                  'Email: ${v['email'] ?? '-'} | Phone: ${v['phone'] ?? '-'}\nWHT: ${(v['has_valid_license'] ?? 1) == 1 ? '3% Licensed' : '30% No License'}'),
              isThreeLine: true,
              trailing: IconButton(
                  icon: const Icon(Icons.edit, color: Colors.blue),
                  onPressed: () => _showPartyDialog('Vendor', v)),
            ),
          ),
          _buildListTab(
            items: _inventory,
            onAdd: () => _showInventoryDialog(),
            itemBuilder: (i) => ListTile(
              title: Text('${i['description']} (${i['category'] ?? ''})',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(
                  'Price: ETB ${i['unit_price']} | Stock On-Hand: ${i['quantity']}'),
              trailing: IconButton(
                  icon: const Icon(Icons.edit, color: Colors.blue),
                  onPressed: () => _showInventoryDialog(i)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListTab({
    required List<Map<String, dynamic>> items,
    required VoidCallback onAdd,
    required Widget Function(Map<String, dynamic>) itemBuilder,
  }) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(10),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: const Text('Add New Record'),
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: items.length,
            itemBuilder: (ctx, idx) => Card(
              margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: itemBuilder(items[idx]),
            ),
          ),
        ),
      ],
    );
  }
}
