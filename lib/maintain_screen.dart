import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'database_helper.dart';

class MaintainScreen extends StatefulWidget {
  const MaintainScreen({super.key});

  @override
  State<MaintainScreen> createState() => _MaintainScreenState();
}

class _MaintainScreenState extends State<MaintainScreen> {
  List<Map<String, dynamic>> _accounts = [];
  List<Map<String, dynamic>> _customers = [];
  List<Map<String, dynamic>> _vendors = [];
  List<Map<String, dynamic>> _employees = [];
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _assets = [];
  Map<String, dynamic>? _company;

  @override
  void initState() {
    super.initState();
    _refreshAll();
  }

  Future<void> _refreshAll() async {
    final db = await DatabaseHelper.instance.database;
    final acc = await db.query('chart_of_accounts', orderBy: 'account_code ASC');
    final cust = await db.query('parties', where: "party_type = 'Customer'", orderBy: 'name ASC');
    final vend = await db.query('parties', where: "party_type = 'Vendor'", orderBy: 'name ASC');
    final emp = await db.query('employees', orderBy: 'emp_code ASC');
    final inv = await db.query('inventory', orderBy: 'item_code ASC');
    final ast = await db.query('fixed_assets', orderBy: 'asset_code ASC');
    final comp = await db.query('company', limit: 1);

    if (mounted) {
      setState(() {
        _accounts = acc;
        _customers = cust;
        _vendors = vend;
        _employees = emp;
        _items = inv;
        _assets = ast;
        _company = comp.isNotEmpty ? comp.first : null;
      });
    }
  }

