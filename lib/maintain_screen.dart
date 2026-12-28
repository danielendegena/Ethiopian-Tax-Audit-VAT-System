import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'database_helper.dart';

class MaintainScreen extends StatefulWidget {
  final int initialTabIndex;
  const MaintainScreen({super.key, this.initialTabIndex = 0});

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
  Map<String, dynamic>? companyProfile;

  static const List<String> peachtreeAccountTypes = [
    'Fixed Assets',
    'Accumulated Depreciation',
    'Other Assets',
    'Other Current Assets',
    'Inventory',
    'Accounts Receivable',
    'Cash',
    "Equity-doesn't close",
    'Equity-gets closed',
    'Equity-Retained Earnings',
    'Drawings',
    'Dividend',
    'Long Term Liabilities',
    'Accounts Payable',
    'Other Current Liabilities',
    'Income',
    'Cost of Sales',
    'Expenses',
  ];

  static const List<String> ethiopianAllowances = [
    'Transportation Allowance',
    'House Allowance',
    'Position Allowance',
    'Desert Allowance',
    'Medical Allowance',
    'Hardship Allowance',
    'Acting Allowance',
    'Fuel Allowance',
    'Telephone Allowance',
    'Meal Allowance',
    'Representation Allowance',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 6,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 5),
    );
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    final db = await dbHelper.database;
    final compId = await dbHelper.getActiveCompanyId();
    final comp = await dbHelper.getCompanyProfile();
    final accRes = await dbHelper.getChartOfAccounts();
    final custRes = await db.query('parties', where: "company_id = ? AND type = 'Customer'", whereArgs: [compId], orderBy: 'id DESC');
    final vendRes = await db.query('parties', where: "company_id = ? AND type = 'Vendor'", whereArgs: [compId], orderBy: 'id DESC');
    final itemRes = await db.query('inventory', where: 'company_id = ?', whereArgs: [compId], orderBy: 'id DESC');
    final empRes = await db.query('employees', where: 'company_id = ?', whereArgs: [compId], orderBy: 'id DESC');
    final assetRes = await db.query('fixed_assets', where: 'company_id = ?', whereArgs: [compId], orderBy: 'id DESC');

    if (!mounted) return;
    setState(() {
      companyProfile = comp;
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
  // TAB 1: CHART OF ACCOUNTS (PEACHTREE TYPES + +3 SPACING + EDIT & REGENERATE)
  // ===========================================================================
  Widget _buildAccountsTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  onPressed: () => _showAccountDialog(),
                  icon: const Icon(Icons.add),
                  label: const Text('Add New Account (+3 Spacing)'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _showGenerateEntityCoaDialog,
                  icon: const Icon(Icons.auto_fix_high),
                  label: const Text('Load Entity COA'),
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
                      'No accounts registered yet.\nTap "Load Entity COA" to generate the full +3 spaced Ethiopian Chart of Accounts or "Add New Account".',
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
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                        title: Text(
                          '${a['account_id']} - ${a['account_name']}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text('Account Type: ${a['type']} | Beginning Balance: ${fmt.format(bal)} ETB'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Edit Account & Beginning Balance',
                              icon: const Icon(Icons.edit, color: Color(0xFF17365D)),
                              onPressed: () => _showAccountDialog(existingAccount: a),
                            ),
                            IconButton(
                              tooltip: 'Delete Account',
                              icon: const Icon(Icons.delete_outline, color: Colors.red),
                              onPressed: () async {
                                await dbHelper.deleteChartAccount(a['id'] as int);
                                _loadAll();
                              },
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

  void _showGenerateEntityCoaDialog() {
    const entityOptions = [
      'Sole Proprietorship',
      'Private Limited Company (PLC)',
      'Share Company (S.C.)',
      'Partnership',
      'Public Sector / Government Enterprise',
      'Non-Governmental Organization (NGO)',
      'Construction Enterprise',
      'Manufacturing Industry',
      'Import & Export Enterprise',
      'Service & Consultancy Enterprise',
      'Cooperative / Union',
    ];
    final currentEntity = companyProfile?['entity_type']?.toString() ?? 'Private Limited Company (PLC)';
    String selectedEntity = entityOptions.contains(currentEntity) ? currentEntity : 'Private Limited Company (PLC)';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Generate Ethiopian COA (+3 Spacing)'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Select Business Entity Type to load all standard Ethiopian accounts ordered from Less Liquidity to Higher Liquidity with 3-number intervals:',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: selectedEntity,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Business Entity Type', border: OutlineInputBorder()),
                items: entityOptions.map((e) => DropdownMenuItem(value: e, child: Text(e, overflow: TextOverflow.ellipsis))).toList(),
                onChanged: (v) {
                  if (v != null) setDialogState(() => selectedEntity = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                                await dbHelper.generateDefaultChartForEntity(selectedEntity, overwrite: true);
                if (ctx.mounted) Navigator.pop(ctx);
                await _loadAll();
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Loaded Chart of Accounts for $selectedEntity!')),
                );
              },
              child: const Text('Generate Accounts'),
            ),
          ],
        ),
      ),
    );
  }

  void _showAccountDialog({Map<String, dynamic>? existingAccount}) {
    final isEdit = existingAccount != null;
    final idCtrl = TextEditingController(text: isEdit ? existingAccount['account_id'].toString() : '');
    final nameCtrl = TextEditingController(text: isEdit ? existingAccount['account_name'].toString() : '');
    final balCtrl = TextEditingController(
      text: isEdit ? ((existingAccount['balance'] as num?)?.toDouble() ?? 0.0).toStringAsFixed(2) : '0.00',
    );
    final rawType = isEdit ? existingAccount['type'].toString() : 'Fixed Assets';
    String type = peachtreeAccountTypes.contains(rawType) ? rawType : 'Fixed Assets';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(isEdit ? 'Edit Account & Beginning Balance' : 'Add Chart of Account'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: idCtrl,
                  readOnly: isEdit,
                  decoration: const InputDecoration(
                    labelText: 'Account ID No. (e.g., 1001, 1004, 1101)',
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
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Account Type (Peachtree Classification)',
                    border: OutlineInputBorder(),
                  ),
                  items: peachtreeAccountTypes.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => type = v);
                  },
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
                  openingBalance: double.tryParse(balCtrl.text) ?? 0.0,
                );
                if (ctx.mounted) Navigator.pop(ctx);
                _loadAll();
              },
              child: Text(isEdit ? 'Update Account' : 'Save Account'),
            ),
          ],
        ),
      ),
    );
  }
    // ===========================================================================
  // TAB 2 & 3: CUSTOMERS & VENDORS (WITH EMAIL + CUSTOMER/VENDOR DEFAULTS)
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
                flex: 2,
                child: ElevatedButton.icon(
                  onPressed: () => _showAddPartyDialog(partyType),
                  icon: const Icon(Icons.person_add),
                  label: Text('Add New $partyType'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => partyType == 'Customer'
                      ? _showCustomerDefaultsDialog()
                      : _showVendorDefaultsDialog(),
                  icon: const Icon(Icons.tune),
                  label: Text('$partyType Defaults'),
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
                    final email = p['email']?.toString() ?? '';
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
                              ? 'TIN: ${p['tin'] ?? 'N/A'} | Email: ${email.isEmpty ? '-' : email} | ${hasLic ? 'Licensed (3% WHT)' : 'Unlicensed (30% WHT)'}'
                              : 'TIN: ${p['tin'] ?? 'N/A'} | Phone: ${p['phone'] ?? '-'} | Email: ${email.isEmpty ? '-' : email}',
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

  Future<void> _showCustomerDefaultsDialog() async {
    String? defSalesAcc = await dbHelper.getAppSetting('def_cust_sales_acc');
    String? defArAcc = await dbHelper.getAppSetting('def_cust_ar_acc');
    String? defCashAcc = await dbHelper.getAppSetting('def_cust_cash_acc');
    String? defVatAcc = await dbHelper.getAppSetting('def_cust_vat_acc');
    String defVatType = await dbHelper.getAppSetting('def_cust_vat_type') ?? '15% Standard';
    String defTerms = await dbHelper.getAppSetting('def_cust_terms') ?? 'Cash';

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Customer Defaults Setup'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _coaDropdown('Default Sales Revenue Account', defSalesAcc, (v) => setDialogState(() => defSalesAcc = v)),
                const SizedBox(height: 8),
                _coaDropdown('Default Accounts Receivable (AR)', defArAcc, (v) => setDialogState(() => defArAcc = v)),
                const SizedBox(height: 8),
                _coaDropdown('Default Cash / Bank Account', defCashAcc, (v) => setDialogState(() => defCashAcc = v)),
                const SizedBox(height: 8),
                _coaDropdown('Default Output VAT Account', defVatAcc, (v) => setDialogState(() => defVatAcc = v)),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: defVatType,
                  decoration: const InputDecoration(labelText: 'Default Sales VAT Category', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: '15% Standard', child: Text('15% Standard VAT')),
                    DropdownMenuItem(value: '0% Zero-Rated', child: Text('0% Zero-Rated')),
                    DropdownMenuItem(value: 'Exempt', child: Text('VAT Exempt')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => defVatType = v);
                  },
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: defTerms,
                  decoration: const InputDecoration(labelText: 'Default Payment Terms', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 'Cash', child: Text('Cash / Bank')),
                    DropdownMenuItem(value: 'Credit', child: Text('Credit (AR)')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => defTerms = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (defSalesAcc != null) await dbHelper.setAppSetting('def_cust_sales_acc', defSalesAcc!);
                if (defArAcc != null) await dbHelper.setAppSetting('def_cust_ar_acc', defArAcc!);
                if (defCashAcc != null) await dbHelper.setAppSetting('def_cust_cash_acc', defCashAcc!);
                if (defVatAcc != null) await dbHelper.setAppSetting('def_cust_vat_acc', defVatAcc!);
                await dbHelper.setAppSetting('def_cust_vat_type', defVatType);
                await dbHelper.setAppSetting('def_cust_terms', defTerms);
                if (ctx.mounted) Navigator.pop(ctx);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Customer Defaults Saved!')));
              },
              child: const Text('Save Defaults'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showVendorDefaultsDialog() async {
    String? defExpAcc = await dbHelper.getAppSetting('def_vend_exp_acc');
    String? defApAcc = await dbHelper.getAppSetting('def_vend_ap_acc');
    String? defCashAcc = await dbHelper.getAppSetting('def_vend_cash_acc');
    String? defInVatAcc = await dbHelper.getAppSetting('def_vend_invat_acc');
    String? defWhtAcc = await dbHelper.getAppSetting('def_vend_wht_acc');
    String defWhtType = await dbHelper.getAppSetting('def_vend_wht_type') ?? '3% WHT';

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Vendor Defaults Setup'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _coaDropdown('Default Purchase / Expense Account', defExpAcc, (v) => setDialogState(() => defExpAcc = v)),
                const SizedBox(height: 8),
                _coaDropdown('Default Accounts Payable (AP)', defApAcc, (v) => setDialogState(() => defApAcc = v)),
                const SizedBox(height: 8),
                _coaDropdown('Default Cash / Bank Account', defCashAcc, (v) => setDialogState(() => defCashAcc = v)),
                const SizedBox(height: 8),
                _coaDropdown('Default Input VAT Account', defInVatAcc, (v) => setDialogState(() => defInVatAcc = v)),
                const SizedBox(height: 8),
                _coaDropdown('Default WHT Payable Account', defWhtAcc, (v) => setDialogState(() => defWhtAcc = v)),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: defWhtType,
                  decoration: const InputDecoration(labelText: 'Default WHT Rate Type', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: '3% WHT', child: Text('3% WHT (Licensed & TIN)')),
                    DropdownMenuItem(value: '30% WHT', child: Text('30% WHT (No License/TIN)')),
                    DropdownMenuItem(value: '2% WHT', child: Text('2% WHT')),
                    DropdownMenuItem(value: 'No WHT (0%)', child: Text('No WHT (0%)')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => defWhtType = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                        ElevatedButton(
              onPressed: () async {
                if (defExpAcc != null) await dbHelper.setAppSetting('def_vend_exp_acc', defExpAcc!);
                if (defApAcc != null) await dbHelper.setAppSetting('def_vend_ap_acc', defApAcc!);
                if (defCashAcc != null) await dbHelper.setAppSetting('def_vend_cash_acc', defCashAcc!);
                if (defInVatAcc != null) await dbHelper.setAppSetting('def_vend_invat_acc', defInVatAcc!);
                if (defWhtAcc != null) await dbHelper.setAppSetting('def_vend_wht_acc', defWhtAcc!);
                await dbHelper.setAppSetting('def_vend_wht_type', defWhtType);
                if (ctx.mounted) Navigator.pop(ctx);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vendor Defaults Saved!')));
              },
              child: const Text('Save Defaults'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _coaDropdown(String label, String? currentVal, ValueChanged<String?> onChanged) {
    return DropdownButtonFormField<String>(
      value: accounts.any((a) => a['account_id'].toString() == currentVal) ? currentVal : null,
      isExpanded: true,
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      items: accounts.map((a) {
        final id = a['account_id'].toString();
        return DropdownMenuItem<String>(
          value: id,
          child: Text('$id - ${a['account_name']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
        );
      }).toList(),
      onChanged: onChanged,
    );
  }

  void _showAddPartyDialog(String partyType) {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final tinCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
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
                  decoration: InputDecoration(labelText: '$partyType ID / Code', border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(labelText: '$partyType Name', border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: tinCtrl,
                  decoration: const InputDecoration(labelText: 'TIN Number (10 Digits)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone Number', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email Address', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: addrCtrl,
                  decoration: const InputDecoration(labelText: 'Address / City', border: OutlineInputBorder()),
                ),
                if (partyType == 'Customer') ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: limitCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Credit Limit (ETB)', border: OutlineInputBorder()),
                  ),
                ],
                if (partyType == 'Vendor')
                  SwitchListTile(
                    title: const Text('Valid Trade License & TIN'),
                    subtitle: Text(hasLicense ? '3% Withholding Tax applies' : '30% Withholding Tax applies'),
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
                final compId = await dbHelper.getActiveCompanyId();
                await db.insert('parties', {
                  'company_id': compId,
                  'type': partyType,
                  'party_code': codeCtrl.text.trim(),
                  'name': nameCtrl.text.trim(),
                  'tin': tinCtrl.text.trim(),
                  'phone': phoneCtrl.text.trim(),
                  'email': emailCtrl.text.trim(),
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
  // TAB 4: INVENTORY & SERVICES (AUTO COST OF SALE + REQUIRED GL ACCOUNTS)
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
                    final qty = (item['quantity_on_hand'] as num?)?.toDouble() ?? 0.0;
                    final cost = (item['unit_cost'] as num?)?.toDouble() ?? 0.0;
                    final totalVal = qty * cost;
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
                          'Qty: $qty ${item['unit']} | Unit Cost: ${fmt.format(cost)} | Total Cost: ${fmt.format(totalVal)} | Price: ${fmt.format((item['selling_price'] as num?)?.toDouble() ?? 0.0)}',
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
    String? salesAccId;
    String? invAccId;
    String? cogsAccId;
    String selectedMeasurement = 'PCs';
    String vatType = '15% Standard';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final q = double.tryParse(qtyCtrl.text) ?? 0.0;
          final c = double.tryParse(costCtrl.text) ?? 0.0;
          final computedCostOfSale = q * c;

          return AlertDialog(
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
                          decoration: const InputDecoration(labelText: 'Measurements', border: OutlineInputBorder()),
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
                          onChanged: (_) => setDialogState(() {}),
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
                          onChanged: (_) => setDialogState(() {}),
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
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Cost of Sale (Unit Cost × Opening Qty):', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                        Text('${fmt.format(computedCostOfSale)} ETB', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
                      ],
                    ),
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
                  _coaDropdown('GL Sales Account', salesAccId, (v) => setDialogState(() => salesAccId = v)),
                  const SizedBox(height: 8),
                  _coaDropdown('GL Inventory Account', invAccId, (v) => setDialogState(() => invAccId = v)),
                  const SizedBox(height: 8),
                  _coaDropdown('GL COGS Account', cogsAccId, (v) => setDialogState(() => cogsAccId = v)),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () async {
                  if (nameCtrl.text.trim().isEmpty) return;
                  await dbHelper.saveInventoryItem({
                    'item_code': codeCtrl.text.trim(),
                    'item_name': nameCtrl.text.trim(),
                    'unit': selectedMeasurement,
                    'quantity_on_hand': double.tryParse(qtyCtrl.text) ?? 0.0,
                    'unit_cost': double.tryParse(costCtrl.text) ?? 0.0,
                    'selling_price': double.tryParse(priceCtrl.text) ?? 0.0,
                    'vat_type': vatType,
                    'sales_account_id': salesAccId ?? '',
                    'inventory_account_id': invAccId ?? '',
                    'cogs_account_id': cogsAccId ?? '',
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
          );
        },
      ),
    );
  }
    // ===========================================================================
  // TAB 5: EMPLOYEES (3 ETHIOPIAN ALLOWANCE DROPDOWNS + OTHER AMOUNT / BONUS)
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
                          'TIN: ${e['tin'] ?? 'N/A'} | Basic: ${fmt.format((e['basic_salary'] as num?)?.toDouble() ?? 0.0)} | ${isPerm ? 'Permanent' : 'Contract'}\nHired: ${e['hiring_date'] ?? '-'} | Emergency: ${e['emergency_name'] ?? '-'} (${e['emergency_phone'] ?? '-'})',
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

    String taxAllowType = 'Position Allowance';
    final taxAllowCtrl = TextEditingController(text: '0');

    String nonTaxAllowType = 'Transportation Allowance';
    final nonTaxAllowCtrl = TextEditingController(text: '0');

    String otherNonTaxType = 'Medical Allowance';
    final otherNonTaxCtrl = TextEditingController(text: '0');

    final otherAmountCtrl = TextEditingController(text: '0');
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
                  decoration: const InputDecoration(labelText: 'Emergency Contact Name', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: emergPhoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Emergency Contact Phone No.', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: salaryCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Monthly Basic Salary (ETB)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: taxAllowType,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: '1. Taxable Allowance Type', border: OutlineInputBorder()),
                  items: ethiopianAllowances.map((a) => DropdownMenuItem(value: a, child: Text(a))).toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => taxAllowType = v);
                  },
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: taxAllowCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: '$taxAllowType Amount (ETB)', border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: nonTaxAllowType,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: '2. Non-Taxable Allowance Type', border: OutlineInputBorder()),
                  items: ethiopianAllowances.map((a) => DropdownMenuItem(value: a, child: Text(a))).toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => nonTaxAllowType = v);
                  },
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: nonTaxAllowCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: '$nonTaxAllowType Amount (ETB)', border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: otherNonTaxType,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: '3. Other Non-Taxable Allowance Type', border: OutlineInputBorder()),
                  items: ethiopianAllowances.map((a) => DropdownMenuItem(value: a, child: Text(a))).toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => otherNonTaxType = v);
                  },
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: otherNonTaxCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: '$otherNonTaxType Amount (ETB)', border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: otherAmountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Other Amount / Bonus (ETB)', border: OutlineInputBorder()),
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
                final compId = await dbHelper.getActiveCompanyId();
                await db.insert('employees', {
                  'company_id': compId,
                  'emp_code': codeCtrl.text.trim(),
                  'full_name': nameCtrl.text.trim(),
                  'tin': tinCtrl.text.trim(),
                  'position': posCtrl.text.trim(),
                  'hiring_date': hiringDateCtrl.text.trim(),
                  'emergency_name': emergNameCtrl.text.trim(),
                  'emergency_phone': emergPhoneCtrl.text.trim(),
                  'basic_salary': double.tryParse(salaryCtrl.text) ?? 0.0,
                  'taxable_allowance_type': taxAllowType,
                  'taxable_allowance': double.tryParse(taxAllowCtrl.text) ?? 0.0,
                  'non_taxable_allowance_type': nonTaxAllowType,
                  'non_taxable_allowance': double.tryParse(nonTaxAllowCtrl.text) ?? 0.0,
                  'other_non_taxable_type': otherNonTaxType,
                  'other_non_taxable_allowance': double.tryParse(otherNonTaxCtrl.text) ?? 0.0,
                  'other_amount': double.tryParse(otherAmountCtrl.text) ?? 0.0,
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
  // TAB 6: FIXED ASSETS (ANNUAL DEPRECIATION RATE + AUTO MONTH-END ADJUSTING)
  // ===========================================================================
  Widget _buildAssetsTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  onPressed: _showAddAssetDialog,
                  icon: const Icon(Icons.add_business),
                  label: const Text('Register Fixed Asset'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final count = await dbHelper.runAutoMonthEndDepreciation();
                    await _loadAll();
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          count > 0
                              ? 'Auto Month-End Adjusting Entry posted for $count asset(s)!'
                              : 'All fixed assets are already depreciated for this month.',
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.autorenew),
                  label: const Text('Month-End Auto Adj.'),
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
                                    '${a['asset_code'] ?? ''} - ${a['asset_name']} (${rate.toStringAsFixed(0)}% Annual)',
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
                            Text('Cost: ${fmt.format(cost)} | Accum. Dep: ${fmt.format(accum)} | Net Book Value: ${fmt.format(nbv)}'),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () => _postDepreciation(a, isMonthly: true),
                                  icon: const Icon(Icons.calendar_view_month, size: 16),
                                  label: const Text('Post Monthly Dep. (÷12)'),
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
    final annualRate = (asset['depreciation_rate'] as num?)?.toDouble() ?? 20.0;
    final accum = (asset['accumulated_depreciation'] as num?)?.toDouble() ?? 0.0;
    final remaining = (cost - accum).clamp(0.0, double.infinity);
    if (remaining <= 0) return;

    final annualDep = cost * (annualRate / 100.0);
    final depAmount = (isMonthly ? (annualDep / 12.0) : annualDep).clamp(0.0, remaining);
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final expAcc = (asset['dep_expense_account']?.toString().trim() ?? '').isNotEmpty
        ? asset['dep_expense_account'].toString()
        : '6009';
    final accumAcc = (asset['accum_dep_account']?.toString().trim() ?? '').isNotEmpty
        ? asset['accum_dep_account'].toString()
        : '1006';

    final db = await dbHelper.database;
    await db.update('fixed_assets', {'accumulated_depreciation': accum + depAmount}, where: 'id = ?', whereArgs: [asset['id']]);
    await dbHelper.postJournalLine(
      date: today,
      referenceNo: 'DEP-${asset['asset_code'] ?? asset['id']}',
      accountId: expAcc,
      accountName: 'Depreciation Expense',
      description: '${isMonthly ? 'Monthly' : 'Annual'} Depreciation - ${asset['asset_name']}',
      debit: depAmount,
      sourceType: 'AdjustingEntry',
    );
    await dbHelper.postJournalLine(
      date: today,
      referenceNo: 'DEP-${asset['asset_code'] ?? asset['id']}',
      accountId: accumAcc,
      accountName: 'Accumulated Depreciation',
      description: 'Accumulated Depreciation - ${asset['asset_name']}',
      credit: depAmount,
      sourceType: 'AdjustingEntry',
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
    double annualRate = 20.0;

    final fixedAssetAccounts = accounts.where((a) => a['type'] == 'Fixed Assets').toList();
    final assetDropdownSource = fixedAssetAccounts.isNotEmpty ? fixedAssetAccounts : accounts;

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
                                    decoration: const InputDecoration(labelText: 'Select Asset from Chart of Accounts', border: OutlineInputBorder()),
                  items: assetDropdownSource.map((a) {
                    final id = a['account_id'].toString();
                    return DropdownMenuItem<String>(value: id, child: Text('$id - ${a['account_name']}', overflow: TextOverflow.ellipsis));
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
                TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Asset ID', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Asset Name', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                TextField(
                  controller: costCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Acquisition Cost (ETB)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<double>(
                  value: annualRate,
                  decoration: const InputDecoration(labelText: 'Annual Depreciation Rate (%)', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem<double>(value: 25.0, child: Text('25% Annually - Computers & Software')),
                    DropdownMenuItem<double>(value: 20.0, child: Text('20% Annually - Vehicles, Machinery & Furniture')),
                    DropdownMenuItem<double>(value: 15.0, child: Text('15% Annually - Special Industrial Equipment')),
                    DropdownMenuItem<double>(value: 10.0, child: Text('10% Annually - Intangible Assets')),
                    DropdownMenuItem<double>(value: 5.0, child: Text('5% Annually - Buildings & Constructions')),
                    DropdownMenuItem<double>(value: 0.0, child: Text('0% Annually - Land (Non-Depreciable)')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => annualRate = v);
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
                    if (picked != null) setDialogState(() => dateCtrl.text = DateFormat('yyyy-MM-dd').format(picked));
                  },
                  decoration: const InputDecoration(labelText: 'Purchase Date', border: OutlineInputBorder(), suffixIcon: Icon(Icons.calendar_month)),
                ),
                const SizedBox(height: 8),
                _coaDropdown('Depreciation Expense Account', selectedExpAccountId, (v) => setDialogState(() => selectedExpAccountId = v)),
                const SizedBox(height: 8),
                _coaDropdown('Accumulated Depreciation Account', selectedAccumAccountId, (v) => setDialogState(() => selectedAccumAccountId = v)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                await dbHelper.saveFixedAsset({
                  'asset_code': codeCtrl.text.trim(),
                  'asset_name': nameCtrl.text.trim(),
                  'cost': double.tryParse(costCtrl.text) ?? 0.0,
                  'depreciation_rate': annualRate,
                  'purchase_date': dateCtrl.text.trim(),
                  'accumulated_depreciation': 0.0,
                  'asset_account': selectedAssetAccountId ?? codeCtrl.text.trim(),
                  'dep_expense_account': selectedExpAccountId ?? '',
                  'accum_dep_account': selectedAccumAccountId ?? '',
                });
                if (ctx.mounted) Navigator.pop(ctx);
                await _loadAll();
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fixed Asset Saved Successfully!')));
              },
              child: const Text('Save Asset'),
            ),
          ],
        ),
      ),
    );
  }
}
