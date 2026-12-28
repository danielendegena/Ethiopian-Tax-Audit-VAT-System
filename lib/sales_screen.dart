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

class _SalesJournalRow {
  TextEditingController dateCtrl;
  String? accountId;
  String accountName;
  TextEditingController drCtrl;
  TextEditingController crCtrl;

  _SalesJournalRow({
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

class SalesScreen extends StatefulWidget {
  final int initialTabIndex;
  const SalesScreen({super.key, this.initialTabIndex = 0});

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final DatabaseHelper dbHelper = DatabaseHelper.instance;
  final NumberFormat fmt = NumberFormat('#,##0.00');

  List<Map<String, dynamic>> customers = [];
  List<Map<String, dynamic>> items = [];
  List<Map<String, dynamic>> accounts = [];
  List<Map<String, dynamic>> salesDocs = [];
  List<Map<String, dynamic>> salesOrders = [];
  Map<String, dynamic>? companyProfile;
  Map<String, dynamic>? selectedCustomerRow;

  int? selectedCustomerId;
  int? selectedItemId;

  final dateCtrl = TextEditingController(text: DateFormat('yyyy-MM-dd').format(DateTime.now()));
  final invNoCtrl = TextEditingController();
  final fsNoCtrl = TextEditingController();
  final custNameCtrl = TextEditingController();
  final custTinCtrl = TextEditingController();
  final descCtrl = TextEditingController();
  final qtyCtrl = TextEditingController(text: '1');
  final unitPriceCtrl = TextEditingController(text: '0');
  final paidCtrl = TextEditingController(text: '0');

  String supplyCategory = '15% Standard';
  String selectedWhtType = 'No WHT (0%)';
  String paymentMethod = 'Cash';

  final List<_SalesJournalRow> journalGrid = [];
  bool isSaving = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 2),
    );
    invNoCtrl.text = 'INV-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    journalGrid.add(_SalesJournalRow(defaultDate: today));
    journalGrid.add(_SalesJournalRow(defaultDate: today));
    _loadInitialData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    dateCtrl.dispose();
    invNoCtrl.dispose();
    fsNoCtrl.dispose();
    custNameCtrl.dispose();
    custTinCtrl.dispose();
    descCtrl.dispose();
    qtyCtrl.dispose();
    unitPriceCtrl.dispose();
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
    final custs = await db.query('parties', where: "company_id = ? AND type = 'Customer'", whereArgs: [compId], orderBy: 'name ASC');
    final invItems = await db.query('inventory', where: 'company_id = ?', whereArgs: [compId], orderBy: 'item_name ASC');
    final coa = await dbHelper.getChartOfAccounts();
    final docs = await dbHelper.getSourceDocuments(docType: 'Sales Invoice');
    final orders = await dbHelper.getSourceDocuments(docType: 'Sales Order');

    final defSales = await dbHelper.getAppSetting('def_cust_sales_acc');
    final defAr = await dbHelper.getAppSetting('def_cust_ar_acc');
    final defCash = await dbHelper.getAppSetting('def_cust_cash_acc');
    final defVat = await dbHelper.getAppSetting('def_cust_vat_acc');
    final defVatType = await dbHelper.getAppSetting('def_cust_vat_type');
    final defTerms = await dbHelper.getAppSetting('def_cust_terms');

    if (!mounted) return;
    setState(() {
      companyProfile = comp;
      customers = custs;
      items = invItems;
      accounts = coa;
      salesDocs = docs;
      salesOrders = orders;
      if (defVatType != null) supplyCategory = defVatType;
      if (defTerms != null) paymentMethod = defTerms;
    });

    if (journalGrid.length == 2 &&
        (journalGrid[0].accountId ?? '').isEmpty &&
        (journalGrid[1].accountId ?? '').isEmpty &&
        coa.isNotEmpty) {
      _prefillDefaultJournalLines(
        drAcc: paymentMethod == 'Cash' ? defCash : defAr,
        crSalesAcc: defSales,
        crVatAcc: defVat,
      );
    }
  }