  Widget _buildChartOfAccountsTab() {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    String selectedType = DatabaseHelper.peachtreeAccountTypes.first;

    return StatefulBuilder(
      builder: (context, setTabState) {
        return Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Card(
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Chart of Accounts (15 Peachtree Types)', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1B5E20))),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(flex: 2, child: TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Account ID *', border: OutlineInputBorder(), isDense: true))),
                          const SizedBox(width: 8),
                          Expanded(flex: 3, child: TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Account Description *', border: OutlineInputBorder(), isDense: true))),
                        ],
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        value: selectedType,
                        decoration: const InputDecoration(labelText: 'Account Type', border: OutlineInputBorder(), isDense: true),
                        items: DatabaseHelper.peachtreeAccountTypes.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                        onChanged: (val) {
                          if (val != null) setTabState(() => selectedType = val);
                        },
                      ),
                      const SizedBox(height: 8),
                      ElevatedButton.icon(
                        onPressed: () async {
                          if (codeCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty) return;
                          await DatabaseHelper.instance.insertCustomAccount(
                            accountCode: codeCtrl.text,
                            accountName: nameCtrl.text,
                            accountType: selectedType,
                          );
                          codeCtrl.clear();
                          nameCtrl.clear();
                          await _refreshAll();
                        },
                        icon: const Icon(Icons.add),
                        label: const Text('Save Account'),
                        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1B5E20), foregroundColor: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: ListView.builder(
                  itemCount: _accounts.length,
                  itemBuilder: (_, i) {
                    final a = _accounts[i];
                    return ListTile(
                      dense: true,
                      title: Text('${a['account_code']} - ${a['account_name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('Type: ${a['account_type']} | IFRS: ${a['ifrs_category']} (${a['normal_balance']})'),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                        onPressed: () async {
                          final db = await DatabaseHelper.instance.database;
                          await db.delete('chart_of_accounts', where: 'account_code = ?', whereArgs: [a['account_code']]);
                          await _refreshAll();
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
    Widget _buildPartiesTab(String partyType) {
    final nameCtrl = TextEditingController();
    final tinCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    final limitCtrl = TextEditingController(text: '0');
    bool hasValidLicense = true;

    final list = partyType == 'Customer' ? _customers : _vendors;

    return StatefulBuilder(
      builder: (context, setTabState) {
        return Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Card(
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        partyType == 'Customer' ? 'Maintain Customers / Prospects' : 'Maintain Vendors',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1B5E20)),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(flex: 3, child: TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Name *', border: OutlineInputBorder(), isDense: true))),
                          const SizedBox(width: 8),
                          Expanded(flex: 2, child: TextField(controller: tinCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'TIN', border: OutlineInputBorder(), isDense: true))),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(child: TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone', border: OutlineInputBorder(), isDense: true))),
                          const SizedBox(width: 8),
                          Expanded(child: TextField(controller: addressCtrl, decoration: const InputDecoration(labelText: 'Address', border: OutlineInputBorder(), isDense: true))),
                        ],
                      ),
                      if (partyType == 'Customer') ...[
                        const SizedBox(height: 8),
                        TextField(controller: limitCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Credit Limit (ETB)', border: OutlineInputBorder(), isDense: true)),
                      ] else ...[
                        SwitchListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Valid Trade License & TIN (3% WHT | Unlicensed: 30%)'),
                          value: hasValidLicense,
                          onChanged: (v) => setTabState(() => hasValidLicense = v),
                        ),
                      ],
                      ElevatedButton.icon(
                        onPressed: () async {
                          if (nameCtrl.text.trim().isEmpty) return;
                          final db = await DatabaseHelper.instance.database;
                          await db.insert('parties', {
                            'party_type': partyType,
                            'name': nameCtrl.text.trim(),
                            'tin': tinCtrl.text.trim(),
                            'phone': phoneCtrl.text.trim(),
                            'address': addressCtrl.text.trim(),
                            'has_valid_license': hasValidLicense ? 1 : 0,
                            'credit_limit': double.tryParse(limitCtrl.text.trim()) ?? 0.0,
                          });
                          nameCtrl.clear();
                          tinCtrl.clear();
                          phoneCtrl.clear();
                          addressCtrl.clear();
                          await _refreshAll();
                        },
                        icon: const Icon(Icons.person_add),
                        label: Text('Save $partyType'),
                        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1B5E20), foregroundColor: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final p = list[i];
                    return ListTile(
                      dense: true,
                      title: Text('${p['name']} (TIN: ${p['tin'] ?? 'N/A'})', style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('Address: ${p['address'] ?? '-'} | Phone: ${p['phone'] ?? '-'}'),
                      trailing: partyType == 'Vendor'
                          ? Chip(
                              label: Text(p['has_valid_license'] == 1 ? '3% WHT' : '30% WHT', style: const TextStyle(fontSize: 11)),
                              backgroundColor: p['has_valid_license'] == 1 ? Colors.green.shade100 : Colors.red.shade100,
                            )
                          : Text('Limit: ${p['credit_limit']}'),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
    }
    Widget _buildEmployeesTab() {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final tinCtrl = TextEditingController();
    final salaryCtrl = TextEditingController();
    final transCtrl = TextEditingController(text: '0');
    final houseCtrl = TextEditingController(text: '0');
    final posAllowCtrl = TextEditingController(text: '0');

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Card(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Maintain Employees / Sales Reps', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1B5E20))),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(flex: 2, child: TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Emp ID *', border: OutlineInputBorder(), isDense: true))),
                      const SizedBox(width: 8),
                      Expanded(flex: 3, child: TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name *', border: OutlineInputBorder(), isDense: true))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: tinCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Employee TIN', border: OutlineInputBorder(), isDense: true))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: salaryCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Basic Salary *', border: OutlineInputBorder(), isDense: true))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: transCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Transport (Non-Tax)', border: OutlineInputBorder(), isDense: true))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: houseCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Housing Allow.', border: OutlineInputBorder(), isDense: true))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: posAllowCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Position Allow.', border: OutlineInputBorder(), isDense: true))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    onPressed: () async {
                      if (codeCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty || salaryCtrl.text.trim().isEmpty) return;
                      final db = await DatabaseHelper.instance.database;
                      await db.insert('employees', {
                        'emp_code': codeCtrl.text.trim(),
                        'full_name': nameCtrl.text.trim(),
                        'tin': tinCtrl.text.trim(),
                        'basic_salary': double.tryParse(salaryCtrl.text.trim()) ?? 0.0,
                        'transport_non_tax': double.tryParse(transCtrl.text.trim()) ?? 0.0,
                        'housing_allowance': double.tryParse(houseCtrl.text.trim()) ?? 0.0,
                        'position_allowance': double.tryParse(posAllowCtrl.text.trim()) ?? 0.0,
                        'is_active': 1,
                      });
                      codeCtrl.clear();
                      nameCtrl.clear();
                      tinCtrl.clear();
                      salaryCtrl.clear();
                      await _refreshAll();
                    },
                    icon: const Icon(Icons.badge),
                    label: const Text('Save Employee'),
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1B5E20), foregroundColor: Colors.white),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: ListView.builder(
              itemCount: _employees.length,
              itemBuilder: (_, i) {
                final e = _employees[i];
                return ListTile(
                  dense: true,
                  title: Text('${e['emp_code']} - ${e['full_name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('TIN: ${e['tin'] ?? 'N/A'} | Basic: ${e['basic_salary']} ETB'),
                  trailing: Switch(
                    value: e['is_active'] == 1,
                    onChanged: (val) async {
                      final db = await DatabaseHelper.instance.database;
                      await db.update('employees', {'is_active': val ? 1 : 0}, where: 'id = ?', whereArgs: [e['id']]);
                      await _refreshAll();
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
    }
    Widget _buildInventoryTab() {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final unitCtrl = TextEditingController(text: 'Pcs');
    final costCtrl = TextEditingController(text: '0');
    final priceCtrl = TextEditingController(text: '0');

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Card(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Maintain Inventory Items', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1B5E20))),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(flex: 2, child: TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Item ID *', border: OutlineInputBorder(), isDense: true))),
                      const SizedBox(width: 8),
                      Expanded(flex: 3, child: TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Description *', border: OutlineInputBorder(), isDense: true))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: unitCtrl, decoration: const InputDecoration(labelText: 'Stocking U/M', border: OutlineInputBorder(), isDense: true))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: costCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Last Unit Cost', border: OutlineInputBorder(), isDense: true))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Sales Price 1', border: OutlineInputBorder(), isDense: true))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    onPressed: () async {
                      if (codeCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty) return;
                      final db = await DatabaseHelper.instance.database;
                      await db.insert('inventory', {
                        'item_code': codeCtrl.text.trim(),
                        'item_name': nameCtrl.text.trim(),
                        'unit': unitCtrl.text.trim(),
                        'cost_price': double.tryParse(costCtrl.text.trim()) ?? 0.0,
                        'selling_price': double.tryParse(priceCtrl.text.trim()) ?? 0.0,
                      });
                      codeCtrl.clear();
                      nameCtrl.clear();
                      await _refreshAll();
                    },
                    icon: const Icon(Icons.add_box),
                    label: const Text('Save Item'),
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1B5E20), foregroundColor: Colors.white),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: ListView.builder(
              itemCount: _items.length,
              itemBuilder: (_, i) {
                final it = _items[i];
                return ListTile(
                  dense: true,
                  title: Text('${it['item_code']} - ${it['item_name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('Cost: ${it['cost_price']} | Price: ${it['selling_price']} | U/M: ${it['unit']}'),
                  trailing: Text('On Hand: ${it['qty_on_hand']}'),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFixedAssetsTab() {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    String selectedPool = 'Computers & Software (25%)';
    double rate = 25.0;

    return StatefulBuilder(
      builder: (context, setTabState) {
        return Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Card(
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Maintain Fixed Assets (Tax Depreciation Pools)', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1B5E20))),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(flex: 2, child: TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Asset ID *', border: OutlineInputBorder(), isDense: true))),
                          const SizedBox(width: 8),
                          Expanded(flex: 3, child: TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Asset Name *', border: OutlineInputBorder(), isDense: true))),
                        ],
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        value: selectedPool,
                        decoration: const InputDecoration(labelText: 'Depreciation Pool', border: OutlineInputBorder(), isDense: true),
                        items: const [
                          DropdownMenuItem(value: 'Buildings & Structures (5%)', child: Text('Buildings & Structures (5%)')),
                          DropdownMenuItem(value: 'Intangible Assets (10%)', child: Text('Intangible Assets (10%)')),
                          DropdownMenuItem(value: 'Vehicles, Machinery & Equipment (20%)', child: Text('Vehicles, Machinery & Equipment (20%)')),
                          DropdownMenuItem(value: 'Computers & Software (25%)', child: Text('Computers & Software (25%)')),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setTabState(() {
                              selectedPool = val;
                              if (val.contains('5%')) rate = 5.0;
                              if (val.contains('10%')) rate = 10.0;
                              if (val.contains('20%')) rate = 20.0;
                              if (val.contains('25%')) rate = 25.0;
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 8),
                      TextField(controller: costCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Acquisition Cost (ETB) *', border: OutlineInputBorder(), isDense: true)),
                      const SizedBox(height: 8),
                      ElevatedButton.icon(
                        onPressed: () async {
                          if (codeCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty || costCtrl.text.trim().isEmpty) return;
                          final db = await DatabaseHelper.instance.database;
                          await db.insert('fixed_assets', {
                            'asset_code': codeCtrl.text.trim(),
                            'asset_name': nameCtrl.text.trim(),
                            'asset_category': selectedPool,
                            'purchase_date': DateTime.now().toIso8601String().split('T')[0],
                            'cost': double.tryParse(costCtrl.text.trim()) ?? 0.0,
                            'depreciation_rate': rate,
                          });
                          codeCtrl.clear();
                          nameCtrl.clear();
                          costCtrl.clear();
                          await _refreshAll();
                        },
                        icon: const Icon(Icons.domain),
                        label: const Text('Save Fixed Asset'),
                        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1B5E20), foregroundColor: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: ListView.builder(
                  itemCount: _assets.length,
                  itemBuilder: (_, i) {
                    final a = _assets[i];
                    return ListTile(
                      dense: true,
                      title: Text('${a['asset_code']} - ${a['asset_name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('${a['asset_category']} | Cost: ${a['cost']} ETB'),
                      trailing: Text('${a['depreciation_rate']}%'),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
    Widget _buildCompanyAndSecurityTab() {
    final nameCtrl = TextEditingController(text: _company?['name'] ?? '');
    final tinCtrl = TextEditingController(text: _company?['tin'] ?? '');
    final vatCtrl = TextEditingController(text: _company?['vat_number'] ?? '');
    final addrCtrl = TextEditingController(text: _company?['address'] ?? '');
    final passCtrl = TextEditingController();

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Maintain Company Information', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1B5E20))),
                const SizedBox(height: 8),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Company Name', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: tinCtrl, decoration: const InputDecoration(labelText: 'TIN Number', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: vatCtrl, decoration: const InputDecoration(labelText: 'VAT Registration No', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: addrCtrl, decoration: const InputDecoration(labelText: 'Address', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  onPressed: () async {
                    if (_company == null) return;
                    final db = await DatabaseHelper.instance.database;
                    await db.update(
                      'company',
                      {
                        'name': nameCtrl.text.trim(),
                        'tin': tinCtrl.text.trim(),
                        'vat_number': vatCtrl.text.trim(),
                        'address': addrCtrl.text.trim(),
                      },
                      where: 'id = ?',
                      whereArgs: [_company!['id']],
                    );
                    await _refreshAll();
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Company Information Updated!')));
                  },
                  icon: const Icon(Icons.save),
                  label: const Text('Update Company Info'),
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1B5E20), foregroundColor: Colors.white),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Users / Set Up Passwords (Security)', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1B5E20))),
                const SizedBox(height: 8),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'New Admin / Accountant Password', border: OutlineInputBorder(), isDense: true),
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  onPressed: () async {
                    if (passCtrl.text.trim().isEmpty) return;
                    final db = await DatabaseHelper.instance.database;
                    await db.insert(
                      'app_settings',
                      {'key': 'admin_password', 'value': passCtrl.text.trim()},
                      conflictAlgorithm: ConflictAlgorithm.replace,
                    );
                    passCtrl.clear();
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password Saved Successfully!')));
                  },
                  icon: const Icon(Icons.lock),
                  label: const Text('Save Security Password'),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.blueGrey, foregroundColor: Colors.white),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 7,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Maintain (Peachtree Master Files)'),
          backgroundColor: const Color(0xFF1B5E20),
          foregroundColor: Colors.white,
          bottom: const TabBar(
            isScrollable: true,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.amber,
            tabs: [
              Tab(text: 'Chart of Accounts'),
              Tab(text: 'Customers'),
              Tab(text: 'Vendors'),
              Tab(text: 'Employees'),
              Tab(text: 'Inventory'),
              Tab(text: 'Fixed Assets'),
              Tab(text: 'Company & Users'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildChartOfAccountsTab(),
            _buildPartiesTab('Customer'),
            _buildPartiesTab('Vendor'),
            _buildEmployeesTab(),
            _buildInventoryTab(),
            _buildFixedAssetsTab(),
            _buildCompanyAndSecurityTab(),
          ],
        ),
      ),
    );
  }
}
