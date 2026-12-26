import 'package:flutter/material.dart';
import 'database_helper.dart';
import 'export_service.dart';

class MaintainScreen extends StatefulWidget {
  const MaintainScreen({super.key});

  @override
  State<MaintainScreen> createState() => _MaintainScreenState();
}

class _MaintainScreenState extends State<MaintainScreen> {
  final DatabaseHelper _dbHelper = DatabaseHelper();

  // 16ቱ መደበኛ የሂሳብ መደቦች (16 Standard Account Types - IFRS Reverse Liquidity Order)
  final Map<String, int> _accountTypes = {
    'Fixed Asset': 1,
    'Accumulated Depreciation': 2,
    'Inventory': 3,
    'A/R': 4,
    'Other Current Assets': 5,
    'Cash': 6,
    'Equity - Doesn\'t Close': 7,
    'Equity - Gets Closed': 8,
    'Equity - Retained Earnings': 9,
    'Long Liabilities': 10,
    'A/P': 11,
    'Other Current Liabilities': 12,
    'Revenue': 13,
    'Other Income': 14,
    'Cost of Sale': 15,
    'Expenses': 16,
  };

  final Map<String, double> _ethiopianAssetPools = {
    'Buildings & Structures (5% Pool)': 0.05,
    'Intangible Assets (10% Straight-Line)': 0.10,
    'Computers, Software & Data Storage (25% Pool)': 0.25,
    'Other Business Assets (Vehicles, Machinery - 20% Pool)': 0.20,
  };

  Map<String, dynamic>? _company;
  List<Map<String, dynamic>> _coa = [];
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
    int compId = DatabaseHelper.currentCompanyId;

    final compRows = await db.query('company', where: 'id = ?', whereArgs: [compId], limit: 1);
    _company = compRows.isNotEmpty ? compRows.first : null;

    _coa = await db.query('chart_of_accounts', where: 'company_id = ?', whereArgs: [compId], orderBy: 'liquidity_rank ASC, account_id ASC');
    _customers = await db.query('customers', where: 'company_id = ?', whereArgs: [compId], orderBy: 'customer_id ASC');
    _vendors = await db.query('vendors', where: 'company_id = ?', whereArgs: [compId], orderBy: 'vendor_id ASC');
    _inventory = await db.query('inventory', where: 'company_id = ?', whereArgs: [compId], orderBy: 'item_id ASC');
    _assets = await db.query('fixed_assets', where: 'company_id = ?', whereArgs: [compId], orderBy: 'asset_id ASC');
    _employees = await db.query('employees', where: 'company_id = ?', whereArgs: [compId], orderBy: 'emp_id ASC');

