import 'package:flutter/material.dart';
import 'database_helper.dart';

class PurchasesScreen extends StatefulWidget {
  const PurchasesScreen({super.key});

  @override
  State<PurchasesScreen> createState() => _PurchasesScreenState();
}

class _PurchasesScreenState extends State<PurchasesScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Purchase Controllers
  final _purchaseFormKey = GlobalKey<FormState>();
  final _supplierController = TextEditingController();
  final _supplierTinController = TextEditingController();
  final _invoiceController = TextEditingController();
  final _amountController = TextEditingController();

  DateTime _purchaseDate = DateTime.now();
  String _supplyCategory = 'GOODS';
  String _vatType = 'STANDARD_15';
  bool _hasValidTinAndLicense = true;
  List<Map<String, dynamic>> _purchasesList = [];

  // Fixed Asset & Depreciation Controllers
  final _assetFormKey = GlobalKey<FormState>();
  final _assetNameController = TextEditingController();
  final _assetCostController = TextEditingController();
  String _selectedPool = 'General Pool (20%)';
  List<Map<String, dynamic>> _assetsList = [];

  final Map<String, double> _taxDepRates = {
    'Building / Structure (5%)': 5.0,
    'Intangible Asset (10%)': 10.0,
    'General Pool (20%)': 20.0,
    'Computer & Software (25%)': 25.0,
  };

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  Future<void> _loadData() async {
    final db = await DatabaseHelper.instance.database;
    final purchases = await db.query('transactions', where: 'tx_type = ?', whereArgs: ['PURCHASE'], orderBy: 'id DESC');
    final assets = await db.query('fixed_assets', orderBy: 'id DESC');
    setState(() {
      _purchasesList = purchases;
      _assetsList = assets;
    });
  }

  double get _baseAmount => double.tryParse(_amountController.text) ?? 0.0;
  double get _vatAmount => _vatType == 'STANDARD_15' ? _baseAmount * 0.15 : 0.0;
  double get _whtAmount => DatabaseHelper.calculateWithholdingTax(
        baseAmount: _baseAmount,
        supplyCategory: _supplyCategory,
        hasValidTinAndLicense: _hasValidTinAndLicense,
      );
  double get _netPaid => _baseAmount + _vatAmount - _whtAmount;

  Future<void> _savePurchase() async {
    if (!_purchaseFormKey.currentState!.validate()) return;

    final txData = {
      'tx_date': _purchaseDate.toIso8601String().split('T')[0],
      'fiscal_year': _purchaseDate.year,
      'fiscal_month': _purchaseDate.month,
      'tx_type': 'PURCHASE',
      'supply_category': _supplyCategory,
      'vat_type': _vatType,
      'invoice_no': _invoiceController.text.trim(),
      'counterparty_name': _supplierController.text.trim(),
      'counterparty_tin': _supplierTinController.text.trim(),
      'has_valid_license': _hasValidTinAndLicense ? 1 : 0,
      'taxable_amount': _baseAmount,
      'vat_amount': _vatAmount,
      'wht_amount': _whtAmount,
      'net_total': _netPaid,
      'payment_method': _baseAmount >= 50000 ? 'Bank Transfer' : 'Cash',
    };

    await DatabaseHelper.instance.insertTransactionWithJournal(txData);
    _supplierController.clear();
    _supplierTinController.clear();
    _invoiceController.clear();
    _amountController.clear();
    await _loadData();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ግዥ እና Withholding Tax በተሳካ ሁኔታ ተመዝግቧል!')),
      );
    }
  }

  Future<void> _saveAsset() async {
    if (!_assetFormKey.currentState!.validate()) return;
    final db = await DatabaseHelper.instance.database;
    double cost = double.parse(_assetCostController.text);
    double rate = _taxDepRates[_selectedPool]!;
    double annualDep = cost * (rate / 100.0);
    String today = DateTime.now().toIso8601String().split('T')[0];

    await db.transaction((txn) async {
      await txn.insert('fixed_assets', {
        'asset_name': _assetNameController.text.trim(),
        'pool_category': _selectedPool,
        'rate_percent': rate,
        'acquisition_date': today,
        'cost': cost,
        'accumulated_dep': annualDep,
      });

      // Post Annual Tax Depreciation to Peachtree Journal
      await txn.insert('journal_entries', {
        'entry_date': today,
        'fiscal_year': DateTime.now().year,
        'fiscal_month': DateTime.now().month,
        'reference_no': 'DEP-${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}',
        'description': 'Tax Depreciation ($_selectedPool) - ${_assetNameController.text.trim()}',
        'account_code': '6040',
        'debit': annualDep,
        'credit': 0.0,
        'source_module': 'Depreciation',
      });
      await txn.insert('journal_entries', {
        'entry_date': today,
        'fiscal_year': DateTime.now().year,
        'fiscal_month': DateTime.now().month,
        'reference_no': 'DEP-${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}',
        'description': 'Accumulated Dep - ${_assetNameController.text.trim()}',
        'account_code': '1590',
        'debit': 0.0,
        'credit': annualDep,
        'source_module': 'Depreciation',
      });
    });

    _assetNameController.clear();
    _assetCostController.clear();
    await _loadData();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ቋሚ ንብረት እና የታክስ እርጅና ቅናሽ ተመዝግቧል!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ግዥ (WHT 3%) & Depreciation'),
        backgroundColor: Colors.indigo.shade800,
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(text: 'ግዥ (Purchases & WHT)'),
            Tab(text: 'እርጅና ቅናሽ (Tax Depreciation)'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildPurchaseTab(),
          _buildDepreciationTab(),
        ],
      ),
    );
  }

  Widget _buildPurchaseTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Form(
            key: _purchaseFormKey,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    TextFormField(
                      controller: _supplierController,
                      decoration: const InputDecoration(labelText: 'የአቅራቢ ስም (Supplier Name)', border: OutlineInputBorder()),
                      validator: (v) => v == null || v.isEmpty ? 'የአቅራቢ ስም ያስገቡ' : null,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _supplierTinController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Supplier TIN', border: OutlineInputBorder()),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: _invoiceController,
                            decoration: const InputDecoration(labelText: 'ደረሰኝ / Invoice No', border: OutlineInputBorder()),
                            validator: (v) => v == null || v.isEmpty ? 'ደረሰኝ ቁጥር ያስገቡ' : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: _vatType,
                            decoration: const InputDecoration(labelText: 'የVAT ዓይነት', border: OutlineInputBorder()),
                            items: const [
                              DropdownMenuItem(value: 'STANDARD_15', child: Text('15% Input VAT')),
                              DropdownMenuItem(value: 'ZERO_RATED_0', child: Text('0% Zero-Rated')),
                              DropdownMenuItem(value: 'EXEMPT', child: Text('Exempt (ነጻ)')),
                            ],
                            onChanged: (v) => setState(() => _vatType = v!),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: _supplyCategory,
                            decoration: const InputDecoration(labelText: 'የግዥ ዓይነት', border: OutlineInputBorder()),
                            items: const [
                              DropdownMenuItem(value: 'GOODS', child: Text('ዕቃ (Goods >20k)')),
                              DropdownMenuItem(value: 'SERVICES', child: Text('አገልግሎት (>10k)')),
                            ],
                            onChanged: (v) => setState(() => _supplyCategory = v!),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _amountController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'ከቫት በፊት ዋጋ (Base Amount ETB)', border: OutlineInputBorder()),
                      onChanged: (_) => setState(() {}),
                      validator: (v) => (double.tryParse(v ?? '') ?? 0) <= 0 ? 'ትክክለኛ መጠን ያስገቡ' : null,
),
SwitchListTile(
title: const Text('አቅራቢው ህጋዊ TIN እና የታደሰ ፈቃድ አለው?'),
subtitle: Text(_hasValidTinAndLicense ? 'አለው (3% WHT ይቆረጣል)' : 'የለውም (30% WHT ይቆረጣል!)'),
value: _hasValidTinAndLicense,
onChanged: (v) => setState(() => _hasValidTinAndLicense = v),
),
if (_baseAmount >= 50000)
Container(
padding: const EdgeInsets.all(8),
color: Colors.amber.shade100,
child: const Text('ማሳሰቢያ፡ ከ50,000 ብር በላይ ግዥ በባንክ/ቼክ መከፈል አለበት (Tax Law)!', style: TextStyle(fontSize: 12)),
),
const SizedBox(height: 8),
Container(
padding: const EdgeInsets.all(10),
color: Colors.indigo.shade50,
child: Column(
children: [
Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
const Text('Input VAT (15%):'),
Text('${_vatAmount.toStringAsFixed(2)} ETB'),
]),
Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
Text(_hasValidTinAndLicense ? 'Withholding Tax (3%):' : 'Penalty WHT (30%):'),
Text('- ${_whtAmount.toStringAsFixed(2)} ETB', style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
]),
const Divider(),
Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
const Text('ለአቅራቢው የሚከፈል የተጣራ:', style: TextStyle(fontWeight: FontWeight.bold)),
Text('${_netPaid.toStringAsFixed(2)} ETB', style: const TextStyle(fontWeight: FontWeight.bold)),
]),
],
),
),
const SizedBox(height: 12),
SizedBox(
width: double.infinity,
child: ElevatedButton(
onPressed: _savePurchase,
style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo.shade800, foregroundColor: Colors.white),
child: const Text('ግዥውን መዝግብ (Save Purchase)'),
),
),
],
),
),
),
),
const SizedBox(height: 12),
..._purchasesList.map((p) => Card(
child: ListTile(
title: Text('${p['counterparty_name']} (${p['invoice_no']})'),
subtitle: Text('VAT: ${p['vat_amount']} | WHT: ${p['wht_amount']}'),
trailing: Text('${(p['net_total'] as num).toStringAsFixed(2)} ETB'),
),
)),
],
),
);
}
Widget _buildDepreciationTab() {
return SingleChildScrollView(
padding: const EdgeInsets.all(16),
child: Column(
children: [
Form(
key: _assetFormKey,
child: Card(
child: Padding(
padding: const EdgeInsets.all(14),
child: Column(
children: [
TextFormField(
controller: _assetNameController,
decoration: const InputDecoration(labelText: 'የንብረቱ ስም (Asset Name)', border: OutlineInputBorder()),
validator: (v) => v == null || v.isEmpty ? 'የንብረቱን ስም ያስገቡ' : null,
),
const SizedBox(height: 10),
DropdownButtonFormField(
value: _selectedPool,
decoration: const InputDecoration(labelText: 'የኢትዮጵያ ታክስ ህግ ምድብ (Tax Pool)', border: OutlineInputBorder()),
items: _taxDepRates.keys.map((k) => DropdownMenuItem(value: k, child: Text(k))).toList(),
onChanged: (v) => setState(() => _selectedPool = v!),
),
const SizedBox(height: 10),
TextFormField(
controller: _assetCostController,
keyboardType: const TextInputType.numberWithOptions(decimal: true),
decoration: const InputDecoration(labelText: 'የተገዛበት ዋጋ (Acquisition Cost ETB)', border: OutlineInputBorder()),
validator: (v) => (double.tryParse(v ?? '') ?? 0) <= 0 ? 'ትክክለኛ ዋጋ ያስገቡ' : null,
),
const SizedBox(height: 12),
SizedBox(
width: double.infinity,
child: ElevatedButton(
onPressed: _saveAsset,
style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo.shade800, foregroundColor: Colors.white),
child: const Text('ንብረቱንና እርጅና ቅናሹን መዝግብ'),
),
),
],
),
),
),
),
const SizedBox(height: 12),
..._assetsList.map((a) {
double cost = (a['cost'] as num).toDouble();
double dep = (a['accumulated_dep'] as num).toDouble();
return Card(
child: ListTile(
title: Text('${a['asset_name']} (${a['pool_category']})'),
subtitle: Text('Cost: ${cost.toStringAsFixed(2)} | Annual Dep: ${dep.toStringAsFixed(2)}'),
trailing: Text('NBV:\n${(cost - dep).toStringAsFixed(2)}', textAlign: TextAlign.right),
),
);
}),
],
),
);
}
}
