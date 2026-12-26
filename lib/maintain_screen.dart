import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'database_helper.dart';

class MaintainScreen extends StatefulWidget {
  const MaintainScreen({super.key});

  @override
  State<MaintainScreen> createState() => _MaintainScreenState();
}

class _MaintainScreenState extends State<MaintainScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final DatabaseHelper dbHelper = DatabaseHelper.instance;
  final NumberFormat fmt = NumberFormat('#,##0.00');

  List<Map<String, dynamic>> accounts = [];
  List<Map<String, dynamic>> customers = [];
  List<Map<String, dynamic>> vendors = [];
  List<Map<String, dynamic>> items = [];
  List<Map<String, dynamic>> employees = [];
  List<Map<String, dynamic>> assets = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 6, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    final db = await dbHelper.database;
    final accRes = await dbHelper.getChartOfAccounts();
    final custRes = await db.query('parties', where: "type = 'Customer'", orderBy: 'id DESC');
    final vendRes = await db.query('parties', where: "type = 'Vendor'", orderBy: 'id DESC');
    final itemRes = await db.query('inventory', orderBy: 'id DESC');
    final empRes = await db.query('employees', orderBy: 'id DESC');
    final assetRes = await db.query('fixed_assets', orderBy: 'id DESC');

    if (!mounted) return;
    setState(() {
      accounts = accRes;
      customers = custRes;
      vendors = vendRes;
      items = itemRes;
      employees = empRes;
      assets = assetRes;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Maintain Records & Chart of Accounts'),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.amber,
          tabs: const [
            Tab(icon: Icon(Icons.account_tree), text: 'Chart of Accounts'),
            Tab(icon: Icon(Icons.people), text: 'Customers'),
            Tab(icon: Icon(Icons.store), text: 'Vendors'),
            Tab(icon: Icon(Icons.inventory_2), text: 'Inventory'),
            Tab(icon: Icon(Icons.badge), text: 'Employees'),
            Tab(icon: Icon(Icons.business), text: 'Fixed Assets'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildAccountsTab(),
          _buildPartiesTab('Customer'),
          _buildPartiesTab('Vendor'),
          _buildInventoryTab(),
          _buildEmployeesTab(),
          _buildAssetsTab(),
        ],
      ),
    );
  }
    // ===========================================================================
  // TAB 1: ACCOUNTANT-CONTROLLED CHART OF ACCOUNTS
  // ===========================================================================
  Widget _buildAccountsTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _showAddAccountDialog,
                  icon: const Icon(Icons.add),
                  label: const Text('Register Account (ID No. & Account Name)'),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: accounts.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'No accounts registered yet.\nTap "Register Account" to enter your Account ID No. and Account Name.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView.builder(
                  itemCount: accounts.length,
                  itemBuilder: (context, index) {
                    final a = accounts[index];
                    final bal = (a['balance'] as num?)?.toDouble() ?? 0.0;
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: const Color(0xFF17365D),
                          child: Text(
                            a['account_id'].toString(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          '${a['account_id']} - ${a['account_name']}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          'Type: ${a['type']} | Liquidity Order: ${a['liquidity_order'] ?? 50} | Opening: ${fmt.format(bal)} ETB',
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.red),
                          onPressed: () async {
                            await dbHelper.deleteChartAccount(a['id'] as int);
                            _loadAll();
                          },
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _showAddAccountDialog() {
    final idCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final balCtrl = TextEditingController(text: '0.00');
    final liqCtrl = TextEditingController(text: '10');
    String type = 'Non-Current Asset';

    final accountTypes = [
      'Non-Current Asset',
      'Current Asset',
      'Equity',
      'Non-Current Liability',
      'Current Liability',
      'Revenue',
      'COGS',
      'Expense',
      'Drawings',
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Register Chart of Account'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: idCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Account ID No. (e.g., 1010, 1500, 4010)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Account Name',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: type,
                  decoration: const InputDecoration(
                    labelText: 'Account Classification',
                    border: OutlineInputBorder(),
                  ),
                  items: accountTypes
                      .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setDialogState(() {
                        type = v;
                        if (v == 'Non-Current Asset' || v == 'Non-Current Liability') {
                          liqCtrl.text = '10';
                        } else if (v == 'Current Asset' || v == 'Current Liability') {
                          liqCtrl.text = '50';
                        } else {
                          liqCtrl.text = '30';
                        }
                      });
                    }
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: liqCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Liquidity Order (1 = Less Liquid, 100 = Higher Liquid)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: balCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Beginning Balance (ETB)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (idCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty) return;
                await dbHelper.saveChartAccount(
                  accountId: idCtrl.text.trim(),
                  accountName: nameCtrl.text.trim(),
                  type: type,
                  liquidityOrder: int.tryParse(liqCtrl.text) ?? 50,
                  openingBalance: double.tryParse(balCtrl.text) ?? 0.0,
                );
                if (ctx.mounted) Navigator.pop(ctx);
                _loadAll();
              },
              child: const Text('Save Account'),
            ),
          ],
        ),
      ),
    );
  }
    // ===========================================================================
  // TAB 2 & 3: CUSTOMERS & VENDORS (3% VS 30% WHT LICENSE FLAG)
  // ===========================================================================
  Widget _buildPartiesTab(String partyType) {
    final list = partyType == 'Customer' ? customers : vendors;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _showAddPartyDialog(partyType),
                  icon: const Icon(Icons.person_add),
                  label: Text('Add New $partyType'),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? Center(child: Text('No ${partyType.toLowerCase()}s registered yet.'))
              : ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (context, index) {
                    final p = list[index];
                    final hasLic = (p['has_license'] ?? 1) == 1;
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: partyType == 'Customer' ? Colors.teal : Colors.indigo,
                          child: Text(
                            p['name'].toString().substring(0, 1).toUpperCase(),
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                        title: Text(
                          '${p['party_code'] ?? ''} ${p['name']}'.trim(),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          partyType == 'Vendor'
                              ? 'TIN: ${p['tin'] ?? 'N/A'} | ${hasLic ? 'Valid License (3% WHT)' : 'No License/TIN (30% WHT)'}'
                              : 'TIN: ${p['tin'] ?? 'N/A'} | Phone: ${p['phone'] ?? ''} | Limit: ${fmt.format((p['credit_limit'] as num?)?.toDouble() ?? 0.0)}',
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.red),
                          onPressed: () async {
                            final db = await dbHelper.database;
                            await db.delete('parties', where: 'id = ?', whereArgs: [p['id']]);
                            _loadAll();
                          },
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _showAddPartyDialog(String partyType) {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final tinCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final addrCtrl = TextEditingController();
    final limitCtrl = TextEditingController(text: '0');
    bool hasLicense = true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Add $partyType'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: codeCtrl,
                  decoration: InputDecoration(
                    labelText: '$partyType ID / Code',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: '$partyType Name',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: tinCtrl,
                  decoration: const InputDecoration(
                    labelText: 'TIN Number (10 Digits)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: phoneCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Phone Number',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: addrCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Address / City',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (partyType == 'Customer') ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: limitCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Credit Limit (ETB)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
                if (partyType == 'Vendor')
                  SwitchListTile(
                    title: const Text('Valid Trade License & TIN'),
                    subtitle: Text(
                      hasLicense
                          ? '3% Withholding Tax applies'
                          : '30% Withholding Tax applies',
                    ),
                    value: hasLicense,
                    onChanged: (v) => setDialogState(() => hasLicense = v),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final db = await dbHelper.database;
                await db.insert('parties', {
                  'type': partyType,
                  'party_code': codeCtrl.text.trim(),
                  'name': nameCtrl.text.trim(),
                  'tin': tinCtrl.text.trim(),
                  'phone': phoneCtrl.text.trim(),
                  'address': addrCtrl.text.trim(),
                  'credit_limit': double.tryParse(limitCtrl.text) ?? 0.0,
                  'has_license': hasLicense ? 1 : 0,
                  'balance': 0.0,
                });
                if (ctx.mounted) Navigator.pop(ctx);
                _loadAll();
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // TAB 4: INVENTORY & SERVICES (MEASUREMENTS DROPDOWN & SAVE FIX)
  // ===========================================================================
  Widget _buildInventoryTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _showAddItemDialog,
                  icon: const Icon(Icons.add_box),
                  label: const Text('Add Inventory Item / Service'),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? const Center(child: Text('No inventory items registered yet.'))
              : ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFF087E6B),
                          child: Icon(Icons.inventory_2, color: Colors.white, size: 18),
                        ),
                        title: Text(
                          '${item['item_code'] ?? ''} - ${item['item_name']}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          'On Hand: ${item['quantity_on_hand']} ${item['unit']} | Cost: ${fmt.format((item['unit_cost'] as num?)?.toDouble() ?? 0.0)} | Price: ${fmt.format((item['selling_price'] as num?)?.toDouble() ?? 0.0)} | VAT: ${item['vat_type']}',
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.red),
                          onPressed: () async {
                            final db = await dbHelper.database;
                            await db.delete('inventory', where: 'id = ?', whereArgs: [item['id']]);
                            _loadAll();
                          },
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _showAddItemDialog() {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '0');
    final costCtrl = TextEditingController(text: '0');
    final priceCtrl = TextEditingController(text: '0');
    final salesAccCtrl = TextEditingController();
    final invAccCtrl = TextEditingController();
    final cogsAccCtrl = TextEditingController();
        String selectedMeasurement = 'PCs';
    String vatType = '15% Standard';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Add Inventory Item / Service'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: codeCtrl,
                  decoration: const InputDecoration(labelText: 'Item Code / SKU', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Item / Service Name', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: selectedMeasurement,
                        decoration: const InputDecoration(
                          labelText: 'Measurements',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'Unit', child: Text('Unit')),
                          DropdownMenuItem(value: 'PCs', child: Text('PCs')),
                          DropdownMenuItem(value: 'Kg', child: Text('Kg')),
                          DropdownMenuItem(value: 'Ltr', child: Text('Ltr')),
                          DropdownMenuItem(value: 'Package', child: Text('Package')),
                        ],
                        onChanged: (v) {
                          if (v != null) setDialogState(() => selectedMeasurement = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: qtyCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Opening Qty', border: OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: costCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Unit Cost (ETB)', border: OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: priceCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Selling Price', border: OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: vatType,
                  decoration: const InputDecoration(labelText: 'VAT Category', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: '15% Standard', child: Text('15% Standard')),
                    DropdownMenuItem(value: '0% Zero-Rated', child: Text('0% Zero-Rated')),
                    DropdownMenuItem(value: 'Exempt', child: Text('Exempt')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => vatType = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: salesAccCtrl,
                  decoration: const InputDecoration(labelText: 'GL Sales Account ID (Optional)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: invAccCtrl,
                  decoration: const InputDecoration(labelText: 'GL Inventory Account ID (Optional)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: cogsAccCtrl,
                  decoration: const InputDecoration(labelText: 'GL COGS Account ID (Optional)', border: OutlineInputBorder()),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Please enter Item / Service Name.')),
                  );
                  return;
                }
                await dbHelper.saveInventoryItem({
                  'item_code': codeCtrl.text.trim(),
                  'item_name': nameCtrl.text.trim(),
                  'unit': selectedMeasurement,
                  'quantity_on_hand': double.tryParse(qtyCtrl.text) ?? 0.0,
                  'unit_cost': double.tryParse(costCtrl.text) ?? 0.0,
                  'selling_price': double.tryParse(priceCtrl.text) ?? 0.0,
                  'vat_type': vatType,
                  'sales_account_id': salesAccCtrl.text.trim(),
                  'inventory_account_id': invAccCtrl.text.trim(),
                  'cogs_account_id': cogsAccCtrl.text.trim(),
                });
                if (ctx.mounted) Navigator.pop(ctx);
                await _loadAll();
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Inventory Item Saved Successfully!')),
                );
              },
              child: const Text('Save Item'),
            ),
          ],
        ),
      ),
    );
  }
    // ===========================================================================
  // TAB 5: EMPLOYEES (HIRING DATE & EMERGENCY CONTACT)
  // ===========================================================================
  Widget _buildEmployeesTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _showAddEmployeeDialog,
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('Add Employee'),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: employees.isEmpty
              ? const Center(child: Text('No employees registered yet.'))
              : ListView.builder(
                  itemCount: employees.length,
                  itemBuilder: (context, index) {
                    final e = employees[index];
                    final isPerm = (e['is_permanent'] ?? 1) == 1;
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFF17365D),
                          child: Icon(Icons.badge, color: Colors.white, size: 18),
                        ),
                        title: Text(
                          '${e['emp_code'] ?? ''} ${e['full_name']}'.trim(),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          'TIN: ${e['tin'] ?? 'N/A'} | Hired: ${e['hiring_date'] ?? '-'} | Basic: ${fmt.format((e['basic_salary'] as num?)?.toDouble() ?? 0.0)} | ${isPerm ? 'Permanent' : 'Contract'}\nEmergency: ${e['emergency_name'] ?? '-'} (${e['emergency_phone'] ?? '-'})',
                        ),
                        isThreeLine: true,
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.red),
                          onPressed: () async {
                            final db = await dbHelper.database;
                            await db.delete('employees', where: 'id = ?', whereArgs: [e['id']]);
                            _loadAll();
                          },
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _showAddEmployeeDialog() {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final tinCtrl = TextEditingController();
    final posCtrl = TextEditingController();
    final hiringDateCtrl = TextEditingController(text: DateFormat('yyyy-MM-dd').format(DateTime.now()));
    final emergNameCtrl = TextEditingController();
    final emergPhoneCtrl = TextEditingController();
    final salaryCtrl = TextEditingController(text: '0');
    final taxAllowCtrl = TextEditingController(text: '0');
    final nonTaxAllowCtrl = TextEditingController(text: '0');
    bool isPermanent = true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Register Employee'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: codeCtrl,
                  decoration: const InputDecoration(labelText: 'Employee ID / Code', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Full Name', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: tinCtrl,
                  decoration: const InputDecoration(labelText: 'Employee TIN', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: posCtrl,
                  decoration: const InputDecoration(labelText: 'Position / Job Title', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: hiringDateCtrl,
                  readOnly: true,
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: DateTime.tryParse(hiringDateCtrl.text) ?? DateTime.now(),
                      firstDate: DateTime(1990),
                      lastDate: DateTime(2050),
                    );
                    if (picked != null) {
                      setDialogState(() => hiringDateCtrl.text = DateFormat('yyyy-MM-dd').format(picked));
                    }
                  },
                  decoration: const InputDecoration(
                    labelText: 'Hiring Date',
                    border: OutlineInputBorder(),
                    suffixIcon: Icon(Icons.calendar_month),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: emergNameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Emergency Contact Name',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: emergPhoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Emergency Contact Phone No.',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: salaryCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Basic Monthly Salary (ETB)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: taxAllowCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Taxable Allowance (ETB)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nonTaxAllowCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Non-Taxable Transport Allowance', border: OutlineInputBorder()),
                ),
                SwitchListTile(
                  title: const Text('Permanent Employee'),
                  subtitle: const Text('Applies 7% Employee & 11% Employer Pension'),
                  value: isPermanent,
                  onChanged: (v) => setDialogState(() => isPermanent = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final db = await dbHelper.database;
                await db.insert('employees', {
                  'emp_code': codeCtrl.text.trim(),
                  'full_name': nameCtrl.text.trim(),
                  'tin': tinCtrl.text.trim(),
                  'position': posCtrl.text.trim(),
                  'hiring_date': hiringDateCtrl.text.trim(),
                  'emergency_name': emergNameCtrl.text.trim(),
                  'emergency_phone': emergPhoneCtrl.text.trim(),
                  'basic_salary': double.tryParse(salaryCtrl.text) ?? 0.0,
                  'taxable_allowance': double.tryParse(taxAllowCtrl.text) ?? 0.0,
                  'non_taxable_allowance': double.tryParse(nonTaxAllowCtrl.text) ?? 0.0,
                  'is_permanent': isPermanent ? 1 : 0,
                });
                if (ctx.mounted) Navigator.pop(ctx);
                _loadAll();
              },
              child: const Text('Save Employee'),
            ),
          ],
        ),
      ),
    );
  }
    // ===========================================================================
  // TAB 6: FIXED ASSETS (LINKED WITH CHART OF ACCOUNTS + SAVE FIX)
  // ===========================================================================
  Widget _buildAssetsTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _showAddAssetDialog,
                  icon: const Icon(Icons.add_business),
                  label: const Text('Register Fixed Asset (Linked to Chart of Accounts)'),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: assets.isEmpty
              ? const Center(child: Text('No fixed assets registered yet.'))
              : ListView.builder(
                  itemCount: assets.length,
                  itemBuilder: (context, index) {
                    final a = assets[index];
                    final cost = (a['cost'] as num?)?.toDouble() ?? 0.0;
                    final rate = (a['depreciation_rate'] as num?)?.toDouble() ?? 20.0;
                    final accum = (a['accumulated_depreciation'] as num?)?.toDouble() ?? 0.0;
                    final nbv = (cost - accum).clamp(0.0, double.infinity);

                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    '${a['asset_code'] ?? ''} - ${a['asset_name']} (${rate.toStringAsFixed(0)}%)',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                                  onPressed: () async {
                                    final db = await dbHelper.database;
                                    await db.delete('fixed_assets', where: 'id = ?', whereArgs: [a['id']]);
                                    _loadAll();
                                  },
                                ),
                              ],
                            ),
                            Text(
                              'Cost: ${fmt.format(cost)} | Accum. Dep: ${fmt.format(accum)} | Net Book Value: ${fmt.format(nbv)}',
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () => _postDepreciation(a, isMonthly: true),
                                  icon: const Icon(Icons.calendar_view_month, size: 16),
                                  label: const Text('Post Monthly Dep.'),
                                ),
                                const SizedBox(width: 8),
                                ElevatedButton.icon(
                                  onPressed: () => _postDepreciation(a, isMonthly: false),
                                  icon: const Icon(Icons.trending_down, size: 16),
                                  label: const Text('Post Annual Dep.'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _postDepreciation(Map<String, dynamic> asset, {required bool isMonthly}) async {
    final cost = (asset['cost'] as num?)?.toDouble() ?? 0.0;
    final rate = (asset['depreciation_rate'] as num?)?.toDouble() ?? 20.0;
    final accum = (asset['accumulated_depreciation'] as num?)?.toDouble() ?? 0.0;
    final remaining = (cost - accum).clamp(0.0, double.infinity);
    if (remaining <= 0) return;

    final annualDep = cost * (rate / 100.0);
    final depAmount = (isMonthly ? (annualDep / 12.0) : annualDep).clamp(0.0, remaining);
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final expAcc = (asset['dep_expense_account']?.toString().trim() ?? '').isNotEmpty
        ? asset['dep_expense_account'].toString()
        : '6300';
    final accumAcc = (asset['accum_dep_account']?.toString().trim() ?? '').isNotEmpty
        ? asset['accum_dep_account'].toString()
        : '1590';

    final db = await dbHelper.database;
    await db.update(
      'fixed_assets',
      {'accumulated_depreciation': accum + depAmount},
      where: 'id = ?',
      whereArgs: [asset['id']],
    );

    await dbHelper.postJournalLine(
      date: today,
      referenceNo: 'DEP-${asset['asset_code'] ?? asset['id']}',
      accountId: expAcc,
      accountName: 'Depreciation Expense',
      description: '${isMonthly ? 'Monthly' : 'Annual'} Depreciation - ${asset['asset_name']}',
      debit: depAmount,
      sourceType: 'Depreciation',
    );
    await dbHelper.postJournalLine(
      date: today,
      referenceNo: 'DEP-${asset['asset_code'] ?? asset['id']}',
      accountId: accumAcc,
      accountName: 'Accumulated Depreciation',
      description: 'Accumulated Depreciation - ${asset['asset_name']}',
      credit: depAmount,
      sourceType: 'Depreciation',
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Posted ${fmt.format(depAmount)} ETB depreciation to General Ledger.')),
    );
    _loadAll();
  }

  void _showAddAssetDialog() {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final costCtrl = TextEditingController(text: '0');
    final dateCtrl = TextEditingController(text: DateFormat('yyyy-MM-dd').format(DateTime.now()));
    String? selectedAssetAccountId;
    String? selectedExpAccountId;
    String? selectedAccumAccountId;
    double rate = 20.0;

    final nonCurrentAssetAccounts = accounts.where((a) => a['type'] == 'Non-Current Asset').toList();
    final assetDropdownSource = nonCurrentAssetAccounts.isNotEmpty ? nonCurrentAssetAccounts : accounts;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Register Fixed Asset'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: selectedAssetAccountId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Select Asset from Chart of Accounts',
                    border: OutlineInputBorder(),
                  ),
                  items: assetDropdownSource.map((a) {
                    final id = a['account_id'].toString();
                    final name = a['account_name'].toString();
                    return DropdownMenuItem<String>(
                      value: id,
                      child: Text('$id - $name', overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val == null) return;
                    final matched = accounts.firstWhere((a) => a['account_id'].toString() == val);
                    setDialogState(() {
                      selectedAssetAccountId = val;
                      codeCtrl.text = matched['account_id'].toString();
                      nameCtrl.text = matched['account_name'].toString();
                    });
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: codeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Asset ID (Linked from Chart of Accounts)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Asset Name (Linked from Chart of Accounts)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: costCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Acquisition Cost (ETB)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<double>(
                  value: rate,
                  decoration: const InputDecoration(labelText: 'Tax Depreciation Rate', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 25.0, child: Text('25% - Computers, Software & Data Equipment')),
                    DropdownMenuItem(value: 20.0, child: Text('20% - Vehicles, Machinery & Furniture')),
                    DropdownMenuItem(value: 15.0, child: Text('15% - Special Industrial Equipment')),
                                        DropdownMenuItem(value: 10.0, child: Text('10% - Intangible Assets')),
                    DropdownMenuItem(value: 5.0, child: Text('5% - Buildings & Constructions')),
                    DropdownMenuItem(value: 0.0, child: Text('0% - Land (Non-Depreciable)')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => rate = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: dateCtrl,
                  readOnly: true,
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: DateTime.tryParse(dateCtrl.text) ?? DateTime.now(),
                      firstDate: DateTime(1990),
                      lastDate: DateTime(2050),
                    );
                    if (picked != null) {
                      setDialogState(() => dateCtrl.text = DateFormat('yyyy-MM-dd').format(picked));
                    }
                  },
                  decoration: const InputDecoration(
                    labelText: 'Purchase Date',
                    border: OutlineInputBorder(),
                    suffixIcon: Icon(Icons.calendar_month),
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: selectedExpAccountId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Depreciation Expense Account (Optional)',
                    border: OutlineInputBorder(),
                  ),
                  items: accounts.map((a) {
                    final id = a['account_id'].toString();
                    return DropdownMenuItem<String>(
                      value: id,
                      child: Text('$id - ${a['account_name']}', overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: (v) => setDialogState(() => selectedExpAccountId = v),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: selectedAccumAccountId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Accumulated Depreciation Account (Optional)',
                    border: OutlineInputBorder(),
                  ),
                  items: accounts.map((a) {
                    final id = a['account_id'].toString();
                    return DropdownMenuItem<String>(
                      value: id,
                      child: Text('$id - ${a['account_name']}', overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: (v) => setDialogState(() => selectedAccumAccountId = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Please select or enter Asset Name.')),
                  );
                  return;
                }
                await dbHelper.saveFixedAsset({
                  'asset_code': codeCtrl.text.trim(),
                  'asset_name': nameCtrl.text.trim(),
                  'cost': double.tryParse(costCtrl.text) ?? 0.0,
                  'depreciation_rate': rate,
                  'purchase_date': dateCtrl.text.trim(),
                  'accumulated_depreciation': 0.0,
                  'asset_account': selectedAssetAccountId ?? codeCtrl.text.trim(),
                  'dep_expense_account': selectedExpAccountId ?? '',
                  'accum_dep_account': selectedAccumAccountId ?? '',
                });
                if (ctx.mounted) Navigator.pop(ctx);
                await _loadAll();
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Fixed Asset Saved Successfully!')),
                );
              },
              child: const Text('Save Asset'),
            ),
          ],
        ),
      ),
    );
  }
}