  void _prefillDefaultJournalLines({String? drAcc, String? crSalesAcc, String? crVatAcc}) {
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
      journalGrid.add(_SalesJournalRow(
        defaultDate: today,
        accountId: drAcc,
        accountName: findName(drAcc),
        dr: _netTotal,
      ));
      journalGrid.add(_SalesJournalRow(
        defaultDate: today,
        accountId: crSalesAcc,
        accountName: findName(crSalesAcc),
        cr: _baseAmount,
      ));
      if (_vatAmount > 0 && (crVatAcc ?? '').isNotEmpty) {
        journalGrid.add(_SalesJournalRow(
          defaultDate: today,
          accountId: crVatAcc,
          accountName: findName(crVatAcc),
          cr: _vatAmount,
        ));
      }
    });
  }

  void _recalculateDefaultLinesIfAuto() {
    if (journalGrid.isEmpty) return;
    setState(() {
      if (journalGrid.isNotEmpty && (double.tryParse(journalGrid[0].drCtrl.text) ?? 0.0) >= 0) {
        journalGrid[0].drCtrl.text = _netTotal > 0 ? _netTotal.toStringAsFixed(2) : '';
      }
      if (journalGrid.length >= 2) {
        journalGrid[1].crCtrl.text = _baseAmount > 0 ? _baseAmount.toStringAsFixed(2) : '';
      }
      if (journalGrid.length >= 3 && _vatAmount > 0) {
        journalGrid[2].crCtrl.text = _vatAmount.toStringAsFixed(2);
      }
    });
  }

  void _addNewRowIfLast(int index) {
    if (index == journalGrid.length - 1) {
      final d = dateCtrl.text.trim();
      setState(() {
        journalGrid.add(_SalesJournalRow(defaultDate: d));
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
    final price = double.tryParse(unitPriceCtrl.text) ?? 0.0;
    return q * price;
  }

  double get _vatAmount => supplyCategory == '15% Standard' ? _baseAmount * 0.15 : 0.0;

  double get _whtRate {
    if (selectedWhtType == '3% WHT') return 3.0;
    if (selectedWhtType == '2% WHT') return 2.0;
    if (selectedWhtType == '30% WHT') return 30.0;
    return 0.0;
  }

  double get _whtAmount => _baseAmount * (_whtRate / 100.0);

  double get _netTotal => (_baseAmount + _vatAmount) - _whtAmount;

  double get _computedCogs {
    if (selectedItemId == null) return 0.0;
    final match = items.where((i) => i['id'] == selectedItemId).toList();
    if (match.isEmpty) return 0.0;
    final unitCost = (match.first['unit_cost'] as num?)?.toDouble() ?? 0.0;
    final qtySold = double.tryParse(qtyCtrl.text) ?? 0.0;
    return unitCost * qtySold;
  }

  double get _gridTotalDr => journalGrid.fold(0.0, (s, r) => s + (double.tryParse(r.drCtrl.text) ?? 0.0));
  double get _gridTotalCr => journalGrid.fold(0.0, (s, r) => s + (double.tryParse(r.crCtrl.text) ?? 0.0));
    @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sales Invoices, Orders & Receipts'),
        actions: [
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            onPressed: salesDocs.isEmpty ? null : () => _printDocumentWithQr(salesDocs.first, isExport: false),
            icon: const Icon(Icons.print, size: 18),
            label: const Text('Print / PDF'),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.amber),
            onPressed: salesDocs.isEmpty ? null : () => _printDocumentWithQr(salesDocs.first, isExport: true),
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
            Tab(icon: Icon(Icons.receipt_long), text: 'Sales Invoices'),
            Tab(icon: Icon(Icons.assignment), text: 'Sales Orders'),
            Tab(icon: Icon(Icons.payments), text: 'Receive Money'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildSalesInvoiceTab(isOrderMode: false),
          _buildSalesInvoiceTab(isOrderMode: true),
          _buildReceiveMoneyTab(),
        ],
      ),
    );
  }

  Widget _buildSalesInvoiceTab({required bool isOrderMode}) {
    final activeList = isOrderMode ? salesOrders : salesDocs;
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
                    isOrderMode ? 'New Sales Order (Customer Order)' : 'New Sales Invoice',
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
                            labelText: isOrderMode ? 'Order Date' : 'Invoice Date',
                            border: const OutlineInputBorder(),
                            suffixIcon: const Icon(Icons.calendar_month),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: invNoCtrl,
                          decoration: InputDecoration(
                            labelText: isOrderMode ? 'Sales Order No.' : 'Invoice / Ref No.',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: fsNoCtrl,
                          decoration: const InputDecoration(
                            labelText: 'EFD / FS No.',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    value: selectedCustomerId,
                    decoration: const InputDecoration(
                      labelText: 'Select Customer',
                      border: OutlineInputBorder(),
                    ),
                    items: customers.map((c) {
                      return DropdownMenuItem<int>(
                        value: c['id'] as int,
                        child: Text('${c['name']} (TIN: ${c['tin'] ?? 'N/A'})'),
                      );
                    }).toList(),
                    onChanged: (id) {
                      final cust = customers.firstWhere((c) => c['id'] == id);
                      setState(() {
                        selectedCustomerId = id;
                        selectedCustomerRow = cust;
                        custNameCtrl.text = cust['name']?.toString() ?? '';
                        custTinCtrl.text = cust['tin']?.toString() ?? '';
                      });
                    },
                  ),
                  if (selectedCustomerRow != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE6F4EA),
                        border: Border.all(color: Colors.teal.shade300),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.person_pin, color: Colors.teal, size: 22),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Selected Customer: ${selectedCustomerRow!['name']} | TIN: ${selectedCustomerRow!['tin'] ?? 'N/A'} | Phone: ${selectedCustomerRow!['phone'] ?? 'N/A'} | Email: ${selectedCustomerRow!['email'] ?? '-'}',
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () => setState(() {
                              selectedCustomerId = null;
                              selectedCustomerRow = null;
                              custNameCtrl.clear();
                              custTinCtrl.clear();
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
                          controller: custNameCtrl,
                          decoration: const InputDecoration(labelText: 'Customer Name', border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: custTinCtrl,
                          decoration: const InputDecoration(labelText: 'Customer TIN', border: OutlineInputBorder()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    value: selectedItemId,
                    decoration: const InputDecoration(
                      labelText: 'Select Inventory Item / Service',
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
                        unitPriceCtrl.text = (it['selling_price'] ?? 0).toString();
                        supplyCategory = it['vat_type']?.toString() ?? '15% Standard';
                      });
                      _recalculateDefaultLinesIfAuto();
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: descCtrl,
                    decoration: const InputDecoration(labelText: 'Item / Service Description', border: OutlineInputBorder()),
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
                          controller: unitPriceCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          onChanged: (_) => _recalculateDefaultLinesIfAuto(),
                                                    decoration: const InputDecoration(labelText: 'Unit Price (ETB)', border: OutlineInputBorder()),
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
                          decoration: const InputDecoration(labelText: 'VAT Rate Type', border: OutlineInputBorder()),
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
                            DropdownMenuItem<String>(value: 'No WHT (0%)', child: Text('No WHT (0%)')),
                            DropdownMenuItem<String>(value: '3% WHT', child: Text('3% WHT (Licensed & TIN)')),
                            DropdownMenuItem<String>(value: '2% WHT', child: Text('2% WHT')),
                            DropdownMenuItem<String>(value: '30% WHT', child: Text('30% WHT (No License/TIN)')),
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
                        DropdownMenuItem<String>(value: 'Cash', child: Text('Cash / Bank (On Cash Sale)')),
                        DropdownMenuItem<String>(value: 'Credit', child: Text('Credit (Accounts Receivable)')),
                        DropdownMenuItem<String>(value: 'Partial', child: Text('Partial Payment')),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setState(() {
                            paymentMethod = v;
                            if (v == 'Cash') paidCtrl.text = _netTotal.toStringAsFixed(2);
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
                        _summaryLine('Taxable / Base Amount:', _baseAmount),
                        _summaryLine('Output VAT (15%):', _vatAmount),
                        _summaryLine('Less: WHT (${_whtRate.toStringAsFixed(0)}%):', -_whtAmount),
                        if (_computedCogs > 0) _summaryLine('Auto COGS (Unit Cost × Sold Qty):', _computedCogs),
                        const Divider(),
                        _summaryLine(isOrderMode ? 'Total Sales Order:' : 'Net Invoice Receivable:', _netTotal, isBold: true),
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
                      onPressed: isSaving ? null : () => _saveSalesDocument(isOrderMode: isOrderMode),
                      icon: const Icon(Icons.save),
                      label: Text(
                        isSaving
                            ? 'Saving...'
                            : (isOrderMode ? 'SAVE SALES ORDER' : 'POST TO GL LEDGER & PRINT INVOICE'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            isOrderMode ? 'Saved Sales Orders' : 'Recent Sales Invoices (Print / PDF & Export)',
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
                      onPressed: () => _printDocumentWithQr(doc, isExport: false),
                    ),
                    IconButton(
                      tooltip: 'Export PDF',
                      icon: const Icon(Icons.ios_share, color: Colors.teal),
                      onPressed: () => _printDocumentWithQr(doc, isExport: true),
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

  Future<void> _saveSalesDocument({required bool isOrderMode}) async {
    if (custNameCtrl.text.trim().isEmpty || _baseAmount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter Customer Name and valid Quantity/Price.')),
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
              ? _netTotal
              : (paymentMethod == 'Credit' ? 0.0 : (double.tryParse(paidCtrl.text) ?? 0.0)));
      final balanceDue = isOrderMode ? _netTotal : (_netTotal - paidNow).clamp(0.0, double.infinity);

      final compTin = companyProfile?['tin']?.toString() ?? '0000000000';
      final qrData =
          'SELLER_TIN:$compTin|BUYER:${custNameCtrl.text.trim()}|BUYER_TIN:${custTinCtrl.text.trim()}|DOC:${invNoCtrl.text.trim()}|FS:${fsNoCtrl.text.trim()}|DATE:${dateCtrl.text}|BASE:${_baseAmount.toStringAsFixed(2)}|VAT:${_vatAmount.toStringAsFixed(2)}|WHT:${_whtAmount.toStringAsFixed(2)}|TOTAL:${_netTotal.toStringAsFixed(2)}';

      final savedDocMap = {
        'doc_date': dateCtrl.text.trim(),
        'doc_type': isOrderMode ? 'Sales Order' : 'Sales Invoice',
        'fs_no': fsNoCtrl.text.trim(),
        'reference_no': invNoCtrl.text.trim(),
        'party_name': custNameCtrl.text.trim(),
        'party_tin': custTinCtrl.text.trim(),
        'description': descCtrl.text.trim(),
        'supply_category': supplyCategory,
        'base_amount': _baseAmount,
        'vat_amount': _vatAmount,
        'wht_rate': _whtRate,
        'wht_amount': _whtAmount,
        'net_amount': _netTotal,
        'paid_amount': paidNow,
        'balance_due': balanceDue,
        'qr_payload': qrData,
      };

      await dbHelper.saveSourceDocument(
        docDate: dateCtrl.text.trim(),
        docType: isOrderMode ? 'Sales Order' : 'Sales Invoice',
        fsNo: fsNoCtrl.text.trim(),
        referenceNo: invNoCtrl.text.trim(),
        partyName: custNameCtrl.text.trim(),
        partyTin: custTinCtrl.text.trim(),
        description: descCtrl.text.trim(),
        supplyCategory: supplyCategory,
        hasVat: supplyCategory == '15% Standard',
        baseAmount: _baseAmount,
        vatAmount: _vatAmount,
        whtRate: _whtRate,
        whtAmount: _whtAmount,
        netAmount: _netTotal,
        paidAmount: paidNow,
        balanceDue: balanceDue,
        paymentMethod: paymentMethod,
        qrPayload: qrData,
      );

      if (!isOrderMode) {
        final db = await dbHelper.database;
        final cogsVal = _computedCogs;

        if (selectedItemId != null) {
          final qtySold = double.tryParse(qtyCtrl.text) ?? 0.0;
          await db.rawUpdate(
            'UPDATE inventory SET quantity_on_hand = quantity_on_hand - ? WHERE id = ?',
            [qtySold, selectedItemId],
          );
          final matchedItem = items.firstWhere((i) => i['id'] == selectedItemId);
          final cogsAcc = matchedItem['cogs_account_id']?.toString() ?? '5000';
          final invAcc = matchedItem['inventory_account_id']?.toString() ?? '1103';
          if (cogsVal > 0 && cogsAcc.isNotEmpty && invAcc.isNotEmpty) {
            await dbHelper.postJournalLine(
              date: dateCtrl.text.trim(),
              referenceNo: invNoCtrl.text.trim(),
              accountId: cogsAcc,
              description: 'Cost of Goods Sold - ${descCtrl.text.trim()}',
              debit: cogsVal,
              sourceType: 'COGS',
            );
            await dbHelper.postJournalLine(
              date: dateCtrl.text.trim(),
              referenceNo: invNoCtrl.text.trim(),
              accountId: invAcc,
              description: 'Inventory Reduction - ${descCtrl.text.trim()}',
              credit: cogsVal,
              sourceType: 'COGS',
            );
          }
        }

        for (final row in journalGrid) {
          final dr = double.tryParse(row.drCtrl.text) ?? 0.0;
          final cr = double.tryParse(row.crCtrl.text) ?? 0.0;
          if ((row.accountId ?? '').isEmpty || (dr <= 0 && cr <= 0)) continue;
          await dbHelper.postJournalLine(
            date: row.dateCtrl.text.trim(),
            referenceNo: invNoCtrl.text.trim(),
            fsNo: fsNoCtrl.text.trim(),
            accountId: row.accountId!,
            accountName: row.accountName,
            description: 'Sales Invoice - ${custNameCtrl.text.trim()}',
            debit: dr,
            credit: cr,
            sourceType: 'Sales',
          );
        }
      }

      await _printDocumentWithQr(savedDocMap, isExport: false);

      invNoCtrl.text = 'INV-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
      fsNoCtrl.clear();
      descCtrl.clear();
      qtyCtrl.text = '1';
      unitPriceCtrl.text = '0';
      paidCtrl.text = '0';
      selectedCustomerId = null;
      selectedCustomerRow = null;

      await _loadInitialData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(isOrderMode ? 'Sales Order Saved!' : 'Sales Invoice Posted to GL!')),
      );
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }
    // ===========================================================================
  // TAB 3: RECEIVE MONEY (CASH RECEIPT VOUCHER + 5-COLUMN JOURNAL GRID)
  // ===========================================================================
  Widget _buildReceiveMoneyTab() {
    final openInvoices = salesDocs.where((d) {
      final due = (d['balance_due'] as num?)?.toDouble() ?? 0.0;
      return due > 0.01;
    }).toList();

    if (openInvoices.isEmpty) {
      return const Center(child: Text('No unpaid credit invoices pending collection.'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: openInvoices.length,
      itemBuilder: (context, index) {
        final inv = openInvoices[index];
        final due = (inv['balance_due'] as num?)?.toDouble() ?? 0.0;
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: Colors.teal,
              child: Icon(Icons.request_quote, color: Colors.white),
            ),
            title: Text(
              '${inv['reference_no']} — ${inv['party_name']}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              'Date: ${inv['doc_date']} | TIN: ${inv['party_tin'] ?? 'N/A'} | Open Balance: ${fmt.format(due)} ETB',
            ),
            trailing: ElevatedButton.icon(
              onPressed: () => _showReceiveMoneyDialog(inv),
              icon: const Icon(Icons.payments, size: 16),
              label: const Text('Receive'),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showReceiveMoneyDialog(Map<String, dynamic> inv) async {
    final openDue = (inv['balance_due'] as num?)?.toDouble() ?? 0.0;
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final recDateCtrl = TextEditingController(text: today);
    final recNoCtrl = TextEditingController(text: 'RCP-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}');
    final amtCtrl = TextEditingController(text: openDue.toStringAsFixed(2));

    final defCash = await dbHelper.getAppSetting('def_cust_cash_acc');
    final defAr = await dbHelper.getAppSetting('def_cust_ar_acc');

    String findName(String? id) {
      if (id == null || id.isEmpty) return '';
      final m = accounts.where((a) => a['account_id'].toString() == id).toList();
      return m.isNotEmpty ? m.first['account_name'].toString() : '';
    }

    final List<_SalesJournalRow> recLines = [
      _SalesJournalRow(defaultDate: today, accountId: defCash, accountName: findName(defCash), dr: openDue),
      _SalesJournalRow(defaultDate: today, accountId: defAr, accountName: findName(defAr), cr: openDue),
    ];

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final totDr = recLines.fold(0.0, (s, r) => s + (double.tryParse(r.drCtrl.text) ?? 0.0));
          final totCr = recLines.fold(0.0, (s, r) => s + (double.tryParse(r.crCtrl.text) ?? 0.0));
          final balanced = totDr > 0 && (totDr - totCr).abs() < 0.01;

          return AlertDialog(
            title: Text('Cash Receipt Voucher — ${inv['reference_no']}'),
            content: SizedBox(
              width: 680,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Customer: ${inv['party_name']} (TIN: ${inv['party_tin'] ?? 'N/A'})'),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: recDateCtrl,
                            readOnly: true,
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: ctx,
                                initialDate: DateTime.tryParse(recDateCtrl.text) ?? DateTime.now(),
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2050),
                              );
                              if (picked != null) {
                                setDialogState(() => recDateCtrl.text = DateFormat('yyyy-MM-dd').format(picked));
                              }
                            },
                            decoration: const InputDecoration(
                              labelText: 'Receipt Date',
                              border: OutlineInputBorder(),
                              suffixIcon: Icon(Icons.calendar_month),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: recNoCtrl,
                            decoration: const InputDecoration(labelText: 'Cash Receipt Voucher No.', border: OutlineInputBorder()),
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
                                if (recLines.isNotEmpty) recLines[0].drCtrl.text = v > 0 ? v.toStringAsFixed(2) : '';
                                if (recLines.length >= 2) recLines[1].crCtrl.text = v > 0 ? v.toStringAsFixed(2) : '';
                              });
                            },
                            decoration: const InputDecoration(labelText: 'Amount Received (ETB)', border: OutlineInputBorder()),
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
                        rows: List.generate(recLines.length, (i) {
                          final r = recLines[i];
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
                                        if (i == recLines.length - 1) recLines.add(_SalesJournalRow(defaultDate: recDateCtrl.text));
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
                                        if (i == recLines.length - 1) recLines.add(_SalesJournalRow(defaultDate: recDateCtrl.text));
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
                                      if (i == recLines.length - 1) recLines.add(_SalesJournalRow(defaultDate: recDateCtrl.text));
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
                                      if (i == recLines.length - 1) recLines.add(_SalesJournalRow(defaultDate: recDateCtrl.text));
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
                        final newPaid = ((inv['paid_amount'] as num?)?.toDouble() ?? 0.0) + amt;
                        final newDue = (((inv['balance_due'] as num?)?.toDouble() ?? 0.0) - amt).clamp(0.0, double.infinity);
                        await db.update('source_documents', {'paid_amount': newPaid, 'balance_due': newDue}, where: 'id = ?', whereArgs: [inv['id']]);

                        final compTin = companyProfile?['tin']?.toString() ?? '0000000000';
                        final qrData =
                            'CASH_RECEIPT_VOUCHER|SELLER_TIN:$compTin|CUSTOMER:${inv['party_name']}|TIN:${inv['party_tin'] ?? ''}|RCP:${recNoCtrl.text}|INV:${inv['reference_no']}|DATE:${recDateCtrl.text}|PAID:${amt.toStringAsFixed(2)}';

                        final receiptDoc = {
                          'doc_date': recDateCtrl.text.trim(),
                          'doc_type': 'Cash Receipt Voucher',
                          'fs_no': inv['fs_no']?.toString() ?? '',
                          'reference_no': recNoCtrl.text.trim(),
                          'party_name': inv['party_name']?.toString() ?? '',
                          'party_tin': inv['party_tin']?.toString() ?? '',
                          'description': 'Cash Receipt for Invoice ${inv['reference_no']}',
                          'supply_category': 'Receipt',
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
                          docDate: recDateCtrl.text.trim(),
                          docType: 'Cash Receipt Voucher',
                          referenceNo: recNoCtrl.text.trim(),
                          fsNo: inv['fs_no']?.toString() ?? '',
                          partyName: inv['party_name']?.toString() ?? '',
                          partyTin: inv['party_tin']?.toString() ?? '',
                          description: 'Cash Receipt for Invoice ${inv['reference_no']}',
                          netAmount: amt,
                          paidAmount: amt,
                          balanceDue: newDue,
                          paymentMethod: 'Cash/Bank',
                          qrPayload: qrData,
                        );

                        for (final line in recLines) {
                          final dr = double.tryParse(line.drCtrl.text) ?? 0.0;
                          final cr = double.tryParse(line.crCtrl.text) ?? 0.0;
                          if ((line.accountId ?? '').isEmpty || (dr <= 0 && cr <= 0)) continue;
                          await dbHelper.postJournalLine(
                            date: line.dateCtrl.text.trim(),
                            referenceNo: recNoCtrl.text.trim(),
                            accountId: line.accountId!,
                            accountName: line.accountName,
                            description: 'Cash Receipt Voucher - ${inv['party_name']}',
                            debit: dr,
                            credit: cr,
                            sourceType: 'Receipt',
                          );
                        }

                        if (ctx.mounted) Navigator.pop(ctx);
                        await _printDocumentWithQr(receiptDoc, isExport: false);
                        await _loadInitialData();
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Cash Receipt Voucher Posted to GL & Printed!')),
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
  // DUAL-SIGN-OFF QR CODE PDF PRINT & EXPORT (SALES INVOICE / RECEIPT VOUCHER)
  // ===========================================================================
  Future<void> _printDocumentWithQr(Map<String, dynamic> doc, {required bool isExport}) async {
    final pdf = pw.Document();
    final compName = companyProfile?['name']?.toString() ?? 'COMPANY NAME';
    final compTin = companyProfile?['tin']?.toString() ?? '-';
    final compVat = companyProfile?['vat_number']?.toString() ?? '-';
    final compAddr = companyProfile?['address']?.toString() ?? '';

    final baseAmt = (doc['base_amount'] as num?)?.toDouble() ?? 0.0;
    final vatAmt = (doc['vat_amount'] as num?)?.toDouble() ?? 0.0;
    final whtAmt = (doc['wht_amount'] as num?)?.toDouble() ?? 0.0;
    final netAmt = (doc['net_amount'] as num?)?.toDouble() ?? 0.0;
    final paidAmt = (doc['paid_amount'] as num?)?.toDouble() ?? 0.0;
    final dueAmt = (doc['balance_due'] as num?)?.toDouble() ?? 0.0;

    final qrPayload = (doc['qr_payload']?.toString() ?? '').isNotEmpty
        ? doc['qr_payload'].toString()
        : 'TIN:$compTin|DOC:${doc['reference_no']}|FS:${doc['fs_no'] ?? ''}|DATE:${doc['doc_date']}|TOTAL:${netAmt.toStringAsFixed(2)}';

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
                        (doc['doc_type']?.toString() ?? 'SALES INVOICE').toUpperCase(),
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
                    pw.Text('Customer: ${doc['party_name'] ?? ''}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
                    pw.Text('Customer TIN: ${doc['party_tin'] ?? 'N/A'}', style: const pw.TextStyle(fontSize: 10)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text('Ref No: ${doc['reference_no'] ?? ''}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
                    pw.Text('FS No: ${doc['fs_no'] ?? '-'}', style: const pw.TextStyle(fontSize: 10)),
                    pw.Text('Date: ${doc['doc_date'] ?? ''}', style: const pw.TextStyle(fontSize: 10)),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 14),
            pw.TableHelper.fromTextArray(
              headers: ['Description', 'Category', 'Taxable Base', 'VAT (15%)', 'Total'],
              data: [
                [
                  doc['description']?.toString() ?? 'Goods / Services',
                  doc['supply_category']?.toString() ?? '15% Standard',
                  fmt.format(baseAmt),
                  fmt.format(vatAmt),
                  fmt.format(baseAmt + vatAmt),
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
                    _pdfTotalRow('Subtotal (Taxable):', fmt.format(baseAmt)),
                    _pdfTotalRow('VAT (15%):', fmt.format(vatAmt)),
                    _pdfTotalRow('Less WHT (${(doc['wht_rate'] ?? 0)}%):', fmt.format(whtAmt)),
                    pw.Divider(),
                    _pdfTotalRow('Net Amount:', fmt.format(netAmt), bold: true),
                    _pdfTotalRow('Paid Amount:', fmt.format(paidAmt)),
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
    final safeRef = (doc['reference_no']?.toString() ?? 'receipt').replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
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
