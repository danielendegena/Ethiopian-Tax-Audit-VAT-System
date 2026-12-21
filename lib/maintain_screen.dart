import 'package:flutter/material.dart';
import 'database_helper.dart';

class MaintainScreen extends StatefulWidget {
  const MaintainScreen({super.key});

  @override
  State<MaintainScreen> createState() => _MaintainScreenState();
}

class _MaintainScreenState extends State<MaintainScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<Map<String, dynamic>> _accounts = [];
  List<Map<String, dynamic>> _customers = [];
  List<Map<String, dynamic>> _vendors = [];
  List<Map<String, dynamic>> _inventory = [];
  List<Map<String, dynamic>> _employees = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _refreshAll();
  }

  Future<void> _refreshAll() async {
    final db = await DatabaseHelper.instance.database;
    final acc = await db.query('chart_of_accounts', orderBy: 'account_code ASC');
    final cust = await db.query('parties', where: 'party_type = ?', whereArgs: ['CUSTOMER']);
    final vend = await db.query('parties', where: 'party_type = ?', whereArgs: ['VENDOR']);
    final inv = await db.query('inventory', orderBy: 'item_name ASC');
    List<Map<String, dynamic>> emp = [];
    try {
      emp = await db.query('employees', orderBy: 'emp_name ASC');
    } catch (_) {}
    setState(() {
      _accounts = acc;
      _customers = cust;
      _vendors = vend;
      _inventory = inv;
      _employees = emp;
    });
  }

  void _addAccountDialog() {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    String type = 'Asset';
    String ifrs = 'Current Asset';
    String bal = 'Debit';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('አዲስ የሂሳብ መደብ (Chart of Account)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Account Code (e.g. 1030)')),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Account Name (e.g. Awash Bank)')),
                DropdownButtonFormField<String>(
                  value: type,
                  decoration: const InputDecoration(labelText: 'Account Type'),
                  items: ['Asset', 'Liability', 'Equity', 'Revenue', 'Expense']
                      .map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setS(() {
                        type = v;
                        bal = (v == 'Asset' || v == 'Expense') ? 'Debit' : 'Credit';
                        ifrs = v == 'Asset' ? 'Current Asset' : v == 'Liability' ? 'Current Liability' : v;
                      });
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('ይቅር')),
            ElevatedButton(
              onPressed: () async {
                if (codeCtrl.text.isEmpty || nameCtrl.text.isEmpty) return;
                final db = await DatabaseHelper.instance.database;
                await db.insert('chart_of_accounts', {
                  'account_code': codeCtrl.text.trim(),
                  'account_name': nameCtrl.text.trim(),
                  'account_type': type,
                  'ifrs_category': ifrs,
                  'normal_balance': bal,
                });
                if (mounted) { Navigator.pop(ctx); _refreshAll(); }
              },
              child: const Text('መዝግብ'),
            ),
          ],
        ),
      ),
    );
  }

  void _addPartyDialog(String partyType) {
    final nameCtrl = TextEditingController();
    final tinCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    bool hasLicense = true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(partyType == 'CUSTOMER' ? 'አዲስ ደንበኛ (Customer)' : 'አዲስ አቅራቢ (Vendor)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'ሙሉ ስም / የድርጅት ስም')),
                TextField(controller: tinCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'TIN ቁጥር')),
                TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'ስልክ ቁጥር')),
                if (partyType == 'VENDOR')
                  SwitchListTile(
                    title: const Text('ሕጋዊ የንግድ ፈቃድ አለው?'),
                    value: hasLicense,
                    onChanged: (v) => setS(() => hasLicense = v),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('ይቅር')),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.isEmpty) return;
                final db = await DatabaseHelper.instance.database;
                await db.insert('parties', {
                  'party_type': partyType,
                  'name': nameCtrl.text.trim(),
                  'tin': tinCtrl.text.trim(),
                  'phone': phoneCtrl.text.trim(),
                  'has_valid_license': hasLicense ? 1 : 0,
                });
                if (mounted) { Navigator.pop(ctx); _refreshAll(); }
              },
              child: const Text('መዝግብ'),
            ),
          ],
        ),
      ),
    );
  }

  void _addInventoryDialog() {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    final sellCtrl = TextEditingController();
    final qtyCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('አዲስ ዕቃ መመዝገቢያ (Inventory)'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Item Code (e.g. ITM-001)')),
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'የዕቃው ስም (Item Name)')),
              TextField(controller: costCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'የግዢ ዋጋ (Cost Price ETB)')),
              TextField(controller: sellCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'የመሸጫ ዋጋ (Selling Price ETB)')),
              TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'መነሻ ብዛት (Qty on Hand)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('ይቅር')),
          ElevatedButton(
            onPressed: () async {
              if (codeCtrl.text.isEmpty || nameCtrl.text.isEmpty) return;
              final db = await DatabaseHelper.instance.database;
              await db.insert('inventory', {
                'item_code': codeCtrl.text.trim(),
                'item_name': nameCtrl.text.trim(),
                'cost_price': double.tryParse(costCtrl.text) ?? 0.0,
                'selling_price': double.tryParse(sellCtrl.text) ?? 0.0,
                'qty_on_hand': double.tryParse(qtyCtrl.text) ?? 0.0,
              });
              if (mounted) { Navigator.pop(ctx); _refreshAll(); }
            },
            child: const Text('መዝግብ'),
          ),
        ],
      ),
    );
  }
    void _addEmployeeDialog() {
    final nameCtrl = TextEditingController();
    final tinCtrl = TextEditingController();
    final posCtrl = TextEditingController();
    final salCtrl = TextEditingController();
    final transCtrl = TextEditingController(text: '0');
    final houseCtrl = TextEditingController(text: '0');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('አዲስ ሰራተኛ መመዝገቢያ (Employee)'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'የሰራተኛ ሙሉ ስም')),
              TextField(controller: tinCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'TIN ቁጥር')),
              TextField(controller: posCtrl, decoration: const InputDecoration(labelText: 'የሥራ መደብ (Position)')),
              TextField(controller: salCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'መነሻ ደመወዝ (Basic Salary ETB)')),
              TextField(controller: transCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'የትራንስፖርት አበል (Transport Allow.)')),
              TextField(controller: houseCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'የቤት / ኃላፊነት አበል (Housing/Pos.)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('ይቅር')),
          ElevatedButton(
            onPressed: () async {
              if (nameCtrl.text.isEmpty || salCtrl.text.isEmpty) return;
              final db = await DatabaseHelper.instance.database;
              await db.execute('''
                CREATE TABLE IF NOT EXISTS employees (
                  id INTEGER PRIMARY KEY AUTOINCREMENT,
                  emp_name TEXT NOT NULL,
                  emp_tin TEXT,
                  position TEXT,
                  basic_salary REAL NOT NULL,
                  transport_allowance REAL DEFAULT 0.0,
                  housing_allowance REAL DEFAULT 0.0,
                  position_allowance REAL DEFAULT 0.0
                )
              ''');
              await db.insert('employees', {
                'emp_name': nameCtrl.text.trim(),
                'emp_tin': tinCtrl.text.trim(),
                'position': posCtrl.text.trim(),
                'basic_salary': double.tryParse(salCtrl.text) ?? 0.0,
                'transport_allowance': double.tryParse(transCtrl.text) ?? 0.0,
                'housing_allowance': double.tryParse(houseCtrl.text) ?? 0.0,
              });
              if (mounted) { Navigator.pop(ctx); _refreshAll(); }
            },
            child: const Text('መዝግብ'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Maintain (COA, Parties, Stock, Staff)'),
        backgroundColor: Colors.indigo.shade800,
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Chart of Accounts'),
            Tab(text: 'Customers'),
            Tab(text: 'Vendors'),
            Tab(text: 'Inventory'),
            Tab(text: 'Employees'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildListTab(_accounts, _addAccountDialog, 'አዲስ Account ጨምር', (item) => ListTile(
            leading: CircleAvatar(child: Text(item['account_code'], style: const TextStyle(fontSize: 11))),
            title: Text(item['account_name']),
            subtitle: Text('${item['account_type']} | ${item['normal_balance']}'),
          )),
          _buildListTab(_customers, () => _addPartyDialog('CUSTOMER'), 'አዲስ ደንበኛ ጨምር', (item) => ListTile(
            leading: const Icon(Icons.person),
            title: Text(item['name']),
            subtitle: Text('TIN: ${item['tin'] ?? '-'} | Tel: ${item['phone'] ?? '-'}'),
          )),
          _buildListTab(_vendors, () => _addPartyDialog('VENDOR'), 'አዲስ አቅራቢ ጨምር', (item) => ListTile(
            leading: const Icon(Icons.store),
            title: Text(item['name']),
            subtitle: Text('TIN: ${item['tin'] ?? '-'} | License: ${item['has_valid_license'] == 1 ? 'Yes (3%)' : 'No (30%)'}'),
          )),
          _buildListTab(_inventory, _addInventoryDialog, 'አዲስ ዕቃ ጨምር', (item) => ListTile(
            leading: const Icon(Icons.inventory_2),
            title: Text('${item['item_name']} (${item['item_code']})'),
            subtitle: Text('Cost: ${item['cost_price']} | Sell: ${item['selling_price']} ETB'),
            trailing: Text('Qty: ${item['qty_on_hand']}', style: const TextStyle(fontWeight: FontWeight.bold)),
          )),
          _buildListTab(_employees, _addEmployeeDialog, 'አዲስ ሰራተኛ ጨምር', (item) => ListTile(
            leading: const Icon(Icons.badge),
            title: Text('${item['emp_name']} (${item['position'] ?? 'Staff'})'),
            subtitle: Text('Basic: ${item['basic_salary']} ETB | Trans: ${item['transport_allowance']} ETB'),
          )),
        ],
      ),
    );
  }

  Widget _buildListTab(
    List<Map<String, dynamic>> items,
    VoidCallback onAdd,
    String btnText,
    Widget Function(Map<String, dynamic>) itemBuilder,
  ) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(10.0),
          child: ElevatedButton.icon(onPressed: onAdd, icon: const Icon(Icons.add), label: Text(btnText)),
        ),
        Expanded(
          child: items.isEmpty
              ? const Center(child: Text('ምንም መረጃ አልተመዘገበም'))
              : ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (ctx, i) => Card(child: itemBuilder(items[i])),
                ),
        ),
      ],
    );
  }
}
