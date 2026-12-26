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

  Map<String, dynamic>? _company;
  List<Map<String, dynamic>> _coa = [];
  List<Map<String, dynamic>> _customers = [];
  List<Map<String, dynamic>> _vendors = [];
  List<Map<String, dynamic>> _inventory = [];
  List<Map<String, dynamic>> _assets = [];
  List<Map<String, dynamic>> _employees = [];
  bool _isLoading = true;

  // 1.1 Exact 16 Peachtree Account Types
  final List<String> _peachtreeAccountTypes = [
    'Cash',
    'A/R',
    'Inventory',
    'Other Current Assets',
    'Fixed Asset',
    'Accumulated Depreciation',
    'A/P',
    'Other Current Liabilities',
    'Long Liabilities',
    'Equity - Doesn\'t Close',
    'Equity - Gets Closed',
    'Equity - Retained Earnings',
    'Revenue',
    'Other Income',
    'Cost of Sale',
    'Expenses',
  ];

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() => _isLoading = true);
    final db = await _dbHelper.database;
    final compRows = await db.query('company', limit: 1);
    _company = compRows.isNotEmpty ? compRows.first : null;
    _coa = await db.query('chart_of_accounts', orderBy: 'account_id ASC');
    _customers = await db.query('customers', orderBy: 'name ASC');
    _vendors = await db.query('vendors', orderBy: 'name ASC');
    _inventory = await db.query('inventory', orderBy: 'item_id ASC');
    _assets = await db.query('fixed_assets', orderBy: 'asset_id ASC');
    _employees = await db.query('employees', orderBy: 'full_name ASC');
    setState(() => _isLoading = false);
  }
    int _getLiquidityRank(String type) {
    switch (type) {
      case 'Fixed Asset':
      case 'Accumulated Depreciation':
        return 1;
      case 'Inventory':
        return 2;
      case 'A/R':
        return 3;
      case 'Other Current Assets':
        return 4;
      case 'Cash':
        return 5;
      case 'Equity - Doesn\'t Close':
      case 'Equity - Gets Closed':
      case 'Equity - Retained Earnings':
        return 6;
      case 'Long Liabilities':
        return 7;
      case 'A/P':
      case 'Other Current Liabilities':
        return 8;
      default:
        return 9;
    }
  }

  void _showAddCoaDialog({VoidCallback? onCreated}) {
    final idCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final balCtrl = TextEditingController(text: '0');
    String selectedType = _peachtreeAccountTypes.first;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDState) => AlertDialog(
          title: const Text('Add Account (Chart of Accounts)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: idCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Account ID (e.g., 1010, 4010) *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Account Description / Name *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: selectedType,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Account Type (Peachtree)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: _peachtreeAccountTypes
                      .map((t) => DropdownMenuItem(value: t, child: Text(t, style: const TextStyle(fontSize: 13))))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDState(() => selectedType = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: balCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Beginning Balance (ETB)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF004D40), foregroundColor: Colors.white),
              onPressed: () async {
                if (idCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty) return;
                final db = await _dbHelper.database;
                await db.insert('chart_of_accounts', {
                  'account_id': idCtrl.text.trim(),
                  'account_name': nameCtrl.text.trim(),
                  'account_type': selectedType,
                  'beginning_balance': double.tryParse(balCtrl.text) ?? 0.0,
                  'liquidity_rank': _getLiquidityRank(selectedType),
                });
                if (mounted) Navigator.pop(ctx);
                await _loadAll();
                if (onCreated != null) onCreated();
              },
              child: const Text('Save Account'),
            ),
          ],
        ),
      ),
    );
  }
    void _showAddCustomerDialog() {
    final cidCtrl = TextEditingController(text: 'CUST-${_customers.length + 101}');
    final nameCtrl = TextEditingController();
    final tinCtrl = TextEditingController();
    final vatCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final addrCtrl = TextEditingController();
    final begBalCtrl = TextEditingController(text: '0');
    double whtRate = 0.03;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDState) => AlertDialog(
          title: const Text('Maintain Customer'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: cidCtrl, decoration: const InputDecoration(labelText: 'Customer ID *', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Customer Name *', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: tinCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Customer TIN No *', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: vatCtrl, decoration: const InputDecoration(labelText: 'VAT Registration No', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone No', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: emailCtrl, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email Address', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: addrCtrl, decoration: const InputDecoration(labelText: 'Address', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                DropdownButtonFormField<double>(
                  value: whtRate,
                  decoration: const InputDecoration(labelText: 'Withholding Tax (WHT %)', border: OutlineInputBorder(), isDense: true),
                  items: const [
                    DropdownMenuItem(value: 0.03, child: Text('3% WHT')),
                    DropdownMenuItem(value: 0.0, child: Text('0% (No WHT)')),
                    DropdownMenuItem(value: 0.30, child: Text('30% WHT')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDState(() => whtRate = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: begBalCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Beginning Balance (ETB)', border: OutlineInputBorder(), isDense: true),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF004D40), foregroundColor: Colors.white),
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final db = await _dbHelper.database;
                await db.insert('customers', {
                  'customer_id': cidCtrl.text.trim(),
                  'name': nameCtrl.text.trim(),
                  'tin_no': tinCtrl.text.trim(),
                  'vat_reg_no': vatCtrl.text.trim(),
                  'phone': phoneCtrl.text.trim(),
                  'email': emailCtrl.text.trim(),
                  'address': addrCtrl.text.trim(),
                  'wht_rate': whtRate,
                  'beginning_balance': double.tryParse(begBalCtrl.text) ?? 0.0,
                });
                if (mounted) Navigator.pop(ctx);
                _loadAll();
              },
              child: const Text('Save Customer'),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddVendorDialog() {
    final vidCtrl = TextEditingController(text: 'VEND-${_vendors.length + 101}');
    final nameCtrl = TextEditingController();
    final tinCtrl = TextEditingController();
    final vatCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final addrCtrl = TextEditingController();
    final payCtrl = TextEditingController(text: '0');
    double whtRate = 0.03;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDState) => AlertDialog(
          title: const Text('Maintain Vendor'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: vidCtrl, decoration: const InputDecoration(labelText: 'Vendor ID *', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Vendor Name *', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: tinCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Vendor TIN No *', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: vatCtrl, decoration: const InputDecoration(labelText: 'Vendor VAT Registration No', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone No', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: emailCtrl, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email Address', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: addrCtrl, decoration: const InputDecoration(labelText: 'Address', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                DropdownButtonFormField<double>(
                  value: whtRate,
                  decoration: const InputDecoration(labelText: 'WHT Rate (3%, 0%, 30%)', border: OutlineInputBorder(), isDense: true),
                  items: const [
                    DropdownMenuItem(value: 0.03, child: Text('3% WHT (Licensed Vendor)')),
                    DropdownMenuItem(value: 0.0, child: Text('0% WHT (Exempt)')),
                    DropdownMenuItem(value: 0.30, child: Text('30% WHT (Unlicensed Vendor)')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDState(() => whtRate = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: payCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Beginning Balance Payable (ETB)', border: OutlineInputBorder(), isDense: true),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF004D40), foregroundColor: Colors.white),
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final db = await _dbHelper.database;
                await db.insert('vendors', {
                  'vendor_id': vidCtrl.text.trim(),
                  'name': nameCtrl.text.trim(),
                  'tin_no': tinCtrl.text.trim(),
                  'vat_reg_no': vatCtrl.text.trim(),
                  'phone': phoneCtrl.text.trim(),
                  'email': emailCtrl.text.trim(),
                  'address': addrCtrl.text.trim(),
                  'wht_rate': whtRate,
                  'beginning_payable': double.tryParse(payCtrl.text) ?? 0.0,
                });
                if (mounted) Navigator.pop(ctx);
                _loadAll();
              },
              child: const Text('Save Vendor'),
            ),
          ],
        ),
      ),
    );
  }
    void _showAddInventoryDialog() {
    final idCtrl = TextEditingController(text: 'ITM-${_inventory.length + 101}');
    final nameCtrl = TextEditingController();
    final costCtrl = TextEditingController(text: '0');
    final priceCtrl = TextEditingController(text: '0');
    final unitsCtrl = TextEditingController(text: '0');

    String costingMethod = 'FIFO';
    String measurement = 'PCs';
    double begCostBal = 0.0;

    final measurements = ['PCs', 'Kg', 'Liter', 'Package', 'Meter', 'Unit', 'Box', 'Quintal', 'Set'];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDState) {
          void calcBegCost() {
            double c = double.tryParse(costCtrl.text) ?? 0.0;
            double u = double.tryParse(unitsCtrl.text) ?? 0.0;
            setDState(() => begCostBal = c * u);
          }

          return AlertDialog(
            title: const Text('Maintain Inventory Item'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(controller: idCtrl, decoration: const InputDecoration(labelText: 'Item ID *', border: OutlineInputBorder(), isDense: true)),
                  const SizedBox(height: 8),
                  TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Item Description / Name *', border: OutlineInputBorder(), isDense: true)),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: costingMethod,
                    decoration: const InputDecoration(labelText: 'Costing Method (FIFO / LIFO / WA)', border: OutlineInputBorder(), isDense: true),
                    items: ['FIFO', 'LIFO', 'WA'].map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
                    onChanged: (v) {
                      if (v != null) setDState(() => costingMethod = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: measurement,
                    decoration: const InputDecoration(labelText: 'Unit of Measurement', border: OutlineInputBorder(), isDense: true),
                    items: measurements.map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
                    onChanged: (v) {
                      if (v != null) setDState(() => measurement = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: costCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Unit Cost (ETB)', border: OutlineInputBorder(), isDense: true),
                    onChanged: (_) => calcBegCost(),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: priceCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Standard Selling Price (ETB)', border: OutlineInputBorder(), isDense: true),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: unitsCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Beginning Inventory Units', border: OutlineInputBorder(), isDense: true),
                    onChanged: (_) => calcBegCost(),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: Colors.teal.shade50, borderRadius: BorderRadius.circular(8)),
                    child: Text(
                      'Beginning Cost Balance: ${begCostBal.toStringAsFixed(2)} ETB',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF004D40)),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF004D40), foregroundColor: Colors.white),
                onPressed: () async {
                  if (nameCtrl.text.trim().isEmpty) return;
                  double uCost = double.tryParse(costCtrl.text) ?? 0.0;
                  double begUnits = double.tryParse(unitsCtrl.text) ?? 0.0;
                  final db = await _dbHelper.database;
                  await db.insert('inventory', {
                    'item_id': idCtrl.text.trim(),
                    'item_name': nameCtrl.text.trim(),
                    'costing_method': costingMethod,
                    'measurement': measurement,
                    'unit_cost': uCost,
                    'selling_price': double.tryParse(priceCtrl.text) ?? 0.0,
                    'beginning_units': begUnits,
                    'beginning_cost_balance': uCost * begUnits,
                    'qty_on_hand': begUnits,
                  });
                  if (mounted) Navigator.pop(ctx);
                  _loadAll();
                },
                child: const Text('Save Inventory'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showAddFixedAssetDialog() {
    final costCtrl = TextEditingController();
    final accumCtrl = TextEditingController(text: '0');
    DateTime acqDate = DateTime.now();

    final pools = {
      'Computers, Software & Data Storage (25%)': 0.25,
      'Vehicles, Machinery & Plant Equipment (20%)': 0.20,
      'Office Furniture & Fixtures (20%)': 0.20,
      'Intangible Assets (10% Straight-Line)': 0.10,
      'Buildings & Structural Works (5%)': 0.05,
    };
    String selectedPool = pools.keys.first;
    String? selectedCoaDisplay;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDState) {
          List<String> coaOptions = _coa
              .map((a) => '${a['account_id']} - ${a['account_name']}')
              .toList();
          if (coaOptions.isNotEmpty && (selectedCoaDisplay == null || !coaOptions.contains(selectedCoaDisplay))) {
            selectedCoaDisplay = coaOptions.first;
          }

          String dateStr = '${acqDate.year}-${acqDate.month.toString().padLeft(2, '0')}-${acqDate.day.toString().padLeft(2, '0')}';

          return AlertDialog(
            title: const Text('Maintain Fixed & Intangible Assets'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: selectedCoaDisplay,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Asset ID & Name (Linked to COA) *',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: coaOptions
                              .map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 12.5))))
                              .toList(),
                          onChanged: (v) => setDState(() => selectedCoaDisplay = v),
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        icon: const Icon(Icons.add_circle, color: Colors.teal),
                        tooltip: 'Quick Add COA Account',
                        onPressed: () {
                          _showAddCoaDialog(onCreated: () {
                            setDState(() {});
                          });
                        },
                      ),
                    ],
                  ),
                  if (coaOptions.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text(
                        'COA ባዶ ነው! ከጎን ያለውን (+) ቁልፍ ተጭነው Asset Account ይፍጠሩ።',
                        style: TextStyle(color: Colors.red, fontSize: 12),
                      ),
                    ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: selectedPool,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Depreciation Pool & Rate', border: OutlineInputBorder(), isDense: true),
                    items: pools.keys
                        .map((p) => DropdownMenuItem(value: p, child: Text(p, style: const TextStyle(fontSize: 12.5))))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDState(() => selectedPool = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: Text('Acquisition Date: $dateStr', style: const TextStyle(fontSize: 13))),
                      TextButton.icon(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                                                        initialDate: acqDate,
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2040),
                          );
                          if (picked != null) setDState(() => acqDate = picked);
                        },
                        icon: const Icon(Icons.calendar_today, size: 16),
                        label: const Text('Pick Date'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: costCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Acquisition Cost (ETB) *', border: OutlineInputBorder(), isDense: true),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: accumCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Accumulated Depreciation (ETB)', border: OutlineInputBorder(), isDense: true),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF004D40), foregroundColor: Colors.white),
                onPressed: () async {
                  if (selectedCoaDisplay == null || costCtrl.text.trim().isEmpty) return;
                  var parts = selectedCoaDisplay!.split(' - ');
                  String aId = parts.first.trim();
                  String aName = parts.length > 1 ? parts.sublist(1).join(' - ').trim() : aId;

                  final db = await _dbHelper.database;
                  await db.insert('fixed_assets', {
                    'asset_id': aId,
                    'asset_name': aName,
                    'coa_account_id': aId,
                    'pool_category': selectedPool,
                    'depreciation_rate': pools[selectedPool],
                    'acquisition_date': dateStr,
                    'cost': double.tryParse(costCtrl.text) ?? 0.0,
                    'accumulated_dep': double.tryParse(accumCtrl.text) ?? 0.0,
                  });
                  if (mounted) Navigator.pop(ctx);
                  _loadAll();
                },
                child: const Text('Save Fixed Asset'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showAddEmployeeDialog() {
    final eidCtrl = TextEditingController(text: 'EMP-${_employees.length + 101}');
    final nameCtrl = TextEditingController();
    final posCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final emgNameCtrl = TextEditingController();
    final emgAddrCtrl = TextEditingController();
    final emgPhoneCtrl = TextEditingController();
    final salCtrl = TextEditingController();

    final transTaxCtrl = TextEditingController(text: '0');
    final transNonTaxCtrl = TextEditingController(text: '0');
    final houseTaxCtrl = TextEditingController(text: '0');
    final houseNonTaxCtrl = TextEditingController(text: '0');
    final posTaxCtrl = TextEditingController(text: '0');
    final posNonTaxCtrl = TextEditingController(text: '0');
    final hardTaxCtrl = TextEditingController(text: '0');
    final hardNonTaxCtrl = TextEditingController(text: '0');
    final otTaxCtrl = TextEditingController(text: '0');
    final otherTaxCtrl = TextEditingController(text: '0');
    final otherNonTaxCtrl = TextEditingController(text: '0');

    DateTime hiringDate = DateTime.now();

    Widget allowanceRow(String label, TextEditingController taxC, TextEditingController nonTaxC) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.teal)),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: taxC,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Taxable (ETB)', border: OutlineInputBorder(), isDense: true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: nonTaxC,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Non-Taxable (ETB)', border: OutlineInputBorder(), isDense: true),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDState) {
          String hireStr = '${hiringDate.year}-${hiringDate.month.toString().padLeft(2, '0')}-${hiringDate.day.toString().padLeft(2, '0')}';

          return AlertDialog(
            title: const Text('Maintain Employee Master Record'),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(controller: eidCtrl, decoration: const InputDecoration(labelText: 'Employee ID *', border: OutlineInputBorder(), isDense: true)),
                    const SizedBox(height: 8),
                    TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name *', border: OutlineInputBorder(), isDense: true)),
                    const SizedBox(height: 8),
                    TextField(controller: posCtrl, decoration: const InputDecoration(labelText: 'Job Position / Title', border: OutlineInputBorder(), isDense: true)),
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
                        Expanded(child: Text('Hiring Date: $hireStr', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
                        TextButton.icon(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: hiringDate,
                              firstDate: DateTime(1990),
                              lastDate: DateTime(2040),
                            );
                            if (picked != null) setDState(() => hiringDate = picked);
                          },
                          icon: const Icon(Icons.calendar_today, size: 16),
                          label: const Text('Calendar'),
                        ),
                      ],
                    ),
                    const Divider(),
                    const Text('Emergency Contact Details', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 6),
                    TextField(controller: emgNameCtrl, decoration: const InputDecoration(labelText: 'Emergency Contact Name', border: OutlineInputBorder(), isDense: true)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: TextField(controller: emgAddrCtrl, decoration: const InputDecoration(labelText: 'Emergency Address', border: OutlineInputBorder(), isDense: true))),
                        const SizedBox(width: 8),
                        Expanded(child: TextField(controller: emgPhoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Emergency Phone', border: OutlineInputBorder(), isDense: true))),
                      ],
                    ),
                    const Divider(),
                    TextField(
                      controller: salCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Basic Monthly Salary (ETB) *', border: OutlineInputBorder(), isDense: true),
                    ),
                    const SizedBox(height: 10),
                    const Text('Ethiopian Allowances (Taxable & Non-Taxable)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 6),
                    allowanceRow('1. Transportation Allowance (Fuel / Commute)', transTaxCtrl, transNonTaxCtrl),
                    allowanceRow('2. Housing / House Allowance', houseTaxCtrl, houseNonTaxCtrl),
                    allowanceRow('3. Position / Responsibility Allowance', posTaxCtrl, posNonTaxCtrl),
                                        allowanceRow('4. Hardship / Desert Allowance (በረሃ አበል)', hardTaxCtrl, hardNonTaxCtrl),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: TextField(
                        controller: otTaxCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: '5. Overtime Pay (Taxable ETB)', border: OutlineInputBorder(), isDense: true),
                      ),
                    ),
                    allowanceRow('6. Other Allowances (Medical / Representation / Per Diem)', otherTaxCtrl, otherNonTaxCtrl),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF004D40), foregroundColor: Colors.white),
                onPressed: () async {
                  if (nameCtrl.text.trim().isEmpty) return;
                  final db = await _dbHelper.database;
                  await db.insert('employees', {
                    'emp_id': eidCtrl.text.trim(),
                    'full_name': nameCtrl.text.trim(),
                    'position': posCtrl.text.trim(),
                    'phone': phoneCtrl.text.trim(),
                    'email': emailCtrl.text.trim(),
                    'hiring_date': hireStr,
                    'emergency_name': emgNameCtrl.text.trim(),
                    'emergency_address': emgAddrCtrl.text.trim(),
                    'emergency_phone': emgPhoneCtrl.text.trim(),
                    'basic_salary': double.tryParse(salCtrl.text) ?? 0.0,
                    'transport_taxable': double.tryParse(transTaxCtrl.text) ?? 0.0,
                    'transport_nontaxable': double.tryParse(transNonTaxCtrl.text) ?? 0.0,
                    'housing_taxable': double.tryParse(houseTaxCtrl.text) ?? 0.0,
                    'housing_nontaxable': double.tryParse(houseNonTaxCtrl.text) ?? 0.0,
                    'position_taxable': double.tryParse(posTaxCtrl.text) ?? 0.0,
                    'position_nontaxable': double.tryParse(posNonTaxCtrl.text) ?? 0.0,
                    'hardship_taxable': double.tryParse(hardTaxCtrl.text) ?? 0.0,
                    'hardship_nontaxable': double.tryParse(hardNonTaxCtrl.text) ?? 0.0,
                    'overtime_taxable': double.tryParse(otTaxCtrl.text) ?? 0.0,
                    'other_taxable': double.tryParse(otherTaxCtrl.text) ?? 0.0,
                    'other_nontaxable': double.tryParse(otherNonTaxCtrl.text) ?? 0.0,
                  });
                  if (mounted) Navigator.pop(ctx);
                  _loadAll();
                },
                child: const Text('Save Employee'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _deleteRecord(String table, int id) async {
    final db = await _dbHelper.database;
    await db.delete(table, where: 'id = ?', whereArgs: [id]);
    _loadAll();
  }

  Widget _listExportButtons(String reportTitle, List<ReportExportLine> lines) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => ExportService.exportAndPrintPdf(
                company: _company,
                reportTitle: reportTitle,
                periodLabel: 'Master Register Report',
                lines: lines,
              ),
              icon: const Icon(Icons.print, size: 16, color: Colors.red),
              label: const Text('Print / PDF List', style: TextStyle(fontSize: 12)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => ExportService.exportToExcel(
                company: _company,
                reportTitle: reportTitle,
                periodLabel: 'Master Register Report',
                lines: lines,
              ),
              icon: const Icon(Icons.table_view, size: 16, color: Colors.green),
              label: const Text('Export Excel List', style: TextStyle(fontSize: 12)),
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
          title: const Text('Maintain Master Records & Setup'),
          backgroundColor: const Color(0xFF004D40),
          foregroundColor: Colors.white,
          bottom: const TabBar(
            isScrollable: true,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.amber,
            tabs: [
              Tab(text: '1. Chart of Accounts'),
              Tab(text: '2. Customers'),
              Tab(text: '3. Vendors'),
              Tab(text: '4. Inventory'),
              Tab(text: '5. Fixed Assets'),
              Tab(text: '6. Employees'),
            ],
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  Scaffold(
                    body: Column(
                      children: [
                        _listExportButtons(
                          'Chart of Accounts List Report',
                          _coa
                              .map((a) => ReportExportLine(
                                    label: '${a['account_id']} - ${a['account_name']} (${a['account_type']})',
                                    amount: (a['beginning_balance'] as num?)?.toDouble() ?? 0.0,
                                  ))
                              .toList(),
                        ),
                        Expanded(
                          child: _coa.isEmpty
                              ? const Center(child: Text('No accounts yet. Tap + Add Account to create your Chart of Accounts.'))
                              : ListView.builder(
                                  padding: const EdgeInsets.all(10),
                                  itemCount: _coa.length,
                                  itemBuilder: (ctx, i) {
                                    final item = _coa[i];
                                    return Card(
                                      child: ListTile(
                                        title: Text('${item['account_id']} - ${item['account_name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                        subtitle: Text('Type: ${item['account_type']} | Beg Bal: ${item['beginning_balance']} ETB'),
                                        trailing: IconButton(
                                          icon: const Icon(Icons.delete, color: Colors.red),
                                          onPressed: () => _deleteRecord('chart_of_accounts', item['id'] as int),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
                    floatingActionButton: FloatingActionButton.extended(
                      backgroundColor: const Color(0xFF004D40),
                      foregroundColor: Colors.white,
                      onPressed: () => _showAddCoaDialog(),
                      icon: const Icon(Icons.add),
                      label: const Text('Add Account'),
                    ),
                  ),
                  Scaffold(
                    body: Column(
                      children: [
                        _listExportButtons(
                          'List of Customers Report',
                          _customers
                              .map((c) => ReportExportLine(
                                    label: '${c['customer_id']} | ${c['name']} (TIN: ${c['tin_no']}, WHT: ${((c['wht_rate'] as num) * 100).toStringAsFixed(0)}%)',
                                    amount: (c['beginning_balance'] as num?)?.toDouble() ?? 0.0,
                                  ))
                              .toList(),
                        ),
                        Expanded(
                          child: ListView.builder(
                            padding: const EdgeInsets.all(10),
                            itemCount: _customers.length,
                            itemBuilder: (ctx, i) {
                              final c = _customers[i];
                              return Card(
                                child: ListTile(
                                  title: Text('${c['customer_id']} - ${c['name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                  subtitle: Text('TIN: ${c['tin_no']} | Email: ${c['email']}\nWHT: ${((c['wht_rate'] as num) * 100).toStringAsFixed(0)}% | Beg Bal: ${c['beginning_balance']} ETB'),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.delete, color: Colors.red),
                                    onPressed: () => _deleteRecord('customers', c['id'] as int),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    floatingActionButton: FloatingActionButton.extended(
                      backgroundColor: const Color(0xFF004D40),
                      foregroundColor: Colors.white,
                      onPressed: _showAddCustomerDialog,
                      icon: const Icon(Icons.person_add),
                      label: const Text('Add Customer'),
                    ),
                  ),
                  Scaffold(
                    body: Column(
                      children: [
                        _listExportButtons(
                          'List of Vendors Report',
                          _vendors
                              .map((v) => ReportExportLine(
                                    label: '${v['vendor_id']} | ${v['name']} (TIN: ${v['tin_no']}, VAT: ${v['vat_reg_no']}, WHT: ${((v['wht_rate'] as num) * 100).toStringAsFixed(0)}%)',
                                    amount: (v['beginning_payable'] as num?)?.toDouble() ?? 0.0,
                                  ))
                              .toList(),
                        ),
                        Expanded(
                          child: ListView.builder(
                            padding: const EdgeInsets.all(10),
                            itemCount: _vendors.length,
                            itemBuilder: (ctx, i) {
                              final v = _vendors[i];
                              return Card(
                                child: ListTile(
                                  title: Text('${v['vendor_id']} - ${v['name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                  subtitle: Text('TIN: ${v['tin_no']} | VAT Reg: ${v['vat_reg_no']} | Email: ${v['email']}\nWHT Rate: ${((v['wht_rate'] as num) * 100).toStringAsFixed(0)}% | Payable: ${v['beginning_payable']} ETB'),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.delete, color: Colors.red),
                                    onPressed: () => _deleteRecord('vendors', v['id'] as int),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    floatingActionButton: FloatingActionButton.extended(
                      backgroundColor: const Color(0xFF004D40),
                      foregroundColor: Colors.white,
                      onPressed: _showAddVendorDialog,
                      icon: const Icon(Icons.store),
                      label: const Text('Add Vendor'),
                    ),
                  ),
                                    Scaffold(
                    body: Column(
                      children: [
                        _listExportButtons(
                          'List of Inventory Report',
                          _inventory
                              .map((it) => ReportExportLine(
                                    label: '${it['item_id']} | ${it['item_name']} [${it['costing_method']}] (${it['qty_on_hand']} ${it['measurement']} @ ${it['unit_cost']} ETB)',
                                    amount: (it['beginning_cost_balance'] as num?)?.toDouble() ?? 0.0,
                                  ))
                              .toList(),
                        ),
                        Expanded(
                          child: ListView.builder(
                            padding: const EdgeInsets.all(10),
                            itemCount: _inventory.length,
                            itemBuilder: (ctx, i) {
                              final it = _inventory[i];
                              return Card(
                                child: ListTile(
                                  title: Text('${it['item_id']} - ${it['item_name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                  subtitle: Text('Method: ${it['costing_method']} | Unit: ${it['measurement']} | Beg Units: ${it['beginning_units']}\nUnit Cost: ${it['unit_cost']} | Beg Cost Bal: ${it['beginning_cost_balance']} ETB'),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.delete, color: Colors.red),
                                    onPressed: () => _deleteRecord('inventory', it['id'] as int),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    floatingActionButton: FloatingActionButton.extended(
                      backgroundColor: const Color(0xFF004D40),
                      foregroundColor: Colors.white,
                      onPressed: _showAddInventoryDialog,
                      icon: const Icon(Icons.inventory),
                      label: const Text('Add Item'),
                    ),
                  ),
                  Scaffold(
                    body: Column(
                      children: [
                        _listExportButtons(
                          'List of Fixed & Intangible Assets Report',
                          _assets
                              .map((a) => ReportExportLine(
                                    label: '${a['asset_id']} - ${a['asset_name']} (${a['pool_category']})',
                                    amount: (a['cost'] as num?)?.toDouble() ?? 0.0,
                                  ))
                              .toList(),
                        ),
                        Expanded(
                          child: ListView.builder(
                            padding: const EdgeInsets.all(10),
                            itemCount: _assets.length,
                            itemBuilder: (ctx, i) {
                              final a = _assets[i];
                              return Card(
                                child: ListTile(
                                  title: Text('${a['asset_id']} - ${a['asset_name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                  subtitle: Text('${a['pool_category']} | Acquired: ${a['acquisition_date']}\nCost: ${a['cost']} ETB | Accum Dep: ${a['accumulated_dep']} ETB'),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.delete, color: Colors.red),
                                    onPressed: () => _deleteRecord('fixed_assets', a['id'] as int),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    floatingActionButton: FloatingActionButton.extended(
                      backgroundColor: const Color(0xFF004D40),
                      foregroundColor: Colors.white,
                      onPressed: _showAddFixedAssetDialog,
                      icon: const Icon(Icons.domain),
                      label: const Text('Add Asset'),
                    ),
                  ),
                                    Scaffold(
                    body: Column(
                      children: [
                        _listExportButtons(
                          'List of Employees Report',
                          _employees.map((e) {
                            double taxAll = ((e['transport_taxable'] as num?)?.toDouble() ?? 0) +
                                ((e['housing_taxable'] as num?)?.toDouble() ?? 0) +
                                ((e['position_taxable'] as num?)?.toDouble() ?? 0) +
                                ((e['hardship_taxable'] as num?)?.toDouble() ?? 0) +
                                ((e['overtime_taxable'] as num?)?.toDouble() ?? 0) +
                                ((e['other_taxable'] as num?)?.toDouble() ?? 0);
                            double nonTaxAll = ((e['transport_nontaxable'] as num?)?.toDouble() ?? 0) +
                                ((e['housing_nontaxable'] as num?)?.toDouble() ?? 0) +
                                ((e['position_nontaxable'] as num?)?.toDouble() ?? 0) +
                                ((e['hardship_nontaxable'] as num?)?.toDouble() ?? 0) +
                                ((e['other_nontaxable'] as num?)?.toDouble() ?? 0);
                            return ReportExportLine(
                              label: '${e['emp_id']} | ${e['full_name']} (${e['position']}) - Hired: ${e['hiring_date']} | TaxAll: $taxAll, NonTaxAll: $nonTaxAll',
                              amount: (e['basic_salary'] as num?)?.toDouble() ?? 0.0,
                            );
                          }).toList(),
                        ),
                        Expanded(
                          child: ListView.builder(
                            padding: const EdgeInsets.all(10),
                            itemCount: _employees.length,
                            itemBuilder: (ctx, i) {
                              final e = _employees[i];
                              return Card(
                                child: ListTile(
                                  title: Text('${e['emp_id']} - ${e['full_name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                  subtitle: Text('Pos: ${e['position']} | Hired: ${e['hiring_date']} | Tel: ${e['phone']}\nEmergency: ${e['emergency_name']} (${e['emergency_phone']}) | Basic: ${e['basic_salary']} ETB'),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.delete, color: Colors.red),
                                    onPressed: () => _deleteRecord('employees', e['id'] as int),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    floatingActionButton: FloatingActionButton.extended(
                      backgroundColor: const Color(0xFF004D40),
                      foregroundColor: Colors.white,
                      onPressed: _showAddEmployeeDialog,
                      icon: const Icon(Icons.badge),
                      label: const Text('Add Employee'),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
