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

class _PurchaseJournalRow {
  TextEditingController dateCtrl;
  String? accountId;
  String accountName;
  TextEditingController drCtrl;
  TextEditingController crCtrl;

  _PurchaseJournalRow({
    required String defaultDate,
    this.accountId,
    this.accountName = '',
    double dr = 0.0,
    double cr = 0.0,
  })  : dateCtrl = TextEditingController(text: defaultDate),
        drCtrl = TextEditingController(text: dr > 0 ? dr.toStringAsFixed(2) : ''),
        crCtrl = TextEditingController(text: cr > 0 ? cr.toStringAsFixed(2) : '');

  void dispose() {
    dateCtrl.dispose();
    drCtrl.dispose();
    crCtrl.dispose();
  }
}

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

  String supplyCategory = '15% Standard';
  String selectedWhtType = '3% WHT';
  String paymentMethod = 'Cash';

  final List<_PurchaseJournalRow> journalGrid = [];
  bool isSaving = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 2),
    );
    billNoCtrl.text = 'PV-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    journalGrid.add(_PurchaseJournalRow(defaultDate: today));
    journalGrid.add(_PurchaseJournalRow(defaultDate: today));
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
    for (final r in journalGrid) {
      r.dispose();
    }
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
      if (defWhtType != null) selectedWhtType = defWhtType;
    });

    if (journalGrid.length == 2 &&
        (journalGrid[0].accountId ?? '').isEmpty &&
        (journalGrid[1].accountId ?? '').isEmpty &&
        coa.isNotEmpty) {
      _prefillDefaultJournalLines(
        drExpAcc: defExp,
        drVatAcc: defInVat,
        crPayAcc: paymentMethod == 'Cash' ? defCash : defAp,
        crWhtAcc: defWht,
      );
    }
  }

  void _prefillDefaultJournalLines({String? drExpAcc, String? drVatAcc, String? crPayAcc, String? crWhtAcc}) {
    final today = dateCtrl.text.trim();
    String findName(String? id) {
      if (id == null || id.isEmpty) return '';
      final m = accounts.where((a) => a['account_id'].toString() == id).toList();
      return m.isNotEmpty ? m.first['account_name'].toString() : '';
    }

    setState(() {
      for (final r in journalGrid) {
        r.dispose();
      }
      journalGrid.clear();
      journalGrid.add(_PurchaseJournalRow(
        defaultDate: today,
        accountId: drExpAcc,
        accountName: findName(drExpAcc),
        dr: _baseAmount,
      ));
      if (_inputVat > 0 && (drVatAcc ?? '').isNotEmpty) {
        journalGrid.add(_PurchaseJournalRow(
          defaultDate: today,
          accountId: drVatAcc,
          accountName: findName(drVatAcc),
          dr: _inputVat,
        ));
      }
      journalGrid.add(_PurchaseJournalRow(
        defaultDate: today,
        accountId: crPayAcc,
        accountName: findName(crPayAcc),
        cr: _netPayable,
      ));
      if (_whtAmount > 0 && (crWhtAcc ?? '').isNotEmpty) {
        journalGrid.add(_PurchaseJournalRow(
          defaultDate: today,
          accountId: crWhtAcc,
          accountName: findName(crWhtAcc),
          cr: _whtAmount,
        ));
      }
    });
  }

  void _recalculateDefaultLinesIfAuto() {
    if (journalGrid.isEmpty) return;
    setState(() {
      if (journalGrid.isNotEmpty) {
        journalGrid[0].drCtrl.text = _baseAmount > 0 ? _baseAmount.toStringAsFixed(2) : '';
      }
      if (journalGrid.length >= 2) {
        journalGrid.last.crCtrl.text = _netPayable > 0 ? _netPayable.toStringAsFixed(2) : '';
      }
    });
  }

  void _addNewRowIfLast(int index) {
    if (index == journalGrid.length - 1) {
      final d = dateCtrl.text.trim();
      setState(() {
        journalGrid.add(_PurchaseJournalRow(defaultDate: d));
      });
    }
  }

  Future<void> _pickRowDate(TextEditingController ctrl) async {
    final initial = DateTime.tryParse(ctrl.text) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2050),
    );
    if (picked != null) {
      setState(() => ctrl.text = DateFormat('yyyy-MM-dd').format(picked));
    }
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

  double get _gridTotalDr => journalGrid.fold(0.0, (s, r) => s + (double.tryParse(r.drCtrl.text) ?? 0.0));
  double get _gridTotalCr => journalGrid.fold(0.0, (s, r) => s + (double.tryParse(r.crCtrl.text) ?? 0.0));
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
                    isOrderMode ? 'New Purchase Order (Vendor Order)' : 'New Purchase Bill / Receiving Inventory',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF17365D)),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: dateCtrl,
                          readOnly: true,
                          onTap: () => _pickRowDate(dateCtrl),
                          decoration: InputDecoration(
                            labelText: isOrderMode ? 'Order Date' : 'Voucher Date',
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
                            labelText: isOrderMode ? 'Purchase Order No.' : 'Purchase Voucher No.',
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
                      _recalculateDefaultLinesIfAuto();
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
                      });
                      _recalculateDefaultLinesIfAuto();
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
                          onChanged: (_) => _recalculateDefaultLinesIfAuto(),
                          decoration: const InputDecoration(labelText: 'Quantity', border: OutlineInputBorder()),
                                                  ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: unitCostCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          onChanged: (_) => _recalculateDefaultLinesIfAuto(),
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
                            if (v != null) {
                              setState(() => supplyCategory = v);
                              _recalculateDefaultLinesIfAuto();
                            }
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
                            if (v != null) {
                              setState(() => selectedWhtType = v);
                              _recalculateDefaultLinesIfAuto();
                            }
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
                  ],
                                    if (!isOrderMode) ...[
                    const SizedBox(height: 14),
                    const Text(
                      'Journal Entry (Date [Calendar], Acc ID, Account, Dr Balance, Cr Balance)',
                      style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF17365D)),
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowColor: WidgetStateProperty.all(const Color(0xFFE9EEF5)),
                        columnSpacing: 10,
                        columns: const [
                          DataColumn(label: Text('Date')),
                          DataColumn(label: Text('Acc ID')),
                          DataColumn(label: Text('Account')),
                          DataColumn(label: Text('Dr Balance'), numeric: true),
                          DataColumn(label: Text('Cr Balance'), numeric: true),
                          DataColumn(label: Text('')),
                        ],
                        rows: List.generate(journalGrid.length, (idx) {
                          final row = journalGrid[idx];
                          return DataRow(
                            cells: [
                              DataCell(
                                SizedBox(
                                  width: 124,
                                  child: TextField(
                                    controller: row.dateCtrl,
                                    readOnly: true,
                                    onTap: () => _pickRowDate(row.dateCtrl),
                                    decoration: const InputDecoration(
                                      isDense: true,
                                      border: OutlineInputBorder(),
                                      suffixIcon: Icon(Icons.calendar_month, size: 15),
                                    ),
                                  ),
                                ),
                              ),
                              DataCell(
                                SizedBox(
                                  width: 105,
                                  child: DropdownButtonFormField<String>(
                                    value: accounts.any((a) => a['account_id'].toString() == row.accountId) ? row.accountId : null,
                                    isExpanded: true,
                                    decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                                    hint: const Text('ID', style: TextStyle(fontSize: 12)),
                                    items: accounts.map((a) {
                                      final id = a['account_id'].toString();
                                      return DropdownMenuItem<String>(value: id, child: Text(id, style: const TextStyle(fontSize: 12)));
                                    }).toList(),
                                    onChanged: (val) {
                                      if (val == null) return;
                                      final matched = accounts.firstWhere((a) => a['account_id'].toString() == val);
                                      setState(() {
                                        row.accountId = val;
                                        row.accountName = matched['account_name'].toString();
                                      });
                                      _addNewRowIfLast(idx);
                                    },
                                  ),
                                ),
                              ),
                              DataCell(
                                SizedBox(
                                  width: 195,
                                  child: DropdownButtonFormField<String>(
                                    value: accounts.any((a) => a['account_id'].toString() == row.accountId) ? row.accountId : null,
                                    isExpanded: true,
                                    decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                                    hint: const Text('Account', style: TextStyle(fontSize: 12)),
                                    items: accounts.map((a) {
                                      final id = a['account_id'].toString();
                                      return DropdownMenuItem<String>(
                                        value: id,
                                        child: Text(a['account_name'].toString(), overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                                      );
                                    }).toList(),
                                    onChanged: (val) {
                                      if (val == null) return;
                                      final matched = accounts.firstWhere((a) => a['account_id'].toString() == val);
                                      setState(() {
                                        row.accountId = val;
                                        row.accountName = matched['account_name'].toString();
                                      });
                                      _addNewRowIfLast(idx);
                                    },
                                  ),
                                ),
                              ),
                              DataCell(
                                SizedBox(
                                  width: 110,
                                  child: TextField(
                                    controller: row.drCtrl,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    onChanged: (_) => setState(() {}),
                                    onSubmitted: (_) => _addNewRowIfLast(idx),
                                    decoration: const InputDecoration(isDense: true, border: OutlineInputBorder(), hintText: '0.00'),
                                  ),
                                ),
                              ),
                              DataCell(
                                SizedBox(
                                  width: 110,
                                  child: TextField(
                                    controller: row.crCtrl,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    onChanged: (_) => setState(() {}),
                                    onSubmitted: (_) => _addNewRowIfLast(idx),
                                    decoration: const InputDecoration(isDense: true, border: OutlineInputBorder(), hintText: '0.00'),
                                  ),
                                ),
                              ),
                              DataCell(
                                IconButton(
                                  icon: const Icon(Icons.remove_circle_outline, color: Colors.red, size: 18),
                                  onPressed: journalGrid.length <= 2
                                      ? null
                                      : () => setState(() {
                                            journalGrid[idx].dispose();
                                            journalGrid.removeAt(idx);
                                          }),
                                ),
                              ),
                            ],
                          );
                        }),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => _addNewRowIfLast(journalGrid.length - 1),
                          icon: const Icon(Icons.add),
                          label: const Text('Add Row (Enter)'),
                        ),
                        Text(
                          'Dr: ${fmt.format(_gridTotalDr)} | Cr: ${fmt.format(_gridTotalCr)} | Diff: ${fmt.format((_gridTotalDr - _gridTotalCr).abs())}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: (_gridTotalDr - _gridTotalCr).abs() < 0.01 ? Colors.green.shade800 : Colors.red.shade800,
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
                        _summaryLine('Less: WHT (${_whtRate.toStringAsFixed(0)}%):', -_whtAmount),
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
                            : (isOrderMode ? 'SAVE PURCHASE ORDER' : 'POST TO GL LEDGER & PRINT VOUCHER'),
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

    if (!isOrderMode && (_gridTotalDr <= 0 || (_gridTotalDr - _gridTotalCr).abs() >= 0.01)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Journal Entry Dr Balance and Cr Balance must be equal before posting to GL.')),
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

      final savedDocMap = {
        'doc_date': dateCtrl.text.trim(),
        'doc_type': isOrderMode ? 'Purchase Order' : 'Purchase Voucher',
        'fs_no': fsNoCtrl.text.trim(),
        'reference_no': billNoCtrl.text.trim(),
        'party_name': vendorNameCtrl.text.trim(),
        'party_tin': vendorTinCtrl.text.trim(),
        'description': descCtrl.text.trim(),
        'supply_category': supplyCategory,
        'base_amount': _baseAmount,
        'vat_amount': _inputVat,
        'wht_rate': _whtRate,
        'wht_amount': _whtAmount,
        'net_amount': _netPayable,
        'paid_amount': paidNow,
        'balance_due': balanceDue,
        'qr_payload': qrData,
      };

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

        for (final row in journalGrid) {
          final dr = double.tryParse(row.drCtrl.text) ?? 0.0;
          final cr = double.tryParse(row.crCtrl.text) ?? 0.0;
          if ((row.accountId ?? '').isEmpty || (dr <= 0 && cr <= 0)) continue;
          await dbHelper.postJournalLine(
            date: row.dateCtrl.text.trim(),
            referenceNo: billNoCtrl.text.trim(),
            fsNo: fsNoCtrl.text.trim(),
            accountId: row.accountId!,
            accountName: row.accountName,
            description: 'Purchase Voucher - ${vendorNameCtrl.text.trim()}',
            debit: dr,
            credit: cr,
            sourceType: 'Purchase',
          );
        }
      }

      await _printVoucherWithQr(savedDocMap, isExport: false);

      billNoCtrl.text = 'PV-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
      fsNoCtrl.clear();
      descCtrl.clear();
      qtyCtrl.text = '1';
      unitCostCtrl.text = '0';
      paidCtrl.text = '0';
      selectedVendorId = null;
      selectedVendorRow = null;

      await _loadInitialData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(isOrderMode ? 'Purchase Order Saved!' : 'Purchase Voucher Posted to GL!')),
      );
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }
    // ===========================================================================
  // TAB 3: PAY BILLS (CASH PAYMENT VOUCHER + 5-COLUMN JOURNAL GRID)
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

  Future<void> _showPayBillDialog(Map<String, dynamic> bill) async {
    final openDue = (bill['balance_due'] as num?)?.toDouble() ?? 0.0;
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final payDateCtrl = TextEditingController(text: today);
    final vchNoCtrl = TextEditingController(text: 'CPV-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}');
    final amtCtrl = TextEditingController(text: openDue.toStringAsFixed(2));

    final defAp = await dbHelper.getAppSetting('def_vend_ap_acc');
    final defCash = await dbHelper.getAppSetting('def_vend_cash_acc');

    String findName(String? id) {
      if (id == null || id.isEmpty) return '';
      final m = accounts.where((a) => a['account_id'].toString() == id).toList();
      return m.isNotEmpty ? m.first['account_name'].toString() : '';
    }

    final List<_PurchaseJournalRow> payLines = [
      _PurchaseJournalRow(defaultDate: today, accountId: defAp, accountName: findName(defAp), dr: openDue),
      _PurchaseJournalRow(defaultDate: today, accountId: defCash, accountName: findName(defCash), cr: openDue),
    ];

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final totDr = payLines.fold(0.0, (s, r) => s + (double.tryParse(r.drCtrl.text) ?? 0.0));
          final totCr = payLines.fold(0.0, (s, r) => s + (double.tryParse(r.crCtrl.text) ?? 0.0));
          final balanced = totDr > 0 && (totDr - totCr).abs() < 0.01;

          return AlertDialog(
            title: Text('Cash Payment Voucher — ${bill['reference_no']}'),
            content: SizedBox(
              width: 680,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Vendor: ${bill['party_name']} (TIN: ${bill['party_tin'] ?? 'N/A'})'),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: payDateCtrl,
                            readOnly: true,
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: ctx,
                                initialDate: DateTime.tryParse(payDateCtrl.text) ?? DateTime.now(),
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2050),
                              );
                              if (picked != null) {
                                setDialogState(() => payDateCtrl.text = DateFormat('yyyy-MM-dd').format(picked));
                              }
                            },
                            decoration: const InputDecoration(
                              labelText: 'Payment Date',
                              border: OutlineInputBorder(),
                              suffixIcon: Icon(Icons.calendar_month),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: vchNoCtrl,
                            decoration: const InputDecoration(labelText: 'Cash Payment Voucher No.', border: OutlineInputBorder()),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: amtCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            onChanged: (val) {
                              final v = double.tryParse(val) ?? 0.0;
                              setDialogState(() {
                                if (payLines.isNotEmpty) payLines[0].drCtrl.text = v > 0 ? v.toStringAsFixed(2) : '';
                                if (payLines.length >= 2) payLines[1].crCtrl.text = v > 0 ? v.toStringAsFixed(2) : '';
                              });
                            },
                            decoration: const InputDecoration(labelText: 'Amount Paid (ETB)', border: OutlineInputBorder()),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowColor: WidgetStateProperty.all(const Color(0xFFE9EEF5)),
                        columnSpacing: 8,
                        columns: const [
                          DataColumn(label: Text('Date')),
                          DataColumn(label: Text('Acc ID')),
                          DataColumn(label: Text('Account')),
                          DataColumn(label: Text('Dr Balance'), numeric: true),
                          DataColumn(label: Text('Cr Balance'), numeric: true),
                        ],
                        rows: List.generate(payLines.length, (i) {
                          final r = payLines[i];
                          return DataRow(
                            cells: [
                              DataCell(
                                SizedBox(
                                  width: 115,
                                  child: TextField(
                                    controller: r.dateCtrl,
                                    readOnly: true,
                                    onTap: () async {
                                      final pDate = await showDatePicker(
                                        context: ctx,
                                        initialDate: DateTime.tryParse(r.dateCtrl.text) ?? DateTime.now(),
                                        firstDate: DateTime(2000),
                                        lastDate: DateTime(2050),
                                      );
                                      if (pDate != null) setDialogState(() => r.dateCtrl.text = DateFormat('yyyy-MM-dd').format(pDate));
                                    },
                                    decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                                  ),
                                ),
                              ),
                              DataCell(
                                SizedBox(
                                  width: 95,
                                  child: DropdownButtonFormField<String>(
                                    value: accounts.any((a) => a['account_id'].toString() == r.accountId) ? r.accountId : null,
                                    isExpanded: true,
                                    decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                                    items: accounts.map((a) {
                                      final id = a['account_id'].toString();
                                      return DropdownMenuItem<String>(value: id, child: Text(id, style: const TextStyle(fontSize: 12)));
                                    }).toList(),
                                    onChanged: (val) {
                                      if (val == null) return;
                                      final m = accounts.firstWhere((a) => a['account_id'].toString() == val);
                                      setDialogState(() {
                                        r.accountId = val;
                                        r.accountName = m['account_name'].toString();
                                        if (i == payLines.length - 1) payLines.add(_PurchaseJournalRow(defaultDate: payDateCtrl.text));
                                      });
                                    },
                                  ),
                                ),
                              ),
                              DataCell(
                                                                SizedBox(
                                  width: 170,
                                  child: DropdownButtonFormField<String>(
                                    value: accounts.any((a) => a['account_id'].toString() == r.accountId) ? r.accountId : null,
                                    isExpanded: true,
                                    decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                                    items: accounts.map((a) {
                                      final id = a['account_id'].toString();
                                      return DropdownMenuItem<String>(
                                        value: id,
                                        child: Text(a['account_name'].toString(), overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                                      );
                                    }).toList(),
                                    onChanged: (val) {
                                      if (val == null) return;
                                      final m = accounts.firstWhere((a) => a['account_id'].toString() == val);
                                      setDialogState(() {
                                        r.accountId = val;
                                        r.accountName = m['account_name'].toString();
                                        if (i == payLines.length - 1) payLines.add(_PurchaseJournalRow(defaultDate: payDateCtrl.text));
                                      });
                                    },
                                  ),
                                ),
                              ),
                              DataCell(
                                SizedBox(
                                  width: 95,
                                  child: TextField(
                                    controller: r.drCtrl,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    onChanged: (_) => setDialogState(() {}),
                                    onSubmitted: (_) => setDialogState(() {
                                      if (i == payLines.length - 1) payLines.add(_PurchaseJournalRow(defaultDate: payDateCtrl.text));
                                    }),
                                    decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                                  ),
                                ),
                              ),
                              DataCell(
                                SizedBox(
                                  width: 95,
                                  child: TextField(
                                    controller: r.crCtrl,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    onChanged: (_) => setDialogState(() {}),
                                    onSubmitted: (_) => setDialogState(() {
                                      if (i == payLines.length - 1) payLines.add(_PurchaseJournalRow(defaultDate: payDateCtrl.text));
                                    }),
                                    decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                                  ),
                                ),
                              ),
                            ],
                          );
                        }),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Total Dr: ${fmt.format(totDr)} | Total Cr: ${fmt.format(totCr)}',
                      textAlign: TextAlign.right,
                      style: TextStyle(fontWeight: FontWeight.bold, color: balanced ? Colors.green.shade800 : Colors.red.shade800),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: !balanced
                    ? null
                    : () async {
                        final amt = double.tryParse(amtCtrl.text) ?? 0.0;
                        if (amt <= 0) return;

                        final db = await dbHelper.database;
                        final newPaid = ((bill['paid_amount'] as num?)?.toDouble() ?? 0.0) + amt;
                        final newDue = (((bill['balance_due'] as num?)?.toDouble() ?? 0.0) - amt).clamp(0.0, double.infinity);
                        await db.update('source_documents', {'paid_amount': newPaid, 'balance_due': newDue}, where: 'id = ?', whereArgs: [bill['id']]);

                        final compTin = companyProfile?['tin']?.toString() ?? '0000000000';
                        final qrData =
                            'CASH_PAYMENT_VOUCHER|BUYER_TIN:$compTin|VENDOR:${bill['party_name']}|TIN:${bill['party_tin'] ?? ''}|CPV:${vchNoCtrl.text}|BILL:${bill['reference_no']}|DATE:${payDateCtrl.text}|PAID:${amt.toStringAsFixed(2)}';

                        final paymentDoc = {
                          'doc_date': payDateCtrl.text.trim(),
                          'doc_type': 'Cash Payment Voucher',
                          'fs_no': bill['fs_no']?.toString() ?? '',
                          'reference_no': vchNoCtrl.text.trim(),
                          'party_name': bill['party_name']?.toString() ?? '',
                          'party_tin': bill['party_tin']?.toString() ?? '',
                          'description': 'Cash Payment for Bill ${bill['reference_no']}',
                          'supply_category': 'Payment',
                          'base_amount': amt,
                          'vat_amount': 0.0,
                          'wht_rate': 0.0,
                          'wht_amount': 0.0,
                          'net_amount': amt,
                          'paid_amount': amt,
                          'balance_due': newDue,
                          'qr_payload': qrData,
                        };

                        await dbHelper.saveSourceDocument(
                          docDate: payDateCtrl.text.trim(),
                          docType: 'Cash Payment Voucher',
                          referenceNo: vchNoCtrl.text.trim(),
                          fsNo: bill['fs_no']?.toString() ?? '',
                          partyName: bill['party_name']?.toString() ?? '',
                          partyTin: bill['party_tin']?.toString() ?? '',
                          description: 'Cash Payment for Bill ${bill['reference_no']}',
                          netAmount: amt,
                          paidAmount: amt,
                          balanceDue: newDue,
                          paymentMethod: 'Cash/Bank',
                          qrPayload: qrData,
                        );

                        for (final line in payLines) {
                          final dr = double.tryParse(line.drCtrl.text) ?? 0.0;
                          final cr = double.tryParse(line.crCtrl.text) ?? 0.0;
                          if ((line.accountId ?? '').isEmpty || (dr <= 0 && cr <= 0)) continue;
                          await dbHelper.postJournalLine(
                            date: line.dateCtrl.text.trim(),
                            referenceNo: vchNoCtrl.text.trim(),
                            accountId: line.accountId!,
                            accountName: line.accountName,
                            description: 'Cash Payment Voucher - ${bill['party_name']}',
                            debit: dr,
                            credit: cr,
                            sourceType: 'Payment',
                          );
                        }

                        if (ctx.mounted) Navigator.pop(ctx);
                        await _printVoucherWithQr(paymentDoc, isExport: false);
                        await _loadInitialData();
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Cash Payment Voucher Posted to GL & Printed!')),
                        );
                      },
                child: const Text('Post to GL & Print Voucher'),
              ),
            ],
          );
        },
      ),
    );
  }

  // ===========================================================================
  // DUAL-SIGN-OFF QR CODE PDF PRINT & EXPORT (PURCHASE / PAYMENT VOUCHER)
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
