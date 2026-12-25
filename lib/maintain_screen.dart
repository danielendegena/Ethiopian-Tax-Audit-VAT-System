import 'package:flutter/material.dart';
import 'database_helper.dart';

class MaintainScreen extends StatefulWidget {
  const MaintainScreen({super.key});

  @override
  State<MaintainScreen> createState() => _MaintainScreenState();
}

class _MaintainScreenState extends State<MaintainScreen> {
  final DatabaseHelper _dbHelper = DatabaseHelper();

  List<Map<String, dynamic>> _accounts = [];
  List<Map<String, dynamic>> _customers = [];
  List<Map<String, dynamic>> _vendors = [];
  List<Map<String, dynamic>> _inventory = [];
  List<Map<String, dynamic>> _assets = [];
  List<Map<String, dynamic>> _employees = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAllMasterData();
  }

  Future<void> _loadAllMasterData() async {
    setState(() => _isLoading = true);
    final db = await _dbHelper.database;

    _accounts = await db.query('chart_of_accounts', orderBy: 'liquidity_rank ASC, account_id ASC');
    _customers = await db.query('customers', orderBy: 'id DESC');
    _vendors = await db.query('vendors', orderBy: 'id DESC');
    _inventory = await db.query('inventory', orderBy: 'id DESC');
    _assets = await db.query('fixed_assets', orderBy: 'id DESC');
    _employees = await db.query('employees', orderBy: 'id DESC');

    setState(() => _isLoading = false);
  }

  void _showAddAccountDialog() {
    final idCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final balCtrl = TextEditingController(text: '0');
    String accType = 'Non-Current Asset';

    final types = [
      'Non-Current Asset',
      'Current Asset',
      'Capital',
      'Non-Current Liability',
      'Current Liability',
      'Revenue',
      'Expense',
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setS) => AlertDialog(
          title: const Text('Maintain Chart of Accounts'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: idCtrl,
                  decoration: const InputDecoration(labelText: 'Account ID (e.g. 1150)', border: OutlineInputBorder(), isDense: true),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Account Description', border: OutlineInputBorder(), isDense: true),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: accType,
                  decoration: const InputDecoration(labelText: 'Account Type (IFRS Order)', border: OutlineInputBorder(), isDense: true),
                  items: types.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                  onChanged: (v) {
                    if (v != null) setS(() => accType = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: balCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Beginning Balance (ETB)', border: OutlineInputBorder(), isDense: true),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (idCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty) return;
                int rank = types.indexOf(accType) + 1;
                final db = await _dbHelper.database;
                await db.insert('chart_of_accounts', {
                  'account_id': idCtrl.text.trim(),
                  'account_name': nameCtrl.text.trim(),
                  'account_type': accType,
                  'liquidity_rank': rank,
                  'beginning_balance': double.tryParse(balCtrl.text) ?? 0.0,
                });
                if (mounted) Navigator.pop(ctx);
                _loadAllMasterData();
              },
              child: const Text('Save Account'),
            ),
          ],
        ),
      ),
    );
  }
    void _showAddCustomerDialog() {
    final idCtrl = TextEditingController(text: 'CUST-${_customers.length + 101}');
    final nameCtrl = TextEditingController();
    final tinCtrl = TextEditingController();
    final vatCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    final balCtrl = TextEditingController(text: '0');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Maintain Customers / Prospects'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: idCtrl, decoration: const InputDecoration(labelText: 'Customer ID', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Customer Name *', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: tinCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'TIN No', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: vatCtrl, decoration: const InputDecoration(labelText: 'VAT Reg No', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone No', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: addressCtrl, decoration: const InputDecoration(labelText: 'Address', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: balCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Beginning Receivable (ETB)', border: OutlineInputBorder(), isDense: true)),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              final db = await _dbHelper.database;
              await db.insert('customers', {
                'customer_id': idCtrl.text.trim(),
                'name': nameCtrl.text.trim(),
                'tin_no': tinCtrl.text.trim(),
                'vat_no': vatCtrl.text.trim(),
                'phone': phoneCtrl.text.trim(),
                'address': addressCtrl.text.trim(),
                'beginning_balance': double.tryParse(balCtrl.text) ?? 0.0,
              });
              if (mounted) Navigator.pop(ctx);
              _loadAllMasterData();
            },
            child: const Text('Save Customer'),
          ),
        ],
      ),
    );
  }

  void _showAddVendorDialog() {
    final idCtrl = TextEditingController(text: 'VEND-${_vendors.length + 101}');
    final nameCtrl = TextEditingController();
    final tinCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    bool hasLicense = true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setS) => AlertDialog(
          title: const Text('Maintain Vendors (አቅራቢዎች)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: idCtrl, decoration: const InputDecoration(labelText: 'Vendor ID', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Vendor Name *', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: tinCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Vendor TIN No', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone No', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: addressCtrl, decoration: const InputDecoration(labelText: 'Address', border: OutlineInputBorder(), isDense: true)),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Valid Business License (3% WHT)', style: TextStyle(fontSize: 13)),
                  subtitle: const Text('ካልተመረጠ 30% WHT ያለ ንግድ ፈቃድ ይታሰባል', style: TextStyle(fontSize: 11)),
                  value: hasLicense,
                  onChanged: (v) => setS(() => hasLicense = v ?? true),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final db = await _dbHelper.database;
                await db.insert('vendors', {
                  'vendor_id': idCtrl.text.trim(),
                  'name': nameCtrl.text.trim(),
                  'tin_no': tinCtrl.text.trim(),
                  'has_valid_license': hasLicense ? 1 : 0,
                  'phone': phoneCtrl.text.trim(),
                  'address': addressCtrl.text.trim(),
                });
                if (mounted) Navigator.pop(ctx);
                _loadAllMasterData();
              },
              child: const Text('Save Vendor'),
            ),
          ],
        ),
      ),
    );
  }
    void _showAddInventoryDialog() {
    final idCtrl = TextEditingController(text: 'ITEM-${_inventory.length + 101}');
    final descCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '0');
    String vatStatus = 'Standard 15%';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setS) => AlertDialog(
          title: const Text('Maintain Inventory Items'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: idCtrl, decoration: const InputDecoration(labelText: 'Item ID', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Item Description *', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: costCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Unit Cost (ETB)', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Selling Price (ETB)', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Beginning Qty on Hand', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: vatStatus,
                  decoration: const InputDecoration(labelText: 'VAT Tax Type', border: OutlineInputBorder(), isDense: true),
                  items: ['Standard 15%', 'Zero-Rated 0%', 'Exempt'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                  onChanged: (v) {
                    if (v != null) setS(() => vatStatus = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (descCtrl.text.trim().isEmpty) return;
                final db = await _dbHelper.database;
                await db.insert('inventory', {
                  'item_id': idCtrl.text.trim(),
                  'description': descCtrl.text.trim(),
                  'item_class': 'Stock Item',
                  'unit_cost': double.tryParse(costCtrl.text) ?? 0.0,
                  'selling_price': double.tryParse(priceCtrl.text) ?? 0.0,
                  'qty_on_hand': double.tryParse(qtyCtrl.text) ?? 0.0,
                  'vat_status': vatStatus,
                });
                if (mounted) Navigator.pop(ctx);
                _loadAllMasterData();
              },
              child: const Text('Save Item'),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddAssetDialog() {
    final idCtrl = TextEditingController(text: 'FA-${_assets.length + 101}');
    final nameCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    String pool = 'Computers & Software (25%)';
    double rate = 0.25;

    final pools = {
      'Computers & Software (25%)': 0.25,
      'Vehicles, Machinery & Furniture (20%)': 0.20,
      'Buildings & Structures (5%)': 0.05,
    };

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setS) => AlertDialog(
          title: const Text('Maintain Fixed Assets (Tax Pools)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: idCtrl, decoration: const InputDecoration(labelText: 'Asset ID', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Fixed Asset Name *', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: pool,
                  decoration: const InputDecoration(labelText: 'MoR Depreciation Pool', border: OutlineInputBorder(), isDense: true),
                  items: pools.keys.map((p) => DropdownMenuItem(value: p, child: Text(p, style: const TextStyle(fontSize: 12)))).toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setS(() {
                        pool = v;
                        rate = pools[v]!;
                      });
                    }
                  },
                ),
                const SizedBox(height: 8),
                TextField(controller: costCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Acquisition Cost (ETB) *', border: OutlineInputBorder(), isDense: true)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final db = await _dbHelper.database;
                await db.insert('fixed_assets', {
                  'asset_id': idCtrl.text.trim(),
                  'asset_name': nameCtrl.text.trim(),
                  'pool_category': pool,
                  'cost': double.tryParse(costCtrl.text) ?? 0.0,
                  'depreciation_rate': rate,
                  'purchase_date': DateTime.now().toIso8601String().substring(0, 10),
                });
                if (mounted) Navigator.pop(ctx);
                _loadAllMasterData();
              },
              child: const Text('Save Asset'),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddEmployeeDialog() {
    final idCtrl = TextEditingController(text: 'EMP-${_employees.length + 101}');
    final nameCtrl = TextEditingController();
    final posCtrl = TextEditingController();
    final salCtrl = TextEditingController();
    final allowCtrl = TextEditingController(text: '0');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Maintain Employees (Payroll Master)'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: idCtrl, decoration: const InputDecoration(labelText: 'Employee ID', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name *', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: posCtrl, decoration: const InputDecoration(labelText: 'Position / Title', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: salCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Basic Salary (ETB) *', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: allowCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Taxable Allowance (ETB)', border: OutlineInputBorder(), isDense: true)),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              final db = await _dbHelper.database;
              await db.insert('employees', {
                'emp_id': idCtrl.text.trim(),
                'full_name': nameCtrl.text.trim(),
                'position': posCtrl.text.trim(),
                'basic_salary': double.tryParse(salCtrl.text) ?? 0.0,
                'taxable_allowance': double.tryParse(allowCtrl.text) ?? 0.0,
                'non_taxable_allowance': 0.0,
              });
              if (mounted) Navigator.pop(ctx);
              _loadAllMasterData();
            },
            child: const Text('Save Employee'),
          ),
        ],
      ),
    );
  }
    @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 6,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Master Records & Maintain Center'),
          backgroundColor: Colors.blueGrey.shade900,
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
              Tab(text: 'Inventory'),
              Tab(text: 'Fixed Assets'),
              Tab(text: 'Employees'),
            ],
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  _buildTabList(
                    btnLabel: '+ New Account (COA)',
                    onAdd: _showAddAccountDialog,
                    items: _accounts,
                    itemBuilder: (a) => ListTile(
                      leading: CircleAvatar(child: Text('${a['account_id']}', style: const TextStyle(fontSize: 11))),
                      title: Text('${a['account_name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('${a['account_type']}'),
                      trailing: Text('${(a['beginning_balance'] as num).toStringAsFixed(2)} ETB'),
                    ),
                  ),
                  _buildTabList(
                    btnLabel: '+ New Customer',
                    onAdd: _showAddCustomerDialog,
                    items: _customers,
                    itemBuilder: (c) => ListTile(
                      title: Text('${c['name']} (${c['customer_id']})', style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('TIN: ${c['tin_no']} | VAT: ${c['vat_no']}'),
                      trailing: Text('${(c['beginning_balance'] as num).toStringAsFixed(2)} ETB'),
                    ),
                  ),
                  _buildTabList(
                    btnLabel: '+ New Vendor',
                    onAdd: _showAddVendorDialog,
                    items: _vendors,
                    itemBuilder: (v) => ListTile(
                      title: Text('${v['name']} (${v['vendor_id']})', style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('TIN: ${v['tin_no']} | ${(v['has_valid_license'] == 1) ? "3% WHT (Licensed)" : "30% WHT (No License)"}'),
                    ),
                  ),
                  _buildTabList(
                    btnLabel: '+ New Inventory Item',
                    onAdd: _showAddInventoryDialog,
                    items: _inventory,
                    itemBuilder: (i) => ListTile(
                      title: Text('${i['description']} (${i['item_id']})', style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('Cost: ${i['unit_cost']} | Price: ${i['selling_price']} | ${i['vat_status']}'),
                      trailing: Text('Qty: ${i['qty_on_hand']}'),
                    ),
                  ),
                  _buildTabList(
                    btnLabel: '+ New Fixed Asset',
                    onAdd: _showAddAssetDialog,
                    items: _assets,
                    itemBuilder: (fa) => ListTile(
                      title: Text('${fa['asset_name']} (${fa['asset_id']})', style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('${fa['pool_category']}'),
                      trailing: Text('${(fa['cost'] as num).toStringAsFixed(2)} ETB'),
                    ),
                  ),
                  _buildTabList(
                    btnLabel: '+ New Employee',
                    onAdd: _showAddEmployeeDialog,
                    items: _employees,
                    itemBuilder: (e) => ListTile(
                      title: Text('${e['full_name']} (${e['emp_id']})', style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('${e['position']} | Allowance: ${e['taxable_allowance']}'),
                      trailing: Text('${(e['basic_salary'] as num).toStringAsFixed(2)} ETB'),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildTabList({
    required String btnLabel,
    required VoidCallback onAdd,
    required List<Map<String, dynamic>> items,
    required Widget Function(Map<String, dynamic>) itemBuilder,
  }) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(10),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blueGrey.shade800,
                foregroundColor: Colors.white,
              ),
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: Text(btnLabel),
            ),
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? const Center(child: Text('No records found. Tap button above to add.'))
              : ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (ctx, i) => Card(
                    margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    child: itemBuilder(items[i]),
                  ),
                ),
        ),
      ],
    );
  }
}
