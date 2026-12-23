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
  List<Map<String, dynamic>> _fixedAssets = [];

  // Ethiopian Income Tax Law Straight-Line Depreciation Rates
  static const List<Map<String, dynamic>> ethiopianTaxAssetRates = [
    {
      'label': '25% - Computers, Software & Data Storage',
      'rate': 25.0,
    },
    {
      'label': '20% - Motor Vehicles, Plant, Machinery & Equipment',
      'rate': 20.0,
    },
    {
      'label': '15% - Mining & Oil/Gas Exploration Assets',
      'rate': 15.0,
    },
    {
      'label': '10% - Intangible Assets (Patents, Licenses)',
      'rate': 10.0,
    },
    {
      'label': '5% - Buildings & Structural Improvements',
      'rate': 5.0,
    },
    {
      'label': '0% - Land / Non-Depreciable Assets',
      'rate': 0.0,
    },
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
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
    final assets = await db.query('fixed_assets', orderBy: 'asset_name ASC');

    setState(() {
      _accounts = acc;
      _customers = cust;
      _vendors = vend;
      _inventory = inv;
      _fixedAssets = assets;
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

  void _showFixedAssetDialog([Map<String, dynamic>? existing]) {
    final codeCtrl = TextEditingController(
        text: existing?['asset_code'] ??
            'FA-${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}');
    final nameCtrl =
        TextEditingController(text: existing?['asset_name'] ?? '');
    final dateCtrl = TextEditingController(
        text: existing?['acquisition_date'] ??
            DateTime.now().toIso8601String().split('T').first);
    final costCtrl =
        TextEditingController(text: (existing?['cost'] ?? '').toString());
    final accDepCtrl = TextEditingController(
        text: (existing?['accumulated_dep'] ?? '0').toString());

    String selectedCategory = existing?['tax_category'] ??
        ethiopianTaxAssetRates[1]['label'].toString();
    double selectedRate =
        (existing?['depreciation_rate'] as num?)?.toDouble() ?? 20.0;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final double costVal = double.tryParse(costCtrl.text) ?? 0.0;
          final double annualDep = costVal * (selectedRate / 100.0);

          return AlertDialog(
            title: Text(existing == null
                ? 'Register Fixed Asset (ET Tax Law)'
                : 'Edit Fixed Asset'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: codeCtrl,
                    decoration: const InputDecoration(
                        labelText: 'Asset Tag / ID',
                        border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                        labelText: 'Fixed Asset Name *',
                        border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: ethiopianTaxAssetRates
                            .any((e) => e['label'] == selectedCategory)
                        ? selectedCategory
                        : ethiopianTaxAssetRates.first['label'].toString(),
                    decoration: const InputDecoration(
                      labelText: 'Ethiopian Tax Depreciation Rate *',
                      border: OutlineInputBorder(),
                    ),
                    items: ethiopianTaxAssetRates
                        .map((item) => DropdownMenuItem<String>(
                              value: item['label'].toString(),
                              child: Text(item['label'].toString(),
                                  overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (val) {
                      setS(() {
                        selectedCategory = val!;
                        final found = ethiopianTaxAssetRates
                            .firstWhere((e) => e['label'] == val);
                        selectedRate = (found['rate'] as num).toDouble();
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: dateCtrl,
                    decoration: const InputDecoration(
                        labelText: 'Acquisition Date (YYYY-MM-DD)',
                        border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: costCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'Acquisition Cost (ETB) *',
                        border: OutlineInputBorder()),
                    onChanged: (_) => setS(() {}),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: accDepCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'Prior Accumulated Depreciation (ETB)',
                        border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Annual Tax Depreciation Rate:'),
                            Text('${selectedRate.toStringAsFixed(0)}%',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Annual Depreciation Expense:'),
                            Text('ETB ${annualDep.toStringAsFixed(2)}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
Use code with caution.
child: const Text('Cancel')),
ElevatedButton(
onPressed: () async {
if (nameCtrl.text.trim().isEmpty || costVal <= 0) return;
final db = await _dbHelper.database;
final dateStr = dateCtrl.text.trim();
final tagStr = codeCtrl.text.trim();
final assetName = nameCtrl.text.trim();
final data = {
'asset_code': tagStr,
'asset_name': assetName,
'tax_category': selectedCategory,
'depreciation_rate': selectedRate,
'acquisition_date': dateStr,
'cost': costVal,
'accumulated_dep':
double.tryParse(accDepCtrl.text) ?? 0.0,
};
if (existing == null) {
await db.insert('fixed_assets', data);
// Post Fixed Asset Acquisition & Annual Depreciation to Journal
await _dbHelper.postJournalLine(
date: dateStr,
referenceNo: tagStr,
fsNo: tagStr,
accountId: '1500',
accountName: 'Property, Plant & Equipment',
description: 'Fixed Asset Acquired: $assetName',
debit: costVal,
credit: 0,
sourceType: 'FixedAsset',
);
await _dbHelper.postJournalLine(
date: dateStr,
referenceNo: tagStr,
fsNo: tagStr,
accountId: '1010',
accountName: 'Cash at Bank',
description: 'Payment for Asset: $assetName',
debit: 0,
credit: costVal,
sourceType: 'FixedAsset',
);
if (annualDep > 0) {
await _dbHelper.postJournalLine(
date: dateStr,
referenceNo: '$tagStr-DEP',
fsNo: '$tagStr-DEP',
accountId: '5400',
accountName: 'Tax Depreciation Expense',
description:
'Annual Tax Depreciation (${selectedRate.toStringAsFixed(0)}%) - $assetName',
debit: annualDep,
credit: 0,
sourceType: 'Depreciation',
);
await _dbHelper.postJournalLine(
date: dateStr,
referenceNo: '$tagStr-DEP',
fsNo: '$tagStr-DEP',
accountId: '1510',
accountName: 'Accumulated Depreciation',
description:
'Accum. Depreciation (${selectedRate.toStringAsFixed(0)}%) - $assetName',
debit: 0,
credit: annualDep,
sourceType: 'Depreciation',
);
}
} else {
await db.update('fixed_assets', data,
where: 'id = ?', whereArgs: [existing['id']]);
}
await _loadAll();
if (ctx.mounted) Navigator.pop(ctx);
},
child: const Text('Save Asset'),
),
],
);
},
),
);
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Maintain Master Records'),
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
            Tab(text: 'Fixed Assets (Tax Dep.)'),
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
          _buildListTab(
            items: _fixedAssets,
            onAdd: () => _showFixedAssetDialog(),
            itemBuilder: (fa) {
              final cost = (fa['cost'] as num?)?.toDouble() ?? 0.0;
              final rate =
                  (fa['depreciation_rate'] as num?)?.toDouble() ?? 0.0;
              final annDep = cost * (rate / 100.0);
              return ListTile(
                title: Text(
                    '${fa['asset_name']} (${rate.toStringAsFixed(0)}% Tax Rate)',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(
                  '${fa['tax_category']}\n'
                  'Cost: ETB ${cost.toStringAsFixed(2)} | Annual Dep: ETB ${annDep.toStringAsFixed(2)}',
                ),
                isThreeLine: true,
                trailing: IconButton(
                    icon: const Icon(Icons.edit, color: Colors.blue),
                    onPressed: () => _showFixedAssetDialog(fa)),
              );
            },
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
