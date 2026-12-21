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
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _refreshAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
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
    final addressCtrl = TextEditingController();
    final creditLimitCtrl = TextEditingController(text: '0');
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
                TextField(controller: addressCtrl, decoration: const InputDecoration(labelText: 'አድራሻ (ከተማ / ክፍለ ከተማ)')),
                if (partyType == 'CUSTOMER')
                  TextField(
                    controller: creditLimitCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'የብድር ገደብ (Credit Limit ETB)'),
                  ),
                if (partyType == 'VENDOR')
                  SwitchListTile(
                    title: const Text('ሕጋዊ የንግድ ፈቃድ አለው?'),
                    subtitle: Text(hasLicense ? '3% Withholding Tax' : '30% Withholding Tax'),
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
                  'address': addressCtrl.text.trim(),
                  'has_valid_license': hasLicense ? 1 : 0,
                  'credit_limit': double.tryParse(creditLimitCtrl.text) ?? 0.0,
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
    final unitCtrl = TextEditingController(text: 'Pcs');
    final costCtrl = TextEditingController(text: '0');
    final priceCtrl = TextEditingController(text: '0');
    final qtyCtrl = TextEditingController(text: '0');
    final reorderCtrl = TextEditingController(text: '5');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('አዲስ እቃ መመዝገቢያ (Inventory Item)'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Item Code (ለምሳሌ: ITM-001)')),
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'የእቃው ስም (Item Name)')),
              TextField(controller: unitCtrl, decoration: const InputDecoration(labelText: 'መለኪያ (Unit: Pcs, Kg, Box...)')),
              TextField(controller: costCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'የመግዣ ዋጋ (Cost Price ETB)')),
              TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'የመሸጫ ዋጋ (Selling Price ETB)')),
              TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'መነሻ ብዛት (Qty on Hand)')),
              TextField(controller: reorderCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'ማስጠንቀቂያ ዝቅተኛ ብዛት (Reorder Level)')),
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
                'unit': unitCtrl.text.trim().isEmpty ? 'Pcs' : unitCtrl.text.trim(),
                'cost_price': double.tryParse(costCtrl.text) ?? 0.0,
                'selling_price': double.tryParse(priceCtrl.text) ?? 0.0,
                'qty_on_hand': double.tryParse(qtyCtrl.text) ?? 0.0,
                'reorder_level': double.tryParse(reorderCtrl.text) ?? 5.0,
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
    final salaryCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('አዲስ ሰራተኛ (Employee)'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'የሰራተኛ ሙሉ ስም')),
              TextField(controller: tinCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'TIN ቁጥር')),
              TextField(controller: salaryCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'መሰረታዊ ደመወዝ (Basic Salary)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('ይቅር')),
          ElevatedButton(
            onPressed: () async {
              if (nameCtrl.text.isEmpty) return;
              final db = await DatabaseHelper.instance.database;
              await db.execute('''
                CREATE TABLE IF NOT EXISTS employees (
                  id INTEGER PRIMARY KEY AUTOINCREMENT,
                  emp_name TEXT NOT NULL,
                  tin TEXT,
                  basic_salary REAL DEFAULT 0.0
                )
              ''');
              await db.insert('employees', {
                'emp_name': nameCtrl.text.trim(),
                'tin': tinCtrl.text.trim(),
                'basic_salary': double.tryParse(salaryCtrl.text) ?? 0.0,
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
        title: const Text('Maintain (መመዝገቢያ)'),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Accounts (ሂሳብ)'),
            Tab(text: 'Customers (ደንበኞች)'),
            Tab(text: 'Vendors (አቅራቢዎች)'),
            Tab(text: 'Inventory (እቃዎች)'),
            Tab(text: 'Employees (ሰራተኞች)'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // 1. Accounts
          ListView.builder(
            itemCount: _accounts.length,
            itemBuilder: (_, i) {
              final a = _accounts[i];
              return ListTile(
                leading: CircleAvatar(child: Text(a['account_code'].toString().substring(0, 1))),
                title: Text('${a['account_code']} - ${a['account_name']}'),
                subtitle: Text('${a['account_type']} | ${a['ifrs_category']}'),
              );
            },
          ),
          // 2. Customers
          ListView.builder(
            itemCount: _customers.length,
            itemBuilder: (_, i) {
              final c = _customers[i];
              return ListTile(
                leading: const Icon(Icons.person, color: Colors.teal),
                title: Text(c['name'] ?? ''),
                subtitle: Text('TIN: ${c['tin'] ?? '-'} | ስልክ: ${c['phone'] ?? '-'}\nአድራሻ: ${c['address'] ?? '-'} | ብድር ገደብ: ${c['credit_limit']} ETB'),
                isThreeLine: true,
              );
            },
          ),
          // 3. Vendors
          ListView.builder(
            itemCount: _vendors.length,
            itemBuilder: (_, i) {
              final v = _vendors[i];
              final hasLic = (v['has_valid_license'] ?? 1) == 1;
              return ListTile(
                leading: const Icon(Icons.store, color: Colors.orange),
                title: Text(v['name'] ?? ''),
                subtitle: Text('TIN: ${v['tin'] ?? '-'} | ስልክ: ${v['phone'] ?? '-'}\nአድራሻ: ${v['address'] ?? '-'} | ፈቃድ: ${hasLic ? 'አለው (3% WHT)' : 'የለውም (30% WHT)'}'),
                isThreeLine: true,
              );
            },
          ),
          // 4. Inventory
          ListView.builder(
            itemCount: _inventory.length,
            itemBuilder: (_, i) {
              final item = _inventory[i];
              final qty = (item['qty_on_hand'] ?? 0).toDouble();
              final reorder = (item['reorder_level'] ?? 5).toDouble();
              return ListTile(
                leading: Icon(Icons.inventory_2, color: qty <= reorder ? Colors.red : Colors.blue),
                title: Text('${item['item_code']} - ${item['item_name']}'),
                subtitle: Text('መግዣ: ${item['cost_price']} | መሸጫ: ${item['selling_price']} ETB | ብዛት: $qty ${item['unit']}'),
              );
            },
          ),
          // 5. Employees
          ListView.builder(
            itemCount: _employees.length,
            itemBuilder: (_, i) {
              final e = _employees[i];
              return ListTile(
                leading: const Icon(Icons.badge, color: Colors.indigo),
                title: Text(e['emp_name'] ?? ''),
                subtitle: Text('TIN: ${e['tin'] ?? '-'} | ደመወዝ: ${e['basic_salary']} ETB'),
              );
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          switch (_tabController.index) {
            case 0:
              _addAccountDialog();
              break;
            case 1:
              _addPartyDialog('CUSTOMER');
              break;
            case 2:
              _addPartyDialog('VENDOR');
              break;
            case 3:
              _addInventoryDialog();
              break;
            case 4:
              _addEmployeeDialog();
              break;
          }
        },
        icon: const Icon(Icons.add),
        label: Text(
          ['አዲስ ሂሳብ', 'አዲስ ደንበኛ', 'አዲስ አቅራቢ', 'አዲስ እቃ', 'አዲስ ሰራተኛ'][_tabController.index],
        ),
      ),
    );
  }
}