    setState(() => _isLoading = false);
  }
    Widget _exportBar(String title, List<ReportExportLine> lines) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () {
                ExportService.exportAndPrintPdf(
                  company: _company,
                  reportTitle: title,
                  periodLabel: 'Master Records Setup',
                  lines: lines,
                );
              },
              icon: const Icon(Icons.print, size: 16, color: Colors.red),
              label: const Text('Print / PDF', style: TextStyle(fontSize: 12)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () {
                ExportService.exportToExcel(
                  company: _company,
                  reportTitle: title,
                  periodLabel: 'Master Records Setup',
                  lines: lines,
                );
              },
              icon: const Icon(Icons.table_view, size: 16, color: Colors.green),
              label: const Text('Export Excel', style: TextStyle(fontSize: 12)),
            ),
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
          title: const Text('Maintain Master Records'),
          backgroundColor: const Color(0xFF004D40),
          foregroundColor: Colors.white,
          bottom: const TabBar(
            isScrollable: true,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.amber,
            tabs: [
              Tab(text: '1. Chart of Accounts (16 Types)'),
              Tab(text: '2. Customers'),
              Tab(text: '3. Vendors'),
              Tab(text: '4. Inventory Items'),
              Tab(text: '5. Fixed Assets'),
              Tab(text: '6. Employees'),
            ],
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  _buildChartOfAccountsTab(),
                  _buildCustomersTab(),
                  _buildVendorsTab(),
                  _buildInventoryTab(),
                  _buildFixedAssetsTab(),
                  _buildEmployeesTab(),
                ],
              ),
      ),
    );
  }
    Widget _buildChartOfAccountsTab() {
    final idCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final begCtrl = TextEditingController(text: '0');
    String selectedType = _accountTypes.keys.first;

    return StatefulBuilder(
      builder: (context, setTabState) {
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            _exportBar(
              'CHART OF ACCOUNTS (16 STANDARD ACCOUNT TYPES)',
              _coa
                  .map((a) => ReportExportLine(
                        label: '${a['account_id']} - ${a['account_name']} [${a['account_type']}]',
                        amount: (a['beginning_balance'] as num?)?.toDouble() ?? 0.0,
                      ))
                  .toList(),
            ),
            Card(
              elevation: 3,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Maintain Chart of Accounts (16 Standard Account Types)',
                      style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF004D40)),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        SizedBox(
                          width: 115,
                          child: TextField(
                            controller: idCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Account ID *',
                              hintText: '1110',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: nameCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Account Description *',
                              hintText: 'CBE Main Current Account',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: selectedType,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Account Type (16 Types - IFRS Balance Sheet Order) *',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: _accountTypes.keys
                          .map((t) => DropdownMenuItem(value: t, child: Text(t, style: const TextStyle(fontSize: 13))))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setTabState(() => selectedType = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: begCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Beginning Balance (ETB)',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF004D40),
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () async {
                            if (idCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty) return;
                            final db = await _dbHelper.database;
                            await db.insert('chart_of_accounts', {
                              'company_id': DatabaseHelper.currentCompanyId,
                              'account_id': idCtrl.text.trim(),
                              'account_name': nameCtrl.text.trim(),
                              'account_type': selectedType,
                              'liquidity_rank': _accountTypes[selectedType] ?? 10,
                              'beginning_balance': double.tryParse(begCtrl.text) ?? 0.0,
                            });
                            idCtrl.clear();
                            nameCtrl.clear();
                            begCtrl.text = '0';
                            await _loadAllMasterData();
                          },
                          icon: const Icon(Icons.save),
                          label: const Text('Save Account'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (_coa.isEmpty)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'ምንም የተመዘገበ Account የለም። እባክዎ ከላይ ካሉት 16 Account Types ውስጥ እየመረጡ የራስዎን Accounts ያስገቡ።',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            ..._coa.map((acc) => Card(
                  child: ListTile(
                    dense: true,
                    leading: CircleAvatar(
                      radius: 16,
                      backgroundColor: Colors.teal.shade100,
                      child: Text(
                        '${acc['liquidity_rank']}',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ),
                    title: Text('${acc['account_id']} - ${acc['account_name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('${acc['account_type']} | Beg: ${(acc['beginning_balance'] as num).toStringAsFixed(2)} ETB'),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red, size: 18),
                      onPressed: () async {
                        final db = await _dbHelper.database;
                        await db.delete('chart_of_accounts', where: 'id = ?', whereArgs: [acc['id']]);
                        await _loadAllMasterData();
                      },
                    ),
                  ),
                )),
          ],
        );
      },
    );
    }
    Widget _buildCustomersTab() {
    final idCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final tinCtrl = TextEditingController();
    final vatCtrl = TextEditingController();
    final addrCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final begCtrl = TextEditingController(text: '0');

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _exportBar(
          'CUSTOMERS MASTER LIST',
          _customers
              .map((c) => ReportExportLine(
                    label: '${c['customer_id']} - ${c['name']} (TIN: ${c['tin_no']}, Tel: ${c['phone_no']})',
                    amount: (c['beginning_balance'] as num?)?.toDouble() ?? 0.0,
                  ))
              .toList(),
        ),
        Card(
          elevation: 3,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Maintain Customers (የደንበኞች መመዝገቢያ)', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.teal)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    SizedBox(width: 110, child: TextField(controller: idCtrl, decoration: const InputDecoration(labelText: 'Customer ID *', border: OutlineInputBorder(), isDense: true))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Customer Name *', border: OutlineInputBorder(), isDense: true))),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: tinCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Customer TIN No *', border: OutlineInputBorder(), isDense: true))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: vatCtrl, decoration: const InputDecoration(labelText: 'VAT Reg No', border: OutlineInputBorder(), isDense: true))),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(controller: addrCtrl, decoration: const InputDecoration(labelText: 'Address (ከተማ / ክፍለ ከተማ / ወረዳ)', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone No', border: OutlineInputBorder(), isDense: true))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: emailCtrl, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder(), isDense: true))),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: begCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Beginning A/R Balance', border: OutlineInputBorder(), isDense: true))),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.teal.shade700, foregroundColor: Colors.white),
                      onPressed: () async {
                        if (idCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty) return;
                        final db = await _dbHelper.database;
                        await db.insert('customers', {
                          'company_id': DatabaseHelper.currentCompanyId,
                          'customer_id': idCtrl.text.trim(),
                          'name': nameCtrl.text.trim(),
                          'tin_no': tinCtrl.text.trim(),
                          'vat_reg_no': vatCtrl.text.trim(),
                          'address': addrCtrl.text.trim(),
                          'phone_no': phoneCtrl.text.trim(),
                          'email': emailCtrl.text.trim(),
                          'beginning_balance': double.tryParse(begCtrl.text) ?? 0.0,
                        });
                        idCtrl.clear();
                        nameCtrl.clear();
                        tinCtrl.clear();
                        vatCtrl.clear();
                        addrCtrl.clear();
                        phoneCtrl.clear();
                        emailCtrl.clear();
                        begCtrl.text = '0';
                        await _loadAllMasterData();
                      },
                      icon: const Icon(Icons.person_add),
                      label: const Text('Save Customer'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        ..._customers.map((c) => Card(
              child: ListTile(
                dense: true,
                title: Text('${c['customer_id']} - ${c['name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('TIN: ${c['tin_no']} | VAT: ${c['vat_reg_no']} | Tel: ${c['phone_no']}\nAddr: ${c['address']} | Beg: ${c['beginning_balance']} ETB'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red, size: 18),
                  onPressed: () async {
                    final db = await _dbHelper.database;
                    await db.delete('customers', where: 'id = ?', whereArgs: [c['id']]);
                    await _loadAllMasterData();
                  },
                ),
              ),
            )),
      ],
    );
    }
    Widget _buildVendorsTab() {
    final idCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final tinCtrl = TextEditingController();
    final vatCtrl = TextEditingController();
    final addrCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final begCtrl = TextEditingController(text: '0');

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _exportBar(
          'VENDORS MASTER LIST',
          _vendors
              .map((v) => ReportExportLine(
                    label: '${v['vendor_id']} - ${v['name']} (TIN: ${v['tin_no']}, Tel: ${v['phone_no']})',
                    amount: (v['beginning_balance'] as num?)?.toDouble() ?? 0.0,
                  ))
              .toList(),
        ),
        Card(
          elevation: 3,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Maintain Vendors (የአቅራቢዎች መመዝገቢያ)', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.indigo)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    SizedBox(width: 110, child: TextField(controller: idCtrl, decoration: const InputDecoration(labelText: 'Vendor ID *', border: OutlineInputBorder(), isDense: true))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Vendor Name *', border: OutlineInputBorder(), isDense: true))),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: tinCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Vendor TIN No *', border: OutlineInputBorder(), isDense: true))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: vatCtrl, decoration: const InputDecoration(labelText: 'VAT Reg No', border: OutlineInputBorder(), isDense: true))),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(controller: addrCtrl, decoration: const InputDecoration(labelText: 'Address (ከተማ / ክፍለ ከተማ / ወረዳ)', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone No', border: OutlineInputBorder(), isDense: true))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: emailCtrl, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder(), isDense: true))),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: begCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Beginning A/P Balance', border: OutlineInputBorder(), isDense: true))),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo.shade700, foregroundColor: Colors.white),
                      onPressed: () async {
                        if (idCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty) return;
                        final db = await _dbHelper.database;
                        await db.insert('vendors', {
                          'company_id': DatabaseHelper.currentCompanyId,
                          'vendor_id': idCtrl.text.trim(),
                          'name': nameCtrl.text.trim(),
                          'tin_no': tinCtrl.text.trim(),
                          'vat_reg_no': vatCtrl.text.trim(),
                          'address': addrCtrl.text.trim(),
                          'phone_no': phoneCtrl.text.trim(),
                          'email': emailCtrl.text.trim(),
                          'beginning_balance': double.tryParse(begCtrl.text) ?? 0.0,
                        });
                        idCtrl.clear();
                        nameCtrl.clear();
                        tinCtrl.clear();
                        vatCtrl.clear();
                        addrCtrl.clear();
                        phoneCtrl.clear();
                        emailCtrl.clear();
                        begCtrl.text = '0';
                        await _loadAllMasterData();
                      },
                      icon: const Icon(Icons.store),
                      label: const Text('Save Vendor'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        ..._vendors.map((v) => Card(
              child: ListTile(
                dense: true,
                title: Text('${v['vendor_id']} - ${v['name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('TIN: ${v['tin_no']} | VAT: ${v['vat_reg_no']} | Tel: ${v['phone_no']}\nAddr: ${v['address']} | Beg: ${v['beginning_balance']} ETB'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red, size: 18),
                  onPressed: () async {
                    final db = await _dbHelper.database;
                    await db.delete('vendors', where: 'id = ?', whereArgs: [v['id']]);
                    await _loadAllMasterData();
                  },
                ),
              ),
            )),
      ],
    );
    }
    Widget _buildInventoryTab() {
    final idCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final unitCtrl = TextEditingController(text: 'Pcs');
    final costCtrl = TextEditingController(text: '0');
    final priceCtrl = TextEditingController(text: '0');
    final qtyCtrl = TextEditingController(text: '0');
    String vatStatus = '15% Taxable';

    return StatefulBuilder(
      builder: (context, setTabState) {
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            _exportBar(
              'INVENTORY ITEMS MASTER LIST',
              _inventory
                  .map((i) => ReportExportLine(
                        label: '${i['item_id']} - ${i['description']} (Qty: ${i['qty_on_hand']} ${i['unit']}, Cost: ${i['unit_cost']}, Price: ${i['sales_price']})',
                        amount: ((i['qty_on_hand'] as num?)?.toDouble() ?? 0.0) * ((i['unit_cost'] as num?)?.toDouble() ?? 0.0),
                      ))
                  .toList(),
            ),
            Card(
              elevation: 3,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Maintain Inventory Items (የእቃዎች መመዝገቢያ)', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.brown)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        SizedBox(width: 110, child: TextField(controller: idCtrl, decoration: const InputDecoration(labelText: 'Item ID *', border: OutlineInputBorder(), isDense: true))),
                        const SizedBox(width: 8),
                        Expanded(child: TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Item Description *', border: OutlineInputBorder(), isDense: true))),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: TextField(controller: unitCtrl, decoration: const InputDecoration(labelText: 'Unit (Pcs/Kg/Ltr)', border: OutlineInputBorder(), isDense: true))),
                        const SizedBox(width: 8),
                        Expanded(child: TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Qty on Hand', border: OutlineInputBorder(), isDense: true))),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: TextField(controller: costCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Unit Cost (ETB)', border: OutlineInputBorder(), isDense: true))),
                        const SizedBox(width: 8),
                        Expanded(child: TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Sales Price (ETB)', border: OutlineInputBorder(), isDense: true))),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: vatStatus,
                            decoration: const InputDecoration(labelText: 'VAT Tax Status', border: OutlineInputBorder(), isDense: true),
                            items: ['15% Taxable', '0% Zero-Rated', 'VAT Exempt'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                            onChanged: (v) {
                              if (v != null) setTabState(() => vatStatus = v);
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.brown.shade700, foregroundColor: Colors.white),
                          onPressed: () async {
                            if (idCtrl.text.trim().isEmpty || descCtrl.text.trim().isEmpty) return;
                            final db = await _dbHelper.database;
                            await db.insert('inventory', {
                              'company_id': DatabaseHelper.currentCompanyId,
                              'item_id': idCtrl.text.trim(),
                              'description': descCtrl.text.trim(),
                              'unit': unitCtrl.text.trim(),
                              'unit_cost': double.tryParse(costCtrl.text) ?? 0.0,
                              'sales_price': double.tryParse(priceCtrl.text) ?? 0.0,
                              'qty_on_hand': double.tryParse(qtyCtrl.text) ?? 0.0,
                              'vat_status': vatStatus,
                            });
                            idCtrl.clear();
                            descCtrl.clear();
                            costCtrl.text = '0';
                            priceCtrl.text = '0';
                            qtyCtrl.text = '0';
                            await _loadAllMasterData();
                          },
                          icon: const Icon(Icons.inventory_2),
                          label: const Text('Save Item'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            ..._inventory.map((i) => Card(
                  child: ListTile(
                    dense: true,
                    title: Text('${i['item_id']} - ${i['description']} (${i['unit']})', style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('Cost: ${i['unit_cost']} ETB | Price: ${i['sales_price']} ETB | Qty: ${i['qty_on_hand']} | ${i['vat_status']}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red, size: 18),
                      onPressed: () async {
                        final db = await _dbHelper.database;
                        await db.delete('inventory', where: 'id = ?', whereArgs: [i['id']]);
                        await _loadAllMasterData();
                      },
                    ),
                  ),
                )),
          ],
        );
      },
    );
    }
    Widget _buildFixedAssetsTab() {
    final idCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    final accumCtrl = TextEditingController(text: '0');
    String selectedPool = _ethiopianAssetPools.keys.first;
    DateTime acqDate = DateTime.now();

    return StatefulBuilder(
      builder: (context, setTabState) {
        String dateStr = '${acqDate.year}-${acqDate.month.toString().padLeft(2, '0')}-${acqDate.day.toString().padLeft(2, '0')}';

        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            _exportBar(
              'FIXED & INTANGIBLE ASSETS REGISTER',
              _assets
                  .map((a) => ReportExportLine(
                        label: '${a['asset_id']} - ${a['asset_name']} [${a['pool_category']}]',
                        amount: (a['cost'] as num?)?.toDouble() ?? 0.0,
                      ))
                  .toList(),
            ),
            Card(
              elevation: 3,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Maintain Fixed & Intangible Assets (Ethiopian Tax Pools)', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blueGrey)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        SizedBox(width: 110, child: TextField(controller: idCtrl, decoration: const InputDecoration(labelText: 'Asset ID *', border: OutlineInputBorder(), isDense: true))),
                        const SizedBox(width: 8),
                        Expanded(child: TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Asset Name / Description *', border: OutlineInputBorder(), isDense: true))),
                      ],
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: selectedPool,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Ethiopian Tax Depreciation Pool', border: OutlineInputBorder(), isDense: true),
                      items: _ethiopianAssetPools.keys.map((p) => DropdownMenuItem(value: p, child: Text(p, style: const TextStyle(fontSize: 12.5)))).toList(),
                      onChanged: (v) {
                        if (v != null) setTabState(() => selectedPool = v);
                      },
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: TextField(controller: costCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Acquisition Cost (ETB) *', border: OutlineInputBorder(), isDense: true))),
                        const SizedBox(width: 8),
                        Expanded(child: TextField(controller: accumCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Accumulated Dep. (ETB)', border: OutlineInputBorder(), isDense: true))),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: Text('Purchase Date: $dateStr', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))),
                        TextButton.icon(
                          onPressed: () async {
                            final picked = await showDatePicker(context: context, initialDate: acqDate, firstDate: DateTime(2000), lastDate: DateTime(2035));
                            if (picked != null) setTabState(() => acqDate = picked);
                          },
                          icon: const Icon(Icons.calendar_today, size: 15),
                          label: const Text('Pick Date'),
                        ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.blueGrey.shade800, foregroundColor: Colors.white),
                          onPressed: () async {
                            if (idCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty) return;
                            final db = await _dbHelper.database;
                            await db.insert('fixed_assets', {
                              'company_id': DatabaseHelper.currentCompanyId,
                              'asset_id': idCtrl.text.trim(),
                              'asset_name': nameCtrl.text.trim(),
                              'pool_category': selectedPool,
                              'depreciation_rate': _ethiopianAssetPools[selectedPool] ?? 0.20,
                              'acquisition_date': dateStr,
                              'cost': double.tryParse(costCtrl.text) ?? 0.0,
                              'accumulated_dep': double.tryParse(accumCtrl.text) ?? 0.0,
                            });
                            idCtrl.clear();
                            nameCtrl.clear();
                            costCtrl.clear();
                            accumCtrl.text = '0';
                            await _loadAllMasterData();
                          },
                          icon: const Icon(Icons.save),
                          label: const Text('Save Asset'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            ..._assets.map((a) => Card(
                  child: ListTile(
                    dense: true,
                    title: Text('${a['asset_id']} - ${a['asset_name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('${a['pool_category']}\nCost: ${a['cost']} ETB | Accum Dep: ${a['accumulated_dep']} ETB | Date: ${a['acquisition_date']}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red, size: 18),
                      onPressed: () async {
                        final db = await _dbHelper.database;
                        await db.delete('fixed_assets', where: 'id = ?', whereArgs: [a['id']]);
                        await _loadAllMasterData();
                      },
                    ),
                  ),
                )),
          ],
        );
      },
    );
  }
    Widget _buildEmployeesTab() {
    final idCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final tinCtrl = TextEditingController();
    final posCtrl = TextEditingController();
    final basicCtrl = TextEditingController(text: '0');

    final transTaxCtrl = TextEditingController(text: '0');
    final transNonCtrl = TextEditingController(text: '0');
    final houseTaxCtrl = TextEditingController(text: '0');
    final houseNonCtrl = TextEditingController(text: '0');
    final posTaxCtrl = TextEditingController(text: '0');
    final posNonCtrl = TextEditingController(text: '0');
    final hardTaxCtrl = TextEditingController(text: '0');
    final hardNonCtrl = TextEditingController(text: '0');
    final otTaxCtrl = TextEditingController(text: '0');
    final otherTaxCtrl = TextEditingController(text: '0');
    final otherNonCtrl = TextEditingController(text: '0');

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _exportBar(
          'EMPLOYEES MASTER LIST',
          _employees
              .map((e) => ReportExportLine(
                    label: '${e['emp_id']} - ${e['full_name']} (${e['position']})',
                    amount: (e['basic_salary'] as num?)?.toDouble() ?? 0.0,
                  ))
              .toList(),
        ),
        Card(
          elevation: 3,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Maintain Employees (የሰራተኞች መመዝገቢያ)', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.deepPurple)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    SizedBox(width: 100, child: TextField(controller: idCtrl, decoration: const InputDecoration(labelText: 'Emp ID *', border: OutlineInputBorder(), isDense: true))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name *', border: OutlineInputBorder(), isDense: true))),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: tinCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Employee TIN No', border: OutlineInputBorder(), isDense: true))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: posCtrl, decoration: const InputDecoration(labelText: 'Position / Title', border: OutlineInputBorder(), isDense: true))),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(controller: basicCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Basic Monthly Salary (ETB) *', border: OutlineInputBorder(), isDense: true)),
                const Divider(height: 18),
                const Text('Allowances (Taxable vs. Non-Taxable)', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.black87)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(child: TextField(controller: transTaxCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Transport (Taxable)', border: OutlineInputBorder(), isDense: true))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: transNonCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Transport (Non-Tax)', border: OutlineInputBorder(), isDense: true))),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(child: TextField(controller: houseTaxCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Housing (Taxable)', border: OutlineInputBorder(), isDense: true))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: houseNonCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Housing (Non-Tax)', border: OutlineInputBorder(), isDense: true))),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(child: TextField(controller: posTaxCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Position (Taxable)', border: OutlineInputBorder(), isDense: true))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: posNonCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Position (Non-Tax)', border: OutlineInputBorder(), isDense: true))),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(child: TextField(controller: hardTaxCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Hardship (Taxable)', border: OutlineInputBorder(), isDense: true))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: hardNonCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Hardship (Non-Tax)', border: OutlineInputBorder(), isDense: true))),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(child: TextField(controller: otTaxCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Overtime (Taxable)', border: OutlineInputBorder(), isDense: true))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: otherTaxCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Other (Taxable)', border: OutlineInputBorder(), isDense: true))),
                  ],
                ),
                const SizedBox(height: 6),
                TextField(controller: otherNonCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Other Allowance (Non-Taxable)', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.deepPurple.shade700, foregroundColor: Colors.white),
                    onPressed: () async {
                      if (idCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty) return;
                      final db = await _dbHelper.database;
                      await db.insert('employees', {
                        'company_id': DatabaseHelper.currentCompanyId,
                        'emp_id': idCtrl.text.trim(),
                        'full_name': nameCtrl.text.trim(),
                        'tin_no': tinCtrl.text.trim(),
                        'position': posCtrl.text.trim(),
                        'basic_salary': double.tryParse(basicCtrl.text) ?? 0.0,
                        'transport_taxable': double.tryParse(transTaxCtrl.text) ?? 0.0,
                        'transport_nontaxable': double.tryParse(transNonCtrl.text) ?? 0.0,
                        'housing_taxable': double.tryParse(houseTaxCtrl.text) ?? 0.0,
                        'housing_nontaxable': double.tryParse(houseNonCtrl.text) ?? 0.0,
                        'position_taxable': double.tryParse(posTaxCtrl.text) ?? 0.0,
                        'position_nontaxable': double.tryParse(posNonCtrl.text) ?? 0.0,
                        'hardship_taxable': double.tryParse(hardTaxCtrl.text) ?? 0.0,
                        'hardship_nontaxable': double.tryParse(hardNonCtrl.text) ?? 0.0,
                        'overtime_taxable': double.tryParse(otTaxCtrl.text) ?? 0.0,
                        'other_taxable': double.tryParse(otherTaxCtrl.text) ?? 0.0,
                        'other_nontaxable': double.tryParse(otherNonCtrl.text) ?? 0.0,
                      });
                      idCtrl.clear();
                      nameCtrl.clear();
                      tinCtrl.clear();
                      posCtrl.clear();
                      basicCtrl.text = '0';
                      transTaxCtrl.text = '0';
                      transNonCtrl.text = '0';
                      houseTaxCtrl.text = '0';
                      houseNonCtrl.text = '0';
                      posTaxCtrl.text = '0';
                      posNonCtrl.text = '0';
                      hardTaxCtrl.text = '0';
                      hardNonCtrl.text = '0';
                      otTaxCtrl.text = '0';
                      otherTaxCtrl.text = '0';
                      otherNonCtrl.text = '0';
                      await _loadAllMasterData();
                    },
                    icon: const Icon(Icons.badge),
                    label: const Text('Save Employee Record'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        ..._employees.map((e) => Card(
              child: ListTile(
                dense: true,
                title: Text('${e['emp_id']} - ${e['full_name']} (${e['position']})', style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('TIN: ${e['tin_no']} | Basic Salary: ${e['basic_salary']} ETB'),
                                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red, size: 18),
                  onPressed: () async {
                    final db = await _dbHelper.database;
                    await db.delete('employees', where: 'id = ?', whereArgs: [e['id']]);
                    await _loadAllMasterData();
                  },
                ),
              ),
            )),
      ],
    );
  }
}
