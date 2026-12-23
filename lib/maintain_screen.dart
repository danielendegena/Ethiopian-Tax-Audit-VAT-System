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

  // የኢትዮጵያ የታክስ ህግ የእርጅና ቅናሽ መጣኔዎች (25%, 20%, 15%, 10%, 5%, 0%)
  final List<Map<String, dynamic>> _etDepreciationRates = [
    {'rate': 25.0, 'label': '25% - ኮምፒውተር፣ ሶፍትዌር እና የመረጃ ማቀነባበሪያ (Computers & Software)'},
    {'rate': 20.0, 'label': '20% - ተሽከርካሪዎች፣ የቢሮ ዕቃዎች እና ማሽነሪዎች (Vehicles, Furniture & Plant)'},
    {'rate': 15.0, 'label': '15% - ልዩ የማምረቻ እና የኮንስትራክሽን መሳሪያዎች (Heavy Machinery/Specialized)'},
    {'rate': 10.0, 'label': '10% - የማይዳሰሱ ንብረቶች (Intangible Assets - 10 Yrs)'},
    {'rate': 5.0, 'label': '5% - ህንፃዎች እና ግንባታዎች (Buildings & Structures)'},
    {'rate': 0.0, 'label': '0% - መሬት እና የማያረጁ ንብረቶች (Land / Non-Depreciable)'},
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

    final accounts = await db.query('chart_of_accounts', orderBy: 'code ASC');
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

  // ===========================================================================
  // 1. CHART OF ACCOUNTS TAB (የሂሳብ መደቦች)
  // ===========================================================================
  Widget _buildAccountsTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'ጠቅላላ የሂሳብ መደቦች (${_accounts.length})',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              ElevatedButton.icon(
                onPressed: () => _showAccountDialog(),
                icon: const Icon(Icons.add),
                label: const Text('አዲስ ሂሳብ ጨምር'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal.shade700,
                  foregroundColor: Colors.white,
                ),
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
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.teal.shade100,
                          child: Text(
                            acc['code'].toString(),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.teal.shade900,
                            ),
                          ),
                        ),
                        title: Text(
                          acc['name'] ?? '',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text('ዓይነት: ${acc['type']} | መደብ: ${acc['category'] ?? ''}'),
                        trailing: Text(
                          'ETB ${_currencyFmt.format((acc['balance'] ?? 0).toDouble())}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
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
    final codeCtrl = TextEditingController(text: existing?['code']?.toString() ?? '');
    final nameCtrl = TextEditingController(text: existing?['name'] ?? '');
    String selectedType = existing?['type'] ?? 'Asset';
    final categoryCtrl = TextEditingController(text: existing?['category'] ?? '');

    final accountTypes = ['Asset', 'Liability', 'Equity', 'Revenue', 'Expense'];

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'አዲስ የሂሳብ መደብ መመዝገቢያ' : 'የሂሳብ መደብ ማስተካከያ'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: codeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Account Code (ለምሳሌ: 1010)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Account Name (የሂሳብ ስም)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: accountTypes.contains(selectedType) ? selectedType : 'Asset',
                  decoration: const InputDecoration(
                    labelText: 'Account Type (የሂሳብ ዓይነት)',
                    border: OutlineInputBorder(),
                  ),
                  items: accountTypes
                      .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => selectedType = val);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: categoryCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Category / IFRS Group (ለምሳሌ: Current Asset)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('ይቅር'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (codeCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty) return;
                final db = await dbHelper.database;
                final data = {
                  'code': codeCtrl.text.trim(),
                  'name': nameCtrl.text.trim(),
                  'type': selectedType,
                  'category': categoryCtrl.text.trim(),
                };
                if (existing == null) {
                  data['balance'] = 0.0;
                                    await db.insert('chart_of_accounts', data);
                } else {
                  await db.update('chart_of_accounts', data,
                      where: 'id = ?', whereArgs: [existing['id']]);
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

  // ===========================================================================
  // 2 & 3. CUSTOMERS & VENDORS TAB (ደንበኞች እና አቅራቢዎች - 3% / 30% WHT)
  // ===========================================================================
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
              Text(
                isCustomer
                    ? 'ደንበኞች - Customers (${list.length})'
                    : 'አቅራቢዎች - Vendors (${list.length})',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              ElevatedButton.icon(
                onPressed: () => _showPartyDialog(partyType),
                icon: const Icon(Icons.person_add),
                label: Text(isCustomer ? 'አዲስ ደንበኛ' : 'አዲስ አቅራቢ'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal.shade700,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? Center(
                  child: Text(isCustomer
                      ? 'ምንም ደንበኛ አልተመዘገበም'
                      : 'ምንም አቅራቢ አልተመዘገበም'),
                )
              : ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (context, index) {
                    final item = list[index];
                    final hasLicense = (item['has_license'] ?? 1) == 1;
                    final tin = item['tin'] ?? '';
                    final is30Percent = !isCustomer && (tin.toString().isEmpty || !hasLicense);

                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: isCustomer
                              ? Colors.blue.shade100
                              : (is30Percent ? Colors.red.shade100 : Colors.orange.shade100),
                          child: Icon(
                            isCustomer ? Icons.person : Icons.storefront,
                            color: isCustomer
                                ? Colors.blue.shade800
                                : (is30Percent ? Colors.red.shade800 : Colors.orange.shade800),
                          ),
                        ),
                        title: Text(
                          item['name'] ?? '',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('TIN: ${tin.isEmpty ? "የለውም (No TIN)" : tin} | ስልክ: ${item['phone'] ?? "-"}'),
                            if (!isCustomer)
                              Text(
                                is30Percent
                                    ? '⚠️ WHT: 30% (TIN ወይም ንግድ ፈቃድ የለውም)'
                                    : '✅ WHT: 3% (ህጋዊ ፈቃድ እና TIN አለው)',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: is30Percent ? Colors.red : Colors.green.shade700,
                                ),
                              ),
                          ],
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () => _deleteRecord('parties', item['id']),
                        ),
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
    final nameCtrl = TextEditingController(text: existing?['name'] ?? '');
    final tinCtrl = TextEditingController(text: existing?['tin'] ?? '');
    final phoneCtrl = TextEditingController(text: existing?['phone'] ?? '');
    final addressCtrl = TextEditingController(text: existing?['address'] ?? '');
    final creditLimitCtrl = TextEditingController(
        text: (existing?['credit_limit'] ?? 0).toString());
    bool hasLicense = (existing?['has_license'] ?? 1) == 1;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null
              ? (isCustomer ? 'አዲስ ደንበኛ መመዝገቢያ' : 'አዲስ አቅራቢ መመዝገቢያ')
              : 'መረጃ ማስተካከያ'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: isCustomer ? 'የደንበኛ ስም / ድርጅት' : 'የአቅራቢ ስም / ድርጅት',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: tinCtrl,
                  decoration: const InputDecoration(
                    labelText: 'TIN Number (የግብር ከፋይ መለያ ቁጥር)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  decoration: const InputDecoration(
                    labelText: 'ስልክ ቁጥር (Phone)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: addressCtrl,
                  decoration: const InputDecoration(
                    labelText: 'አድራሻ (Address)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                if (isCustomer)
                  TextField(
                    controller: creditLimitCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'የዱቤ ገደብ (Credit Limit ETB)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                if (!isCustomer)
                  SwitchListTile(
                    title: const Text('የታደሰ ንግድ ፈቃድ አለው?'),
                    subtitle: Text(hasLicense
                        ? 'አዎ (3% WHT ይቆረጣል)'
                        : 'የለውም (30% WHT ይቆረጣል)'),
                    value: hasLicense,
                    onChanged: (val) => setDialogState(() => hasLicense = val),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('ይቅር'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final db = await dbHelper.database;
                final data = {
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
                  await db.update('parties', data,
                      where: 'id = ?', whereArgs: [existing['id']]);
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
    // ===========================================================================
  // 4. INVENTORY TAB (ዕቃዎች እና ክምችት)
  // ===========================================================================
  Widget _buildInventoryTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'የዕቃ ዝርዝር - Inventory (${_inventory.length})',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              ElevatedButton.icon(
                onPressed: () => _showInventoryDialog(),
                icon: const Icon(Icons.add_box),
                label: const Text('አዲስ ዕቃ'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal.shade700,
                  foregroundColor: Colors.white,
                ),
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
                          child: Text(
                            item['item_code']?.toString() ?? 'ITM',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.purple.shade900,
                            ),
                          ),
                        ),
                        title: Text(
                          item['item_name'] ?? '',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          'ክምችት (Qty): $qty ${item['unit'] ?? 'Pcs'} | መግዣ: ${_currencyFmt.format(cost)} | መሸጫ: ${_currencyFmt.format(price)}',
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () => _deleteRecord('inventory', item['id']),
                        ),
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
    final codeCtrl = TextEditingController(text: existing?['item_code'] ?? '');
    final nameCtrl = TextEditingController(text: existing?['item_name'] ?? '');
    final unitCtrl = TextEditingController(text: existing?['unit'] ?? 'Pcs');
    final qtyCtrl = TextEditingController(
        text: (existing?['quantity_on_hand'] ?? 0).toString());
    final costCtrl =
        TextEditingController(text: (existing?['unit_cost'] ?? 0).toString());
    final priceCtrl = TextEditingController(
        text: (existing?['selling_price'] ?? 0).toString());
    String vatType = existing?['vat_type'] ?? '15% Standard';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'አዲስ ዕቃ መመዝገቢያ' : 'የዕቃ መረጃ ማስተካከያ'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: codeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Item Code (ለምሳሌ: ITM-001)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Item Name (የዕቃው ስም)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: qtyCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'On-Hand Qty (ብዛት)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: unitCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Unit (Pcs, Kg, Ltr)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: costCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Unit Cost (የመግዣ ዋጋ ETB)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: priceCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Selling Price (የመሸጫ ዋጋ ETB)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: ['15% Standard', '0% Zero-Rated', 'Exempt'].contains(vatType)
                      ? vatType
                      : '15% Standard',
                  decoration: const InputDecoration(
                    labelText: 'የተ.እ.ታ ዓይነት (VAT Type)',
                    border: OutlineInputBorder(),
                  ),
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
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('ይቅር'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final db = await dbHelper.database;
                final data = {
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
                  await db.update('inventory', data,
                      where: 'id = ?', whereArgs: [existing['id']]);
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

  // ===========================================================================
  // 5. EMPLOYEES TAB (ሰራተኞች እና ደመወዝ)
  // ===========================================================================
  Widget _buildEmployeesTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'የሰራተኞች ዝርዝር - Employees (${_employees.length})',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              ElevatedButton.icon(
                onPressed: () => _showEmployeeDialog(),
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text('አዲስ ሰራተኛ'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal.shade700,
                  foregroundColor: Colors.white,
                ),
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
                                        final allowance = (emp['taxable_allowance'] ?? 0).toDouble() +
                        (emp['non_taxable_allowance'] ?? 0).toDouble();

                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.indigo.shade100,
                          child: Icon(Icons.badge, color: Colors.indigo.shade800),
                        ),
                        title: Text(
                          emp['full_name'] ?? '',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          'TIN: ${emp['tin'] ?? "-"} | መሰረታዊ ደመወዝ: ${_currencyFmt.format(salary)} | አበል: ${_currencyFmt.format(allowance)}',
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () => _deleteRecord('employees', emp['id']),
                        ),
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
    final nameCtrl = TextEditingController(text: existing?['full_name'] ?? '');
    final tinCtrl = TextEditingController(text: existing?['tin'] ?? '');
    final positionCtrl = TextEditingController(text: existing?['position'] ?? '');
    final salaryCtrl = TextEditingController(
        text: (existing?['basic_salary'] ?? 0).toString());
    final taxAllowCtrl = TextEditingController(
        text: (existing?['taxable_allowance'] ?? 0).toString());
    final nonTaxAllowCtrl = TextEditingController(
        text: (existing?['non_taxable_allowance'] ?? 0).toString());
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
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'ሙሉ ስም (Full Name)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: tinCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Employee TIN',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: positionCtrl,
                  decoration: const InputDecoration(
                    labelText: 'የስራ መደብ (Position)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: salaryCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'መሰረታዊ ደመወዝ (Basic Salary ETB)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: taxAllowCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'ግብር የሚከፈልበት አበል (Taxable Allowance)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nonTaxAllowCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'ከግብር ነፃ አበል (Non-Taxable Transport/Other)',
                    border: OutlineInputBorder(),
                  ),
                ),
                SwitchListTile(
                  title: const Text('ቋሚ ሰራተኛ (7% + 11% Pension)'),
                  value: isPermanent,
                  onChanged: (val) => setDialogState(() => isPermanent = val),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('ይቅር'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final db = await dbHelper.database;
                final data = {
                  'full_name': nameCtrl.text.trim(),
                  'tin': tinCtrl.text.trim(),
                  'position': positionCtrl.text.trim(),
                  'basic_salary': double.tryParse(salaryCtrl.text) ?? 0.0,
                  'taxable_allowance': double.tryParse(taxAllowCtrl.text) ?? 0.0,
                  'non_taxable_allowance':
                      double.tryParse(nonTaxAllowCtrl.text) ?? 0.0,
                  'is_permanent': isPermanent ? 1 : 0,
                };
                if (existing == null) {
                  await db.insert('employees', data);
                } else {
                  await db.update('employees', data,
                      where: 'id = ?', whereArgs: [existing['id']]);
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
    Future<void> _showFixedAssetDialog({Map<String, dynamic>? existing}) async {
    final nameCtrl = TextEditingController(text: existing?['asset_name'] ?? '');
    final costCtrl =
        TextEditingController(text: (existing?['cost'] ?? 0).toString());
    final accumCtrl = TextEditingController(
        text: (existing?['accumulated_depreciation'] ?? 0).toString());
    final dateCtrl = TextEditingController(
        text: existing?['purchase_date'] ??
            DateFormat('yyyy-MM-dd').format(DateTime.now()));
    final assetAccCtrl =
        TextEditingController(text: existing?['asset_account'] ?? '1500');
    final depExpAccCtrl =
        TextEditingController(text: existing?['dep_expense_account'] ?? '6300');
    final accumDepAccCtrl =
        TextEditingController(text: existing?['accum_dep_account'] ?? '1590');

    double selectedRate = (existing?['depreciation_rate'] ?? 20.0).toDouble();
    if (![25.0, 20.0, 15.0, 10.0, 5.0, 0.0].contains(selectedRate)) {
      selectedRate = 20.0;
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
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'የንብረቱ ስም (ለምሳሌ: Toyota Hilux / Dell Server)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: costCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'የመግዣ ዋጋ (Purchase Cost ETB)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<double>(
                  value: selectedRate,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'የኢትዮጵያ የታክስ ህግ የእርጅና ቅናሽ መጣኔ',
                    border: OutlineInputBorder(),
                  ),
                  items: _etDepreciationRates.map((item) {
                    return DropdownMenuItem<double>(
                      value: item['rate'] as double,
                      child: Text(
                        item['label'] as String,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13),
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => selectedRate = val);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: dateCtrl,
                  decoration: const InputDecoration(
                    labelText: 'የተገዛበት ቀን (YYYY-MM-DD)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: accumCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'እስካሁን የተጠራቀመ እርጅና (Accumulated Dep.)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: assetAccCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Asset Account Code (ለምሳሌ: 1500)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: depExpAccCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Depreciation Expense Code (ለምሳሌ: 6300)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: accumDepAccCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Accumulated Dep. Code (ለምሳሌ: 1590)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('ይቅር'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final db = await dbHelper.database;
                final data = {
                  'asset_name': nameCtrl.text.trim(),
                  'cost': double.tryParse(costCtrl.text) ?? 0.0,
                  'depreciation_rate': selectedRate,
                  'purchase_date': dateCtrl.text.trim(),
                  'accumulated_depreciation': double.tryParse(accumCtrl.text) ?? 0.0,
                  'asset_account': assetAccCtrl.text.trim(),
                  'dep_expense_account': depExpAccCtrl.text.trim(),
                  'accum_dep_account': accumDepAccCtrl.text.trim(),
                };
                if (existing == null) {
                  await db.insert('fixed_assets', data);
                } else {
                  await db.update('fixed_assets', data,
                      where: 'id = ?', whereArgs: [existing['id']]);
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
    final expCode = asset['dep_expense_account'] ?? '6300';
    final accumCode = asset['accum_dep_account'] ?? '1590';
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
        'account_code': expCode,
        'description': desc,
        'debit': postAmount,
        'credit': 0.0,
      });

      await txn.insert('journal_entries', {
        'date': today,
        'reference': 'DEP-${asset['id']}',
        'account_code': accumCode,
        'description': desc,
        'debit': 0.0,
        'credit': postAmount,
      });
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '✅ $periodLabel የእርጅና ቅናሽ (ETB ${_currencyFmt.format(postAmount)}) ወደ Journal ገብቷል!',
          ),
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

