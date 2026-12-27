import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'database_helper.dart';

class PurchaseScreen extends StatefulWidget {
  final int initialTabIndex;
  const PurchaseScreen({super.key, this.initialTabIndex = 0});

  @override
  State<PurchaseScreen> createState() => _PurchaseScreenState();
}

class _PurchaseScreenState extends State<PurchaseScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final DatabaseHelper dbHelper = DatabaseHelper.instance;
  final NumberFormat fmt = NumberFormat('#,##0.00');

  List<Map<String, dynamic>> vendors = [];
  List<Map<String, dynamic>> items = [];
  List<Map<String, dynamic>> accounts = [];
  List<Map<String, dynamic>> purchaseDocs = [];
  List<Map<String, dynamic>> purchaseOrders = [];
  Map<String, dynamic>? companyProfile;
  Map<String, dynamic>? selectedVendorRow;

  int? selectedVendorId;
  int? selectedItemId;

  final dateCtrl = TextEditingController(text: DateFormat('yyyy-MM-dd').format(DateTime.now()));
  final billNoCtrl = TextEditingController();
  final fsNoCtrl = TextEditingController();
  final vendorNameCtrl = TextEditingController();
  final vendorTinCtrl = TextEditingController();
  final descCtrl = TextEditingController();
  final qtyCtrl = TextEditingController(text: '1');
  final unitCostCtrl = TextEditingController(text: '0');
  final paidCtrl = TextEditingController(text: '0');

  // Extra 1 Debit & 1 Credit Line
  String? extraDrAccId;
  final extraDrAmtCtrl = TextEditingController(text: '0');
  String? extraCrAccId;
  final extraCrAmtCtrl = TextEditingController(text: '0');

  String supplyCategory = '15% Standard';
  String selectedWhtType = '3% WHT';
  String paymentMethod = 'Cash';

  String? expOrInvAccId;
  String? inputVatAccId;
  String? whtPayAccId;
  String? cashAccId;
  String? apAccId;

  bool isSaving = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 2),
    );
    billNoCtrl.text = 'BILL-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    _loadInitialData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    dateCtrl.dispose();
    billNoCtrl.dispose();
    fsNoCtrl.dispose();
    vendorNameCtrl.dispose();
    vendorTinCtrl.dispose();
    descCtrl.dispose();
    qtyCtrl.dispose();
    unitCostCtrl.dispose();
    paidCtrl.dispose();
    extraDrAmtCtrl.dispose();
    extraCrAmtCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    final db = await dbHelper.database;
    final compId = await dbHelper.getActiveCompanyId();
    final comp = await dbHelper.getCompanyProfile();
    final vends = await db.query('parties', where: "company_id = ? AND type = 'Vendor'", whereArgs: [compId], orderBy: 'name ASC');
    final invItems = await db.query('inventory', where: 'company_id = ?', whereArgs: [compId], orderBy: 'item_name ASC');
    final coa = await dbHelper.getChartOfAccounts();
    final docs = await dbHelper.getSourceDocuments(docType: 'Purchase Bill');
    final orders = await dbHelper.getSourceDocuments(docType: 'Purchase Order');

    final defExp = await dbHelper.getAppSetting('def_vend_exp_acc');
    final defAp = await dbHelper.getAppSetting('def_vend_ap_acc');
    final defCash = await dbHelper.getAppSetting('def_vend_cash_acc');
    final defInVat = await dbHelper.getAppSetting('def_vend_invat_acc');
    final defWht = await dbHelper.getAppSetting('def_vend_wht_acc');
    final defWhtType = await dbHelper.getAppSetting('def_vend_wht_type');

    if (!mounted) return;
    setState(() {
      companyProfile = comp;
      vendors = vends;
      items = invItems;
      accounts = coa;
      purchaseDocs = docs;
      purchaseOrders = orders;
      expOrInvAccId ??= defExp;
      apAccId ??= defAp;
      cashAccId ??= defCash;
      inputVatAccId ??= defInVat;
      whtPayAccId ??= defWht;
      if (defWhtType != null) selectedWhtType = defWhtType;
    });
  }

  double get _baseAmount {
    final q = double.tryParse(qtyCtrl.text) ?? 0.0;
    final c = double.tryParse(unitCostCtrl.text) ?? 0.0;
    return q * c;
  }

  double get _inputVat => supplyCategory == '15% Standard' ? _baseAmount * 0.15 : 0.0;

  double get _whtRate {
    if (selectedWhtType == '3% WHT') return 3.0;
    if (selectedWhtType == '30% WHT') return 30.0;
    if (selectedWhtType == '2% WHT') return 2.0;
    return 0.0;
  }

  double get _whtAmount => _baseAmount * (_whtRate / 100.0);

  double get _netPayable => (_baseAmount + _inputVat) - _whtAmount;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Purchases, Orders & Vendor Payments'),
        actions: [
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            onPressed: purchaseDocs.isEmpty ? null : () => _printVoucherWithQr(purchaseDocs.first, isExport: false),
            icon: const Icon(Icons.print, size: 18),
            label: const Text('Print / PDF'),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.amber),
            onPressed: purchaseDocs.isEmpty ? null : () => _printVoucherWithQr(purchaseDocs.first, isExport: true),
            icon: const Icon(Icons.ios_share, size: 18),
            label: const Text('Export'),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.amber,
          tabs: const [
            Tab(icon: Icon(Icons.shopping_cart), text: 'Purchase Bills'),
            Tab(icon: Icon(Icons.assignment_add), text: 'Purchase Orders'),
            Tab(icon: Icon(Icons.account_balance_wallet), text: 'Pay Bills'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildPurchaseBillTab(isOrderMode: false),
          _buildPurchaseBillTab(isOrderMode: true),
          _buildPayBillsTab(),
        ],
      ),
    );
  }
    Widget _buildPurchaseBillTab({required bool isOrderMode}) {
    final activeList = isOrderMode ? purchaseOrders : purchaseDocs;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isOrderMode ? 'New Purchase Order (Vendor Order)' : 'New Purchase Bill',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF17365D)),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: dateCtrl,
                          readOnly: true,
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: DateTime.tryParse(dateCtrl.text) ?? DateTime.now(),
                              firstDate: DateTime(2010),
                              lastDate: DateTime(2050),
                            );
                            if (picked != null) {
                              setState(() => dateCtrl.text = DateFormat('yyyy-MM-dd').format(picked));
                            }
                          },
                          decoration: InputDecoration(
                            labelText: isOrderMode ? 'Order Date' : 'Bill Date',
                            border: const OutlineInputBorder(),
                            suffixIcon: const Icon(Icons.calendar_month),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: billNoCtrl,
                          decoration: InputDecoration(
                            labelText: isOrderMode ? 'Purchase Order No.' : 'Bill / Voucher No.',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: fsNoCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Supplier FS / Inv No.',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    value: selectedVendorId,
                    decoration: const InputDecoration(
                      labelText: 'Select Vendor / Supplier',
                      border: OutlineInputBorder(),
                    ),
                    items: vendors.map((v) {
                      final hasLic = (v['has_license'] ?? 1) == 1;
                      return DropdownMenuItem<int>(
                        value: v['id'] as int,
                        child: Text('${v['name']} (${hasLic ? '3% WHT' : '30% WHT'})'),
                      );
                    }).toList(),
                    onChanged: (id) {
                      final vend = vendors.firstWhere((v) => v['id'] == id);
                      final hasLic = (vend['has_license'] ?? 1) == 1;
                      setState(() {
                        selectedVendorId = id;
                        selectedVendorRow = vend;
                        vendorNameCtrl.text = vend['name']?.toString() ?? '';
                        vendorTinCtrl.text = vend['tin']?.toString() ?? '';
                        selectedWhtType = (hasLic && vendorTinCtrl.text.trim().isNotEmpty) ? '3% WHT' : '30% WHT';
                      });
                    },
                  ),
                  if (selectedVendorRow != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEF2FF),
                        border: Border.all(color: Colors.indigo.shade300),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.storefront, color: Colors.indigo, size: 22),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Selected Vendor: ${selectedVendorRow!['name']} | TIN: ${selectedVendorRow!['tin'] ?? 'N/A'} | Email: ${selectedVendorRow!['email'] ?? '-'} | ${(selectedVendorRow!['has_license'] ?? 1) == 1 ? 'Licensed (3% WHT)' : 'Unlicensed (30% WHT)'}',
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () => setState(() {
                              selectedVendorId = null;
                              selectedVendorRow = null;
                              vendorNameCtrl.clear();
                              vendorTinCtrl.clear();
                            }),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: vendorNameCtrl,
                          decoration: const InputDecoration(labelText: 'Vendor / Supplier Name', border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: vendorTinCtrl,
                          decoration: const InputDecoration(labelText: 'Vendor TIN', border: OutlineInputBorder()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    value: selectedItemId,
                    decoration: const InputDecoration(
                      labelText: 'Select Inventory Item / Expense',
                      border: OutlineInputBorder(),
                    ),
                    items: items.map((it) {
                      return DropdownMenuItem<int>(
                        value: it['id'] as int,
                        child: Text('${it['item_name']} (Stock: ${it['quantity_on_hand']} ${it['unit']})'),
                      );
                    }).toList(),
                    onChanged: (id) {
                      final it = items.firstWhere((i) => i['id'] == id);
                      setState(() {
                        selectedItemId = id;
                        descCtrl.text = it['item_name']?.toString() ?? '';
                        unitCostCtrl.text = (it['unit_cost'] ?? 0).toString();
                        supplyCategory = it['vat_type']?.toString() ?? '15% Standard';
                        if ((it['inventory_account_id']?.toString() ?? '').isNotEmpty) {
                          expOrInvAccId = it['inventory_account_id'].toString();
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: descCtrl,
                    decoration: const InputDecoration(labelText: 'Purchase / Expense Description', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: qtyCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(labelText: 'Quantity', border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: unitCostCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(labelText: 'Unit Cost (ETB)', border: OutlineInputBorder()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: supplyCategory,
                          decoration: const InputDecoration(labelText: 'Input VAT Type', border: OutlineInputBorder()),
                                                   items: const [
                            DropdownMenuItem<String>(value: '15% Standard', child: Text('15% Standard VAT')),
                            DropdownMenuItem<String>(value: '0% Zero-Rated', child: Text('0% Zero-Rated')),
                            DropdownMenuItem<String>(value: 'Exempt', child: Text('VAT Exempt')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => supplyCategory = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: selectedWhtType,
                          decoration: const InputDecoration(labelText: 'WHT Rate Type', border: OutlineInputBorder()),
                          items: const [
                            DropdownMenuItem<String>(value: '3% WHT', child: Text('3% WHT (Licensed & TIN)')),
                            DropdownMenuItem<String>(value: '30% WHT', child: Text('30% WHT (No License/TIN)')),
                            DropdownMenuItem<String>(value: '2% WHT', child: Text('2% WHT')),
                            DropdownMenuItem<String>(value: 'No WHT (0%)', child: Text('No WHT (0%)')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => selectedWhtType = v);
                          },
                        ),
                      ),
                    ],
                  ),
                                    if (!isOrderMode) ...[
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: paymentMethod,
                      decoration: const InputDecoration(labelText: 'Payment Terms', border: OutlineInputBorder()),
                      items: const [
                        DropdownMenuItem<String>(value: 'Cash', child: Text('Cash / Bank (On Cash Purchase)')),
                        DropdownMenuItem<String>(value: 'Credit', child: Text('Credit (Accounts Payable)')),
                        DropdownMenuItem<String>(value: 'Partial', child: Text('Partial Payment')),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setState(() {
                            paymentMethod = v;
                            if (v == 'Cash') paidCtrl.text = _netPayable.toStringAsFixed(2);
                            if (v == 'Credit') paidCtrl.text = '0.00';
                          });
                        }
                      },
                    ),
                    if (paymentMethod == 'Partial') ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: paidCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Amount Paid Now (ETB)', border: OutlineInputBorder()),
                      ),
                    ],
                    const SizedBox(height: 12),
                    const Text(
                      'General Ledger Account ID Mapping',
                      style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D)),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: _buildAccDropdown('Inventory / Expense (Dr)', expOrInvAccId, (v) => setState(() => expOrInvAccId = v))),
                        const SizedBox(width: 8),
                        Expanded(child: _buildAccDropdown('Input VAT Account (Dr)', inputVatAccId, (v) => setState(() => inputVatAccId = v))),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: _buildAccDropdown('Cash/Bank Account (Cr)', cashAccId, (v) => setState(() => cashAccId = v))),
                        const SizedBox(width: 8),
                        Expanded(child: _buildAccDropdown('Accounts Payable (Cr)', apAccId, (v) => setState(() => apAccId = v))),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _buildAccDropdown('WHT Payable Account (Cr)', whtPayAccId, (v) => setState(() => whtPayAccId = v)),
                    const SizedBox(height: 10),
                    const Text(
                      'Additional Journal Line (Extra 1 Debit & 1 Credit)',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF17365D)),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(flex: 2, child: _buildAccDropdown('Extra Debit Account', extraDrAccId, (v) => setState(() => extraDrAccId = v))),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: extraDrAmtCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(labelText: 'Extra Dr Amt', border: OutlineInputBorder()),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(flex: 2, child: _buildAccDropdown('Extra Credit Account', extraCrAccId, (v) => setState(() => extraCrAccId = v))),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: extraCrAmtCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(labelText: 'Extra Cr Amt', border: OutlineInputBorder()),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        _summaryLine('Taxable / Base Cost:', _baseAmount),
                        _summaryLine('Input VAT (15%):', _inputVat),
                        _summaryLine('Less: WHT Deducted (${_whtRate.toStringAsFixed(0)}%):', -_whtAmount),
                        const Divider(),
                        _summaryLine(isOrderMode ? 'Total Purchase Order:' : 'Net Payable to Vendor:', _netPayable, isBold: true),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF17365D),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: isSaving ? null : () => _savePurchaseDocument(isOrderMode: isOrderMode),
                      icon: const Icon(Icons.save),
                      label: Text(
                        isSaving
                            ? 'Saving...'
                            : (isOrderMode ? 'SAVE PURCHASE ORDER' : 'POST PURCHASE BILL & GENERATE QR'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            isOrderMode ? 'Saved Purchase Orders' : 'Recent Purchase Bills (Print / PDF & Export)',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 8),
          ...activeList.map((doc) {
            final net = (doc['net_amount'] as num?)?.toDouble() ?? 0.0;
            final due = (doc['balance_due'] as num?)?.toDouble() ?? 0.0;
            return Card(
              child: ListTile(
                title: Text(
                  '${doc['reference_no']} | FS: ${doc['fs_no'] ?? '-'} — ${doc['party_name']}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text('Date: ${doc['doc_date']} | Net: ${fmt.format(net)} ETB | Due: ${fmt.format(due)} ETB'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Print / PDF',
                      icon: const Icon(Icons.print, color: Color(0xFF17365D)),
                      onPressed: () => _printVoucherWithQr(doc, isExport: false),
                    ),
                    IconButton(
                      tooltip: 'Export PDF',
                      icon: const Icon(Icons.ios_share, color: Colors.teal),
                      onPressed: () => _printVoucherWithQr(doc, isExport: true),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildAccDropdown(String label, String? currentVal, ValueChanged<String?> onChanged) {
    return DropdownButtonFormField<String>(
      value: accounts.any((a) => a['account_id'].toString() == currentVal) ? currentVal : null,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
      items: accounts.map((a) {
        final id = a['account_id'].toString();
        final name = a['account_name'].toString();
        return DropdownMenuItem<String>(
          value: id,
          child: Text('$id - $name', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
        );
      }).toList(),
      onChanged: onChanged,
    );
  }

  Widget _summaryLine(String label, double val, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
          Text('${fmt.format(val)} ETB', style: TextStyle(fontWeight: isBold ? FontWeight.bold : FontWeight.w600)),
        ],
      ),
    );
  }

  Future<void> _savePurchaseDocument({required bool isOrderMode}) async {
    if (vendorNameCtrl.text.trim().isEmpty || _baseAmount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter Vendor Name and valid Quantity/Cost.')),
      );
      return;
    }

    setState(() => isSaving = true);
    try {
      final paidNow = isOrderMode
          ? 0.0
          : (paymentMethod == 'Cash'
              ? _netPayable
                            : (paymentMethod == 'Credit' ? 0.0 : (double.tryParse(paidCtrl.text) ?? 0.0)));
      final balanceDue = isOrderMode ? _netPayable : (_netPayable - paidNow).clamp(0.0, double.infinity);

      final compTin = companyProfile?['tin']?.toString() ?? '0000000000';
      final qrData =
          'BUYER_TIN:$compTin|SUPPLIER:${vendorNameCtrl.text.trim()}|SUPPLIER_TIN:${vendorTinCtrl.text.trim()}|DOC:${billNoCtrl.text.trim()}|FS:${fsNoCtrl.text.trim()}|DATE:${dateCtrl.text}|BASE:${_baseAmount.toStringAsFixed(2)}|VAT:${_inputVat.toStringAsFixed(2)}|WHT:${_whtAmount.toStringAsFixed(2)}|NET:${_netPayable.toStringAsFixed(2)}';

      await dbHelper.saveSourceDocument(
        docDate: dateCtrl.text.trim(),
        docType: isOrderMode ? 'Purchase Order' : 'Purchase Bill',
        fsNo: fsNoCtrl.text.trim(),
        referenceNo: billNoCtrl.text.trim(),
        partyName: vendorNameCtrl.text.trim(),
        partyTin: vendorTinCtrl.text.trim(),
        description: descCtrl.text.trim(),
        supplyCategory: supplyCategory,
        hasVat: supplyCategory == '15% Standard',
        baseAmount: _baseAmount,
        vatAmount: _inputVat,
        whtRate: _whtRate,
        whtAmount: _whtAmount,
        netAmount: _netPayable,
        paidAmount: paidNow,
        balanceDue: balanceDue,
        paymentMethod: paymentMethod,
        qrPayload: qrData,
      );

      if (!isOrderMode) {
        final db = await dbHelper.database;

        if (selectedItemId != null) {
          final qtyBought = double.tryParse(qtyCtrl.text) ?? 0.0;
          final cost = double.tryParse(unitCostCtrl.text) ?? 0.0;
          await db.rawUpdate(
            'UPDATE inventory SET quantity_on_hand = quantity_on_hand + ?, unit_cost = ? WHERE id = ?',
            [qtyBought, cost, selectedItemId],
          );
        }

        if (_baseAmount > 0 && (expOrInvAccId ?? '').isNotEmpty) {
          await dbHelper.postJournalLine(
            date: dateCtrl.text.trim(),
            referenceNo: billNoCtrl.text.trim(),
            fsNo: fsNoCtrl.text.trim(),
            accountId: expOrInvAccId!,
            description: 'Purchase - ${vendorNameCtrl.text.trim()}',
            debit: _baseAmount,
            sourceType: 'Purchase',
          );
        }

        if (_inputVat > 0 && (inputVatAccId ?? '').isNotEmpty) {
          await dbHelper.postJournalLine(
            date: dateCtrl.text.trim(),
            referenceNo: billNoCtrl.text.trim(),
            fsNo: fsNoCtrl.text.trim(),
            accountId: inputVatAccId!,
            description: 'Input VAT (15%) - ${billNoCtrl.text.trim()}',
            debit: _inputVat,
            sourceType: 'Purchase',
          );
        }

        if (_whtAmount > 0 && (whtPayAccId ?? '').isNotEmpty) {
          await dbHelper.postJournalLine(
            date: dateCtrl.text.trim(),
            referenceNo: billNoCtrl.text.trim(),
            fsNo: fsNoCtrl.text.trim(),
            accountId: whtPayAccId!,
            description: 'WHT (${_whtRate.toStringAsFixed(0)}%) Withheld - ${vendorNameCtrl.text.trim()}',
            credit: _whtAmount,
            sourceType: 'Purchase',
          );
        }

        if (paidNow > 0 && (cashAccId ?? '').isNotEmpty) {
          await dbHelper.postJournalLine(
            date: dateCtrl.text.trim(),
            referenceNo: billNoCtrl.text.trim(),
            fsNo: fsNoCtrl.text.trim(),
            accountId: cashAccId!,
            description: 'Payment to ${vendorNameCtrl.text.trim()}',
            credit: paidNow,
            sourceType: 'Purchase',
          );
        }

        if (balanceDue > 0 && (apAccId ?? '').isNotEmpty) {
          await dbHelper.postJournalLine(
            date: dateCtrl.text.trim(),
            referenceNo: billNoCtrl.text.trim(),
            fsNo: fsNoCtrl.text.trim(),
            accountId: apAccId!,
            description: 'Credit Purchase - ${vendorNameCtrl.text.trim()}',
            credit: balanceDue,
            sourceType: 'Purchase',
          );
        }

        final extraDr = double.tryParse(extraDrAmtCtrl.text) ?? 0.0;
        if (extraDr > 0 && (extraDrAccId ?? '').isNotEmpty) {
          await dbHelper.postJournalLine(
            date: dateCtrl.text.trim(),
            referenceNo: billNoCtrl.text.trim(),
            accountId: extraDrAccId!,
            description: 'Additional Purchase Debit - ${billNoCtrl.text.trim()}',
            debit: extraDr,
            sourceType: 'Purchase',
          );
        }

        final extraCr = double.tryParse(extraCrAmtCtrl.text) ?? 0.0;
        if (extraCr > 0 && (extraCrAccId ?? '').isNotEmpty) {
          await dbHelper.postJournalLine(
            date: dateCtrl.text.trim(),
            referenceNo: billNoCtrl.text.trim(),
            accountId: extraCrAccId!,
            description: 'Additional Purchase Credit - ${billNoCtrl.text.trim()}',
            credit: extraCr,
            sourceType: 'Purchase',
          );
        }
      }

      billNoCtrl.text = 'BILL-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
      fsNoCtrl.clear();
      descCtrl.clear();
      qtyCtrl.text = '1';
      unitCostCtrl.text = '0';
      paidCtrl.text = '0';
      extraDrAmtCtrl.text = '0';
      extraCrAmtCtrl.text = '0';
      selectedVendorId = null;
      selectedVendorRow = null;

      await _loadInitialData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(isOrderMode ? 'Purchase Order Saved!' : 'Purchase Bill Posted!')),
      );
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }
    // ===========================================================================
  // TAB 3: PAY BILLS (ACCOUNTS PAYABLE PAYMENTS)
  // ===========================================================================
  Widget _buildPayBillsTab() {
    final openBills = purchaseDocs.where((d) {
      final due = (d['balance_due'] as num?)?.toDouble() ?? 0.0;
      return due > 0.01;
    }).toList();

    if (openBills.isEmpty) {
      return const Center(child: Text('No unpaid credit purchase bills pending payment.'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: openBills.length,
      itemBuilder: (context, index) {
        final bill = openBills[index];
        final due = (bill['balance_due'] as num?)?.toDouble() ?? 0.0;
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: Colors.indigo,
              child: Icon(Icons.receipt, color: Colors.white),
            ),
            title: Text(
              '${bill['reference_no']} — ${bill['party_name']}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              'Date: ${bill['doc_date']} | TIN: ${bill['party_tin'] ?? 'N/A'} | Open Balance: ${fmt.format(due)} ETB',
            ),
            trailing: ElevatedButton.icon(
              onPressed: () => _showPayBillDialog(bill),
              icon: const Icon(Icons.payment, size: 16),
              label: const Text('Pay Bill'),
            ),
          ),
        );
      },
    );
  }

  void _showPayBillDialog(Map<String, dynamic> bill) {
    final openDue = (bill['balance_due'] as num?)?.toDouble() ?? 0.0;
    final payDateCtrl = TextEditingController(text: DateFormat('yyyy-MM-dd').format(DateTime.now()));
    final vchNoCtrl = TextEditingController(text: 'PV-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}');
    final amtCtrl = TextEditingController(text: openDue.toStringAsFixed(2));
    String? selCashAcc = cashAccId;
    String? selApAcc = apAccId;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Pay Bill — ${bill['reference_no']}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Vendor: ${bill['party_name']} (TIN: ${bill['party_tin'] ?? 'N/A'})'),
                const SizedBox(height: 10),
                TextField(
                  controller: payDateCtrl,
                  decoration: const InputDecoration(labelText: 'Payment Date (YYYY-MM-DD)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: vchNoCtrl,
                  decoration: const InputDecoration(labelText: 'Payment Voucher No.', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: amtCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Amount Paid (ETB)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                _buildAccDropdown('Pay From (Cash/Bank ID)', selCashAcc, (v) => setDialogState(() => selCashAcc = v)),
                const SizedBox(height: 8),
                _buildAccDropdown('Debit Account (AP ID)', selApAcc, (v) => setDialogState(() => selApAcc = v)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                final amt = double.tryParse(amtCtrl.text) ?? 0.0;
                if (amt <= 0 || (selCashAcc ?? '').isEmpty || (selApAcc ?? '').isEmpty) return;

                final compTin = companyProfile?['tin']?.toString() ?? '0000000000';
                final qrData =
                    'PAYMENT|BUYER_TIN:$compTin|VENDOR:${bill['party_name']}|TIN:${bill['party_tin'] ?? ''}|PV:${vchNoCtrl.text}|BILL:${bill['reference_no']}|DATE:${payDateCtrl.text}|PAID:${amt.toStringAsFixed(2)}';

                await dbHelper.recordVendorPayment(
                  docId: bill['id'] as int,
                  paymentDate: payDateCtrl.text.trim(),
                  voucherNo: vchNoCtrl.text.trim(),
                  vendorName: bill['party_name']?.toString() ?? '',
                  vendorTin: bill['party_tin']?.toString() ?? '',
                  amount: amt,
                  cashAccountId: selCashAcc!,
                  apAccountId: selApAcc!,
                  qrPayload: qrData,
                );

                if (ctx.mounted) Navigator.pop(ctx);
                await _loadInitialData();
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Vendor Payment Posted to General Ledger!')),
                );
              },
              child: const Text('Post Payment'),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // DUAL-SIGN-OFF QR CODE PDF PRINT & EXPORT (WINDOWS & ANDROID)
  // ===========================================================================
  Future<void> _printVoucherWithQr(Map<String, dynamic> doc, {required bool isExport}) async {
    final pdf = pw.Document();
    final compName = companyProfile?['name']?.toString() ?? 'COMPANY NAME';
    final compTin = companyProfile?['tin']?.toString() ?? '-';
    final compVat = companyProfile?['vat_number']?.toString() ?? '-';
    final compAddr = companyProfile?['address']?.toString() ?? '';

    final baseAmt = (doc['base_amount'] as num?)?.toDouble() ?? 0.0;
    final vatAmt = (doc['vat_amount'] as num?)?.toDouble() ?? 0.0;
    final whtRate = (doc['wht_rate'] as num?)?.toDouble() ?? 0.0;
    final whtAmt = (doc['wht_amount'] as num?)?.toDouble() ?? 0.0;
    final netAmt = (doc['net_amount'] as num?)?.toDouble() ?? 0.0;
    final paidAmt = (doc['paid_amount'] as num?)?.toDouble() ?? 0.0;
    final dueAmt = (doc['balance_due'] as num?)?.toDouble() ?? 0.0;

    final qrPayload = (doc['qr_payload']?.toString() ?? '').isNotEmpty
        ? doc['qr_payload'].toString()
        : 'TIN:$compTin|DOC:${doc['reference_no']}|FS:${doc['fs_no'] ?? ''}|DATE:${doc['doc_date']}|WHT:${whtAmt.toStringAsFixed(2)}|NET:${netAmt.toStringAsFixed(2)}';

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(compName.toUpperCase(), style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
                      pw.Text('TIN: $compTin  |  VAT Reg. No: $compVat', style: const pw.TextStyle(fontSize: 10)),
                      if (compAddr.isNotEmpty) pw.Text('Address: $compAddr', style: const pw.TextStyle(fontSize: 10)),
                      pw.SizedBox(height: 8),
                      pw.Text(
                        (doc['doc_type']?.toString() ?? 'PURCHASE VOUCHER').toUpperCase(),
                        style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                pw.BarcodeWidget(
                  barcode: pw.Barcode.qrCode(),
                  data: qrPayload,
                  width: 75,
                  height: 75,
                ),
              ],
            ),
            pw.Divider(thickness: 1.2),
            pw.SizedBox(height: 6),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('Supplier: ${doc['party_name'] ?? ''}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
                    pw.Text('Supplier TIN: ${doc['party_tin'] ?? 'N/A'}', style: const pw.TextStyle(fontSize: 10)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text('Ref No: ${doc['reference_no'] ?? ''}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
                    pw.Text('Supplier Inv/FS: ${doc['fs_no'] ?? '-'}', style: const pw.TextStyle(fontSize: 10)),
                    pw.Text('Date: ${doc['doc_date'] ?? ''}', style: const pw.TextStyle(fontSize: 10)),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 14),
            pw.TableHelper.fromTextArray(
              headers: ['Description', 'VAT Type', 'Base Cost', 'Input VAT', 'WHT (${whtRate.toStringAsFixed(0)}%)'],
              data: [
                [
                  doc['description']?.toString() ?? 'Goods / Services',
                  doc['supply_category']?.toString() ?? '15% Standard',
                  fmt.format(baseAmt),
                  fmt.format(vatAmt),
                  fmt.format(whtAmt),
                ],
                              ],
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10, color: PdfColors.white),
              headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF17365D)),
              cellStyle: const pw.TextStyle(fontSize: 10),
            ),
            pw.SizedBox(height: 12),
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.SizedBox(
                width: 220,
                child: pw.Column(
                  children: [
                    _pdfTotalRow('Gross Base Amount:', fmt.format(baseAmt)),
                    _pdfTotalRow('Input VAT (15%):', fmt.format(vatAmt)),
                    _pdfTotalRow('Less WHT (${whtRate.toStringAsFixed(0)}%):', fmt.format(whtAmt)),
                    pw.Divider(),
                    _pdfTotalRow('Net Payable:', fmt.format(netAmt), bold: true),
                    _pdfTotalRow('Amount Paid:', fmt.format(paidAmt)),
                    _pdfTotalRow('Balance Due:', fmt.format(dueAmt), bold: true),
                  ],
                ),
              ),
            ),
            pw.Spacer(),
            pw.Divider(),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('Prepared By: ______________________', style: const pw.TextStyle(fontSize: 10)),
                    pw.SizedBox(height: 4),
                    pw.Text('Signature: ________________________', style: const pw.TextStyle(fontSize: 10)),
                    pw.SizedBox(height: 4),
                    pw.Text('Date: ____________________________', style: const pw.TextStyle(fontSize: 10)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('Authorized By: ____________________', style: const pw.TextStyle(fontSize: 10)),
                    pw.SizedBox(height: 4),
                    pw.Text('Signature: ________________________', style: const pw.TextStyle(fontSize: 10)),
                    pw.SizedBox(height: 4),
                    pw.Text('Date: ____________________________', style: const pw.TextStyle(fontSize: 10)),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );

    final Uint8List bytes = await pdf.save();
    final docsDir = await getApplicationDocumentsDirectory();
    final safeRef = (doc['reference_no']?.toString() ?? 'voucher').replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final filePath = p.join(docsDir.path, '${safeRef}_${DateTime.now().millisecondsSinceEpoch}.pdf');
    final file = File(filePath);
    await file.writeAsBytes(bytes, flush: true);

    if (isExport || (!kIsWeb && Platform.isWindows)) {
      if (!kIsWeb && Platform.isWindows) {
        await Process.run('cmd', ['/c', 'start', '', filePath]);
      } else {
        await Printing.sharePdf(bytes: bytes, filename: '$safeRef.pdf');
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('PDF exported to: $filePath')),
      );
    } else {
      await Printing.layoutPdf(onLayout: (_) async => bytes);
    }
  }

  pw.Widget _pdfTotalRow(String label, String val, {bool bold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: pw.TextStyle(fontSize: 10, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
          pw.Text('$val ETB', style: pw.TextStyle(fontSize: 10, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
        ],
      ),
    );
  }
}
