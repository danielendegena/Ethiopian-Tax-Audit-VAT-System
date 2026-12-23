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
  final dbHelper = DatabaseHelper.instance;
  final NumberFormat _currencyFmt = NumberFormat('#,##0.00', 'en_US');

  List<Map<String, dynamic>> _accounts = [];
  List<Map<String, dynamic>> _customers = [];
  List<Map<String, dynamic>> _vendors = [];
  List<Map<String, dynamic>> _inventory = [];
  List<Map<String, dynamic>> _employees = [];
  List<Map<String, dynamic>> _fixedAssets = [];

  bool _isLoading = true;

  final List<Map<String, dynamic>> _etDepreciationRates = [
    {'rate': 25.0, 'label': '25% - Computers, Software & Data Processing'},
    {'rate': 20.0, 'label': '20% - Vehicles, Office Furniture & Plant'},
    {'rate': 15.0, 'label': '15% - Specialized & Construction Machinery'},
    {'rate': 10.0, 'label': '10% - Intangible Assets (10 Years)'},
    {'rate': 5.0, 'label': '5% - Buildings & Structures'},
    {'rate': 0.0, 'label': '0% - Land & Non-Depreciable Assets'},
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 6, vsync: this);
    _loadAllData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAllData() async {
    setState(() => _isLoading = true);
    final db = await dbHelper.database;

    final accounts = await db.query('chart_of_accounts', orderBy: 'account_id ASC');
    final customers = await db.query('parties',
        where: 'type = ?', whereArgs: ['Customer'], orderBy: 'name ASC');
    final vendors = await db.query('parties',
        where: 'type = ?', whereArgs: ['Vendor'], orderBy: 'name ASC');
    final inventory = await db.query('inventory', orderBy: 'item_code ASC');
    final employees = await db.query('employees', orderBy: 'full_name ASC');
    final fixedAssets = await db.query('fixed_assets', orderBy: 'id DESC');

    if (mounted) {
      setState(() {
        _accounts = accounts;
        _customers = customers;
        _vendors = vendors;
        _inventory = inventory;
        _employees = employees;
        _fixedAssets = fixedAssets;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Maintain (መዝገብ ማስተዳደሪያ)'),
        backgroundColor: Colors.teal.shade800,
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          indicatorColor: Colors.amber,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(icon: Icon(Icons.account_balance), text: 'Chart of Accounts'),
            Tab(icon: Icon(Icons.people), text: 'Customers (ደንበኞች)'),
            Tab(icon: Icon(Icons.store), text: 'Vendors (አቅራቢዎች)'),
            Tab(icon: Icon(Icons.inventory_2), text: 'Inventory (ዕቃዎች)'),
            Tab(icon: Icon(Icons.badge), text: 'Employees (ሰራተኞች)'),
            Tab(icon: Icon(Icons.business), text: 'Fixed Assets (ቋሚ ንብረቶች)'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildAccountsTab(),
                _buildPartiesTab('Customer'),
                _buildPartiesTab('Vendor'),
                _buildInventoryTab(),
                _buildEmployeesTab(),
                _buildFixedAssetsTab(),
              ],
            ),
    );
  }
    // 1. CHART OF ACCOUNTS TAB
  Widget _buildAccountsTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('ጠቅላላ የሂሳብ መደቦች (${_accounts.length})',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ElevatedButton.icon(
                onPressed: () => _showAccountDialog(),
                icon: const Icon(Icons.add),
                label: const Text('አዲስ ሂሳብ ጨምር'),
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal.shade700, foregroundColor: Colors.white),
              ),
            ],
          ),
        ),
        Expanded(
          child: _accounts.isEmpty
              ? const Center(child: Text('ምንም የሂሳብ መደብ አልተመዘገበም'))
              : ListView.builder(
                  itemCount: _accounts.length,
                  itemBuilder: (context, index) {
                    final acc = _accounts[index];
                    final accCode = (acc['account_id'] ?? acc['code'] ?? '').toString();
                    final accName = (acc['account_name'] ?? acc['name'] ?? '').toString();
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.teal.shade100,
                          child: Text(accCode,
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.teal.shade900)),
                        ),
                        title: Text(accName, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('ዓይነት: ${acc['type']} | መደብ: ${acc['category'] ?? ''}'),
                        trailing: Text('ETB ${_currencyFmt.format((acc['balance'] ?? 0).toDouble())}',
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                        onTap: () => _showAccountDialog(existing: acc),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _showAccountDialog({Map<String, dynamic>? existing}) async {
    final codeCtrl = TextEditingController(text: (existing?['account_id'] ?? existing?['code'] ?? '').toString());
    final nameCtrl = TextEditingController(text: (existing?['account_name'] ?? existing?['name'] ?? '').toString());
    String selectedAccountType = (existing?['type'] ?? 'Asset').toString();
    final categoryCtrl = TextEditingController(text: (existing?['category'] ?? '').toString());

    final accountTypes = ['Asset', 'Liability', 'Equity', 'Revenue', 'Expense'];
    if (!accountTypes.contains(selectedAccountType)) selectedAccountType = 'Asset';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'አዲስ የሂሳብ መደብ' : 'የሂሳብ መደብ ማስተካከያ'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Account Code (1010)', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Account Name', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: selectedAccountType,
                  decoration: const InputDecoration(labelText: 'Account Type', border: OutlineInputBorder()),
                  items: accountTypes.map((t) => DropdownMenuItem<String>(value: t, child: Text(t))).toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => selectedAccountType = val);
                  },
                ),
                const SizedBox(height: 10),
                TextField(controller: categoryCtrl, decoration: const InputDecoration(labelText: 'Category / IFRS Group', border: OutlineInputBorder())),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('ይቅር')),
            ElevatedButton(
              onPressed: () async {
                if (codeCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty) return;
                final db = await dbHelper.database;
                final data = <String, dynamic>{
                  'account_id': codeCtrl.text.trim(),
                  'account_name': nameCtrl.text.trim(),
                  'code': codeCtrl.text.trim(),
                  'name': nameCtrl.text.trim(),
                  'type': selectedAccountType,
                  'category': categoryCtrl.text.trim(),
                };
                if (existing == null) {
                  data['balance'] = 0.0;
                  await db.insert('chart_of_accounts', data);
                } else {
                  await db.update('chart_of_accounts', data, where: 'id = ?', whereArgs: [existing['id']]);
                }
                if (mounted) Navigator.pop(ctx);
                _loadAllData();
              },
              child: const Text('አስቀምጥ'),
            ),
          ],
        ),
      ),
    );
  }
    // 2 & 3. CUSTOMERS & VENDORS TAB
  Widget _buildPartiesTab(String partyType) {
    final isCustomer = partyType == 'Customer';
    final list = isCustomer ? _customers : _vendors;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(isCustomer ? 'ደንበኞች - Customers (${list.length})' : 'አቅራቢዎች - Vendors (${list.length})',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ElevatedButton.icon(
                onPressed: () => _showPartyDialog(partyType),
                icon: const Icon(Icons.person_add),
                label: Text(isCustomer ? 'አዲስ ደንበኛ' : 'አዲስ አቅራቢ'),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.teal.shade700, foregroundColor: Colors.white),
              ),
            ],
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? Center(child: Text(isCustomer ? 'ምንም ደንበኛ አልተመዘገበም' : 'ምንም አቅራቢ አልተመዘገበም'))
              : ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (context, index) {
                    final item = list[index];
                    final hasLicense = (item['has_license'] ?? 1) == 1;
                    final tin = (item['tin'] ?? '').toString();
                    final is30Percent = !isCustomer && (tin.isEmpty || !hasLicense);
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: isCustomer ? Colors.blue.shade100 : (is30Percent ? Colors.red.shade100 : Colors.orange.shade100),
                          child: Icon(isCustomer ? Icons.person : Icons.storefront,
                              color: isCustomer ? Colors.blue.shade800 : (is30Percent ? Colors.red.shade800 : Colors.orange.shade800)),
                        ),
                        title: Text((item['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('TIN: ${tin.isEmpty ? "የለውም" : tin} | ስልክ: ${item['phone'] ?? "-"}'),
                            if (!isCustomer)
                              Text(is30Percent ? '⚠️ WHT: 30% (TIN/ፈቃድ የለውም)' : '✅ WHT: 3% (ህጋዊ ፈቃድ አለው)',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: is30Percent ? Colors.red : Colors.green.shade700)),
                          ],
                        ),
                        trailing: IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => _deleteRecord('parties', item['id'])),
                        onTap: () => _showPartyDialog(partyType, existing: item),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _showPartyDialog(String partyType, {Map<String, dynamic>? existing}) async {
    final isCustomer = partyType == 'Customer';
    final nameCtrl = TextEditingController(text: (existing?['name'] ?? '').toString());
    final tinCtrl = TextEditingController(text: (existing?['tin'] ?? '').toString());
    final phoneCtrl = TextEditingController(text: (existing?['phone'] ?? '').toString());
    final addressCtrl = TextEditingController(text: (existing?['address'] ?? '').toString());
    final creditLimitCtrl = TextEditingController(text: (existing?['credit_limit'] ?? 0).toString());
    bool hasLicense = (existing?['has_license'] ?? 1) == 1;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? (isCustomer ? 'አዲስ ደንበኛ' : 'አዲስ አቅራቢ') : 'መረጃ ማስተካከያ'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: InputDecoration(labelText: isCustomer ? 'የደንበኛ ስም' : 'የአቅራቢ ስም', border: const OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: tinCtrl, decoration: const InputDecoration(labelText: 'TIN Number', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'ስልክ ቁጥር', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: addressCtrl, decoration: const InputDecoration(labelText: 'አድራሻ (Address)', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                if (isCustomer)
                  TextField(controller: creditLimitCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'የዱቤ ገደብ (Credit Limit)', border: OutlineInputBorder())),
                if (!isCustomer)
                  SwitchListTile(
                    title: const Text('የታደሰ ንግድ ፈቃድ አለው?'),
                    subtitle: Text(hasLicense ? 'አዎ (3% WHT)' : 'የለውም (30% WHT)'),
                    value: hasLicense,
                    onChanged: (val) => setDialogState(() => hasLicense = val),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('ይቅር')),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final db = await dbHelper.database;
                final data = <String, dynamic>{
                  'type': partyType,
                  'name': nameCtrl.text.trim(),
                  'tin': tinCtrl.text.trim(),
                  'phone': phoneCtrl.text.trim(),
                  'address': addressCtrl.text.trim(),
                  'credit_limit': double.tryParse(creditLimitCtrl.text) ?? 0.0,
                  'has_license': hasLicense ? 1 : 0,
                };
                if (existing == null) {
                  data['balance'] = 0.0;
                  await db.insert('parties', data);
                } else {
                  await db.update('parties', data, where: 'id = ?', whereArgs: [existing['id']]);
                }
                if (mounted) Navigator.pop(ctx);
                _loadAllData();
              },
              child: const Text('አስቀምጥ'),
            ),
          ],
        ),
      ),
    );
  }

    // 4. INVENTORY TAB
  Widget _buildInventoryTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('የዕቃ ዝርዝር - Inventory (${_inventory.length})',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ElevatedButton.icon(
                onPressed: () => _showInventoryDialog(),
                icon: const Icon(Icons.add_box),
                label: const Text('አዲስ ዕቃ'),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.teal.shade700, foregroundColor: Colors.white),
              ),
            ],
          ),
        ),
        Expanded(
          child: _inventory.isEmpty
              ? const Center(child: Text('ምንም ዕቃ አልተመዘገበም'))
              : ListView.builder(
                  itemCount: _inventory.length,
                  itemBuilder: (context, index) {
                    final item = _inventory[index];
                    final qty = (item['quantity_on_hand'] ?? 0).toDouble();
                    final cost = (item['unit_cost'] ?? 0).toDouble();
                    final price = (item['selling_price'] ?? 0).toDouble();
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.purple.shade100,
                          child: Text((item['item_code'] ?? 'ITM').toString(),
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.purple.shade900)),
                        ),
                        title: Text((item['item_name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('ክምችት (Qty): $qty ${item['unit'] ?? 'Pcs'} | መግዣ: ${_currencyFmt.format(cost)} | መሸጫ: ${_currencyFmt.format(price)}'),
                        trailing: IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => _deleteRecord('inventory', item['id'])),
                        onTap: () => _showInventoryDialog(existing: item),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _showInventoryDialog({Map<String, dynamic>? existing}) async {
    final codeCtrl = TextEditingController(text: (existing?['item_code'] ?? '').toString());
    final nameCtrl = TextEditingController(text: (existing?['item_name'] ?? '').toString());
    final unitCtrl = TextEditingController(text: (existing?['unit'] ?? 'Pcs').toString());
    final qtyCtrl = TextEditingController(text: (existing?['quantity_on_hand'] ?? 0).toString());
    final costCtrl = TextEditingController(text: (existing?['unit_cost'] ?? 0).toString());
    final priceCtrl = TextEditingController(text: (existing?['selling_price'] ?? 0).toString());
    String vatType = (existing?['vat_type'] ?? '15% Standard').toString();

    final vatOptions = ['15% Standard', '0% Zero-Rated', 'Exempt'];
    if (!vatOptions.contains(vatType)) vatType = '15% Standard';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'አዲስ ዕቃ መመዝገቢያ' : 'የዕቃ መረጃ ማስተካከያ'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Item Code (ITM-001)', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Item Name (የዕቃው ስም)', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'On-Hand Qty', border: OutlineInputBorder()))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: unitCtrl, decoration: const InputDecoration(labelText: 'Unit (Pcs/Kg)', border: OutlineInputBorder()))),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(controller: costCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Unit Cost (ETB)', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Selling Price (ETB)', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: vatType,
                  decoration: const InputDecoration(labelText: 'VAT Type', border: OutlineInputBorder()),
                  items: vatOptions.map((v) => DropdownMenuItem<String>(value: v, child: Text(v))).toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => vatType = val);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('ይቅር')),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final db = await dbHelper.database;
                final data = <String, dynamic>{
                  'item_code': codeCtrl.text.trim(),
                  'item_name': nameCtrl.text.trim(),
                  'unit': unitCtrl.text.trim(),
                  'quantity_on_hand': double.tryParse(qtyCtrl.text) ?? 0.0,
                  'unit_cost': double.tryParse(costCtrl.text) ?? 0.0,
                  'selling_price': double.tryParse(priceCtrl.text) ?? 0.0,
                  'vat_type': vatType,
                };
                if (existing == null) {
                  await db.insert('inventory', data);
                } else {
                  await db.update('inventory', data, where: 'id = ?', whereArgs: [existing['id']]);
                }
                if (mounted) Navigator.pop(ctx);
                _loadAllData();
              },
              child: const Text('አስቀምጥ'),
            ),
          ],
        ),
      ),
    );
  }

  // 5. EMPLOYEES TAB
  Widget _buildEmployeesTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('የሰራተኞች ዝርዝር - Employees (${_employees.length})',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ElevatedButton.icon(
                onPressed: () => _showEmployeeDialog(),
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text('አዲስ ሰራተኛ'),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.teal.shade700, foregroundColor: Colors.white),
              ),
            ],
          ),
        ),
        Expanded(
          child: _employees.isEmpty
              ? const Center(child: Text('ምንም ሰራተኛ አልተመዘገበም'))
              : ListView.builder(
                  itemCount: _employees.length,
                  itemBuilder: (context, index) {
                    final emp = _employees[index];
                    final salary = (emp['basic_salary'] ?? 0).toDouble();
                    final allowance = (emp['taxable_allowance'] ?? 0).toDouble() + (emp['non_taxable_allowance'] ?? 0).toDouble();
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: ListTile(
                        leading: CircleAvatar(backgroundColor: Colors.indigo.shade100, child: Icon(Icons.badge, color: Colors.indigo.shade800)),
                        title: Text((emp['full_name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('TIN: ${emp['tin'] ?? "-"} | ደመወዝ: ${_currencyFmt.format(salary)} | አበል: ${_currencyFmt.format(allowance)}'),
                        trailing: IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => _deleteRecord('employees', emp['id'])),
                        onTap: () => _showEmployeeDialog(existing: emp),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _showEmployeeDialog({Map<String, dynamic>? existing}) async {
    final nameCtrl = TextEditingController(text: (existing?['full_name'] ?? '').toString());
    final tinCtrl = TextEditingController(text: (existing?['tin'] ?? '').toString());
    final positionCtrl = TextEditingController(text: (existing?['position'] ?? '').toString());
    final salaryCtrl = TextEditingController(text: (existing?['basic_salary'] ?? 0).toString());
    final taxAllowCtrl = TextEditingController(text: (existing?['taxable_allowance'] ?? 0).toString());
    final nonTaxAllowCtrl = TextEditingController(text: (existing?['non_taxable_allowance'] ?? 0).toString());
    bool isPermanent = (existing?['is_permanent'] ?? 1) == 1;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'አዲስ ሰራተኛ መመዝገቢያ' : 'የሰራተኛ መረጃ ማስተካከያ'),
                    content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'ሙሉ ስም (Full Name)', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: tinCtrl, decoration: const InputDecoration(labelText: 'Employee TIN', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: positionCtrl, decoration: const InputDecoration(labelText: 'የስራ መደብ (Position)', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: salaryCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'መሰረታዊ ደመወዝ (Basic Salary ETB)', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: taxAllowCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'ግብር የሚከፈልበት አበል', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: nonTaxAllowCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'ከግብር ነፃ አበል', border: OutlineInputBorder())),
                SwitchListTile(
                  title: const Text('ቋሚ ሰራተኛ (7% + 11% Pension)'),
                  value: isPermanent,
                  onChanged: (val) => setDialogState(() => isPermanent = val),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('ይቅር')),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final db = await dbHelper.database;
                final data = <String, dynamic>{
                  'full_name': nameCtrl.text.trim(),
                  'tin': tinCtrl.text.trim(),
                  'position': positionCtrl.text.trim(),
                  'basic_salary': double.tryParse(salaryCtrl.text) ?? 0.0,
                  'taxable_allowance': double.tryParse(taxAllowCtrl.text) ?? 0.0,
                  'non_taxable_allowance': double.tryParse(nonTaxAllowCtrl.text) ?? 0.0,
                  'is_permanent': isPermanent ? 1 : 0,
                };
                if (existing == null) {
                  await db.insert('employees', data);
                } else {
                  await db.update('employees', data, where: 'id = ?', whereArgs: [existing['id']]);
                }
                if (mounted) Navigator.pop(ctx);
                _loadAllData();
              },
              child: const Text('አስቀምጥ'),
            ),
          ],
        ),
      ),
    );
  }
    // 6. FIXED ASSETS TAB (25%, 20%, 15%, 10%, 5%, 0% & Monthly/Annual Post)
  Widget _buildFixedAssetsTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'ቋሚ ንብረቶች - Fixed Assets (${_fixedAssets.length})',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => _showFixedAssetDialog(),
                icon: const Icon(Icons.add_business),
                label: const Text('አዲስ ቋሚ ንብረት'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal.shade700,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _fixedAssets.isEmpty
              ? const Center(child: Text('ምንም ቋሚ ንብረት አልተመዘገበም'))
              : ListView.builder(
                  itemCount: _fixedAssets.length,
                  itemBuilder: (context, index) {
                    final asset = _fixedAssets[index];
                    final cost = (asset['cost'] ?? 0).toDouble();
                    final rate = (asset['depreciation_rate'] ?? 0).toDouble();
                    final accumDep = (asset['accumulated_depreciation'] ?? 0).toDouble();
                    final netBookValue = (cost - accumDep).clamp(0.0, double.infinity);
                    final annualDep = cost * (rate / 100.0);
                    final monthlyDep = annualDep / 12.0;

                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      elevation: 2,
                      child: Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    '${asset['asset_name']} (${rate.toStringAsFixed(0)}%)',
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.edit, color: Colors.blue),
                                  onPressed: () => _showFixedAssetDialog(existing: asset),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete, color: Colors.red),
                                  onPressed: () => _deleteRecord('fixed_assets', asset['id']),
                                ),
                              ],
                            ),
                            Text('የተገዛበት ቀን: ${asset['purchase_date'] ?? '-'} | Account: ${asset['asset_account'] ?? '1500'}'),
                            const Divider(),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('ዋጋ (Cost): ${_currencyFmt.format(cost)}'),
                                Text('የተጠራቀመ እርጅና: ${_currencyFmt.format(accumDep)}'),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'የተጣራ ዋጋ (NBV): ${_currencyFmt.format(netBookValue)}',
                                  style: TextStyle(fontWeight: FontWeight.bold, color: Colors.teal.shade800),
                                ),
                                Text(
                                  'ወርሃዊ: ${_currencyFmt.format(monthlyDep)} | ዓመታዊ: ${_currencyFmt.format(annualDep)}',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                            if (rate > 0 && netBookValue > 0) ...[
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () => _postDepreciation(
                                        asset: asset,
                                        amount: monthlyDep,
                                        periodLabel: 'Monthly (ወርሃዊ)',
                                      ),
                                      icon: const Icon(Icons.calendar_view_month, size: 18),
                                      label: Text('Post Monthly (${_currencyFmt.format(monthlyDep)})'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      onPressed: () => _postDepreciation(
                                        asset: asset,
                                        amount: annualDep,
                                        periodLabel: 'Annual (ዓመታዊ)',
                                      ),
                                      icon: const Icon(Icons.calendar_today, size: 18),
                                      label: Text('Post Annual (${_currencyFmt.format(annualDep)})'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.amber.shade800,
                                        foregroundColor: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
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
    Future<void> _showFixedAssetDialog({Map<String, dynamic>? existing}) async {
    final nameCtrl = TextEditingController(text: (existing?['asset_name'] ?? '').toString());
    final costCtrl = TextEditingController(text: (existing?['cost'] ?? 0).toString());
    final accumCtrl = TextEditingController(text: (existing?['accumulated_depreciation'] ?? 0).toString());
    final dateCtrl = TextEditingController(
        text: (existing?['purchase_date'] ?? DateFormat('yyyy-MM-dd').format(DateTime.now())).toString());
    final assetAccCtrl = TextEditingController(text: (existing?['asset_account'] ?? '1500').toString());
    final depExpAccCtrl = TextEditingController(text: (existing?['dep_expense_account'] ?? '6300').toString());
    final accumDepAccCtrl = TextEditingController(text: (existing?['accum_dep_account'] ?? '1590').toString());

    double selectedDepRate = (existing?['depreciation_rate'] ?? 20.0).toDouble();
    if (![25.0, 20.0, 15.0, 10.0, 5.0, 0.0].contains(selectedDepRate)) {
      selectedDepRate = 20.0;
    }

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'አዲስ ቋሚ ንብረት መመዝገቢያ' : 'ቋሚ ንብረት ማስተካከያ'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'የንብረቱ ስም', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: costCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'የመግዣ ዋጋ (Cost ETB)', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                DropdownButtonFormField<double>(
                  value: selectedDepRate,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'የኢትዮጵያ የታክስ ህግ የእርጅና ቅናሽ መጣኔ', border: OutlineInputBorder()),
                  items: _etDepreciationRates.map((item) {
                    return DropdownMenuItem<double>(
                      value: item['rate'] as double,
                      child: Text(item['label'] as String, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => selectedDepRate = val);
                  },
                ),
                const SizedBox(height: 10),
                TextField(controller: dateCtrl, decoration: const InputDecoration(labelText: 'የተገዛበት ቀን (YYYY-MM-DD)', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: accumCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'እስካሁን የተጠራቀመ እርጅና', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: assetAccCtrl, decoration: const InputDecoration(labelText: 'Asset Account Code (1500)', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: depExpAccCtrl, decoration: const InputDecoration(labelText: 'Depreciation Expense Code (6300)', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: accumDepAccCtrl, decoration: const InputDecoration(labelText: 'Accumulated Dep. Code (1590)', border: OutlineInputBorder())),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('ይቅር')),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final db = await dbHelper.database;
                final data = <String, dynamic>{
                  'asset_name': nameCtrl.text.trim(),
                  'cost': double.tryParse(costCtrl.text) ?? 0.0,
                  'depreciation_rate': selectedDepRate,
                  'purchase_date': dateCtrl.text.trim(),
                  'accumulated_depreciation': double.tryParse(accumCtrl.text) ?? 0.0,
                  'asset_account': assetAccCtrl.text.trim(),
                  'dep_expense_account': depExpAccCtrl.text.trim(),
                  'accum_dep_account': accumDepAccCtrl.text.trim(),
                };
                if (existing == null) {
                  await db.insert('fixed_assets', data);
                } else {
                  await db.update('fixed_assets', data, where: 'id = ?', whereArgs: [existing['id']]);
                }
                if (mounted) Navigator.pop(ctx);
                _loadAllData();
              },
              child: const Text('አስቀምጥ'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _postDepreciation({
    required Map<String, dynamic> asset,
    required double amount,
    required String periodLabel,
  }) async {
    final cost = (asset['cost'] ?? 0).toDouble();
    final currentAccum = (asset['accumulated_depreciation'] ?? 0).toDouble();
    final remaining = (cost - currentAccum).clamp(0.0, double.infinity);

    if (remaining <= 0 || amount <= 0) return;

    final postAmount = amount > remaining ? remaining : amount;
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final expCode = (asset['dep_expense_account'] ?? '6300').toString();
    final accumCode = (asset['accum_dep_account'] ?? '1590').toString();
    final desc = '$periodLabel Depreciation - ${asset['asset_name']}';

    final db = await dbHelper.database;
    await db.transaction((txn) async {
      await txn.update(
        'fixed_assets',
        {'accumulated_depreciation': currentAccum + postAmount},
        where: 'id = ?',
        whereArgs: [asset['id']],
      );
      await txn.insert('journal_entries', {
        'date': today,
        'reference': 'DEP-${asset['id']}',
        'reference_no': 'DEP-${asset['id']}',
        'account_id': expCode,
        'account_code': expCode,
        'description': desc,
        'debit': postAmount,
        'credit': 0.0,
        'source_type': 'Depreciation',
      });
      await txn.insert('journal_entries', {
        'date': today,
        'reference': 'DEP-${asset['id']}',
        'reference_no': 'DEP-${asset['id']}',
        'account_id': accumCode,
        'account_code': accumCode,
        'description': desc,
        'debit': 0.0,
        'credit': postAmount,
        'source_type': 'Depreciation',
      });
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ $periodLabel የእርጅና ቅናሽ (ETB ${_currencyFmt.format(postAmount)}) ወደ Journal ገብቷል!'),
          backgroundColor: Colors.green.shade700,
        ),
      );
    }
    _loadAllData();
  }

  Future<void> _deleteRecord(String table, int id) async {
    final db = await dbHelper.database;
    await db.delete(table, where: 'id = ?', whereArgs: [id]);
    _loadAllData();
  }
}
