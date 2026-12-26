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

class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key});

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

  String? cashAccId;
  String? arAccId;
  String? salesAccId;
  String? vatAccId;
  String? whtRecAccId;

  bool isSaving = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    invNoCtrl.text = 'INV-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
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
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    final db = await dbHelper.database;
    final comp = await dbHelper.getCompanyProfile();
    final custs = await db.query('parties', where: "type = 'Customer'", orderBy: 'name ASC');
    final invItems = await db.query('inventory', orderBy: 'item_name ASC');
    final coa = await dbHelper.getChartOfAccounts();
    final docs = await dbHelper.getSourceDocuments(docType: 'Sales Invoice');

    if (!mounted) return;
    setState(() {
      companyProfile = comp;
      customers = custs;
      items = invItems;
      accounts = coa;
      salesDocs = docs;
    });
  }

  double get _baseAmount {
    final q = double.tryParse(qtyCtrl.text) ?? 0.0;
    final price = double.tryParse(unitPriceCtrl.text) ?? 0.0;
    return q * price;
  }

  double get _vatAmount {
    return supplyCategory == '15% Standard' ? _baseAmount * 0.15 : 0.0;
  }

  double get _whtRate {
    if (selectedWhtType == '3% WHT') return 3.0;
    if (selectedWhtType == '2% WHT') return 2.0;
    if (selectedWhtType == '30% WHT') return 30.0;
    return 0.0;
  }

  double get _whtAmount => _baseAmount * (_whtRate / 100.0);

  double get _netTotal => (_baseAmount + _vatAmount) - _whtAmount;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sales Invoices & Customer Receipts'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.amber,
          tabs: const [
            Tab(icon: Icon(Icons.receipt_long), text: 'Sales Invoices'),
            Tab(icon: Icon(Icons.payments), text: 'Receive Money (AR)'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildSalesInvoiceTab(),
          _buildReceiveMoneyTab(),
        ],
      ),
    );
  }
    Widget _buildSalesInvoiceTab() {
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
                  const Text(
                    'New Sales Invoice',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF17365D)),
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
                              firstDate: DateTime(2015),
                              lastDate: DateTime(2050),
                            );
                            if (picked != null) {
                              setState(() => dateCtrl.text = DateFormat('yyyy-MM-dd').format(picked));
                            }
                          },
                          decoration: const InputDecoration(
                            labelText: 'Invoice Date',
                            border: OutlineInputBorder(),
                            suffixIcon: Icon(Icons.calendar_month),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: invNoCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Invoice / Ref No.',
                            border: OutlineInputBorder(),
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
                              'Selected Customer: ${selectedCustomerRow!['name']}  |  TIN: ${selectedCustomerRow!['tin'] ?? 'N/A'}  |  Phone: ${selectedCustomerRow!['phone'] ?? 'N/A'}',
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Clear Customer',
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () {
                              setState(() {
                                selectedCustomerId = null;
                                selectedCustomerRow = null;
                                custNameCtrl.clear();
                                custTinCtrl.clear();
                              });
                            },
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
                          decoration: const InputDecoration(
                            labelText: 'Customer Name',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: custTinCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Customer TIN',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    value: selectedItemId,
                    decoration: const InputDecoration(
                      labelText: 'Select Inventory Item / Service (Optional)',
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
                        if ((it['sales_account_id']?.toString() ?? '').isNotEmpty) {
                          salesAccId = it['sales_account_id'].toString();
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: descCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Item / Service Description',
                      border: OutlineInputBorder(),
                    ),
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
                          controller: unitPriceCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          onChanged: (_) => setState(() {}),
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
                            DropdownMenuItem(value: '15% Standard', child: Text('15% Standard VAT')),
                            DropdownMenuItem(value: '0% Zero-Rated', child: Text('0% Zero-Rated')),
                                                        DropdownMenuItem(value: 'Exempt', child: Text('VAT Exempt')),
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
                            DropdownMenuItem(value: 'No WHT (0%)', child: Text('No WHT (0%)')),
                            DropdownMenuItem(value: '3% WHT', child: Text('3% WHT (Licensed & TIN)')),
                            DropdownMenuItem(value: '2% WHT', child: Text('2% WHT')),
                            DropdownMenuItem(value: '30% WHT', child: Text('30% WHT (No License/TIN)')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => selectedWhtType = v);
                          },
                        ),
                      ),
                    ],
                  ),
                                   const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: paymentMethod,
                    decoration: const InputDecoration(
                      labelText: 'Payment Terms',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'Cash', child: Text('Cash / Bank (Paid Now)')),
                      DropdownMenuItem(value: 'Credit', child: Text('Credit (Accounts Receivable)')),
                      DropdownMenuItem(value: 'Partial', child: Text('Partial Payment')),
                    ],
                    onChanged: (v) {
                      if (v != null) {
                        setState(() {
                          paymentMethod = v;
                          if (v == 'Cash') {
                            paidCtrl.text = _netTotal.toStringAsFixed(2);
                          } else if (v == 'Credit') {
                            paidCtrl.text = '0.00';
                          }
                        });
                      }
                    },
                  ),
                  if (paymentMethod == 'Partial') ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: paidCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Amount Paid Now (ETB)',
                        border: OutlineInputBorder(),
                      ),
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
                      Expanded(child: _buildAccDropdown('Cash/Bank Account', cashAccId, (v) => setState(() => cashAccId = v))),
                      const SizedBox(width: 8),
                      Expanded(child: _buildAccDropdown('Accounts Receivable', arAccId, (v) => setState(() => arAccId = v))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: _buildAccDropdown('Sales Revenue Account', salesAccId, (v) => setState(() => salesAccId = v))),
                      const SizedBox(width: 8),
                      Expanded(child: _buildAccDropdown('Output VAT Account', vatAccId, (v) => setState(() => vatAccId = v))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _buildAccDropdown('WHT Receivable Account (Optional)', whtRecAccId, (v) => setState(() => whtRecAccId = v)),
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
                        const Divider(),
                        _summaryLine('Net Invoice Receivable:', _netTotal, isBold: true),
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
                      onPressed: isSaving ? null : _saveSalesInvoice,
                      icon: const Icon(Icons.save),
                      label: Text(isSaving ? 'Posting...' : 'POST SALES INVOICE & GENERATE QR'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Recent Sales Invoices (Tap QR Icon to Print)',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 8),
          ...salesDocs.map((doc) {
            final net = (doc['net_amount'] as num?)?.toDouble() ?? 0.0;
            final due = (doc['balance_due'] as num?)?.toDouble() ?? 0.0;
            return Card(
              child: ListTile(
                title: Text(
                  '${doc['reference_no']} | FS: ${doc['fs_no'] ?? '-'} — ${doc['party_name']}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  'Date: ${doc['doc_date']} | Net: ${fmt.format(net)} ETB | Balance Due: ${fmt.format(due)} ETB',
                ),
                trailing: IconButton(
                  tooltip: 'Print Receipt with QR Code',
                  icon: const Icon(Icons.qr_code_2, color: Color(0xFF17365D), size: 28),
                  onPressed: () => _printDocumentWithQr(doc),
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

  Future<void> _saveSalesInvoice() async {
    if (custNameCtrl.text.trim().isEmpty || _baseAmount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter Customer Name and valid Quantity/Price.')),
      );
      return;
    }

    setState(() => isSaving = true);
    try {
      final paidNow = paymentMethod == 'Cash'
          ? _netTotal
          : (paymentMethod == 'Credit' ? 0.0 : (double.tryParse(paidCtrl.text) ?? 0.0));
      final balanceDue = (_netTotal - paidNow).clamp(0.0, double.infinity);

      final compTin = companyProfile?['tin']?.toString() ?? '0000000000';
      final qrData =
          'SELLER_TIN:$compTin|BUYER:${custNameCtrl.text.trim()}|BUYER_TIN:${custTinCtrl.text.trim()}|INV:${invNoCtrl.text.trim()}|FS:${fsNoCtrl.text.trim()}|DATE:${dateCtrl.text}|BASE:${_baseAmount.toStringAsFixed(2)}|VAT:${_vatAmount.toStringAsFixed(2)}|WHT:${_whtAmount.toStringAsFixed(2)}|TOTAL:${_netTotal.toStringAsFixed(2)}';

      await dbHelper.saveSourceDocument(
        docDate: dateCtrl.text.trim(),
        docType: 'Sales Invoice',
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

      final db = await dbHelper.database;

      if (selectedItemId != null) {
        final qtySold = double.tryParse(qtyCtrl.text) ?? 0.0;
        await db.rawUpdate(
          'UPDATE inventory SET quantity_on_hand = quantity_on_hand - ? WHERE id = ?',
          [qtySold, selectedItemId],
        );
      }

      if (paidNow > 0 && (cashAccId ?? '').isNotEmpty) {
        await dbHelper.postJournalLine(
          date: dateCtrl.text.trim(),
          referenceNo: invNoCtrl.text.trim(),
          fsNo: fsNoCtrl.text.trim(),
          accountId: cashAccId!,
          description: 'Sales Receipt - ${custNameCtrl.text.trim()}',
          debit: paidNow,
          sourceType: 'Sales',
        );
      }

      if (balanceDue > 0 && (arAccId ?? '').isNotEmpty) {
        await dbHelper.postJournalLine(
          date: dateCtrl.text.trim(),
          referenceNo: invNoCtrl.text.trim(),
          fsNo: fsNoCtrl.text.trim(),
          accountId: arAccId!,
          description: 'Credit Sale - ${custNameCtrl.text.trim()}',
          debit: balanceDue,
          sourceType: 'Sales',
        );
      }

      if (_whtAmount > 0 && (whtRecAccId ?? '').isNotEmpty) {
        await dbHelper.postJournalLine(
          date: dateCtrl.text.trim(),
                    referenceNo: invNoCtrl.text.trim(),
          fsNo: fsNoCtrl.text.trim(),
          accountId: whtRecAccId!,
          description: 'WHT Withheld by ${custNameCtrl.text.trim()}',
          debit: _whtAmount,
          sourceType: 'Sales',
        );
      }

      if (_baseAmount > 0 && (salesAccId ?? '').isNotEmpty) {
        await dbHelper.postJournalLine(
          date: dateCtrl.text.trim(),
          referenceNo: invNoCtrl.text.trim(),
          fsNo: fsNoCtrl.text.trim(),
          accountId: salesAccId!,
          description: 'Sales Revenue - ${custNameCtrl.text.trim()}',
          credit: _baseAmount,
          sourceType: 'Sales',
        );
      }

      if (_vatAmount > 0 && (vatAccId ?? '').isNotEmpty) {
        await dbHelper.postJournalLine(
          date: dateCtrl.text.trim(),
          referenceNo: invNoCtrl.text.trim(),
          fsNo: fsNoCtrl.text.trim(),
          accountId: vatAccId!,
          description: 'Output VAT (15%) - ${invNoCtrl.text.trim()}',
          credit: _vatAmount,
          sourceType: 'Sales',
        );
      }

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
        const SnackBar(content: Text('Sales Invoice Posted & QR Receipt Generated!')),
      );
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }
    // ===========================================================================
  // TAB 2: RECEIVE MONEY (ACCOUNTS RECEIVABLE SETTLEMENT)
  // ===========================================================================
  Widget _buildReceiveMoneyTab() {
    final openInvoices = salesDocs.where((d) {
      final due = (d['balance_due'] as num?)?.toDouble() ?? 0.0;
      return due > 0.01;
    }).toList();

    if (openInvoices.isEmpty) {
      return const Center(
        child: Text('No unpaid credit invoices pending collection.'),
      );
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

  void _showReceiveMoneyDialog(Map<String, dynamic> inv) {
    final openDue = (inv['balance_due'] as num?)?.toDouble() ?? 0.0;
    final recDateCtrl = TextEditingController(text: DateFormat('yyyy-MM-dd').format(DateTime.now()));
    final recNoCtrl = TextEditingController(text: 'RCP-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}');
    final amtCtrl = TextEditingController(text: openDue.toStringAsFixed(2));
    String? selCashAcc = cashAccId;
    String? selArAcc = arAccId;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Receive Money — ${inv['reference_no']}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Customer: ${inv['party_name']} (TIN: ${inv['party_tin'] ?? 'N/A'})'),
                const SizedBox(height: 10),
                TextField(
                  controller: recDateCtrl,
                  decoration: const InputDecoration(labelText: 'Receipt Date (YYYY-MM-DD)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: recNoCtrl,
                  decoration: const InputDecoration(labelText: 'Cash Receipt No.', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: amtCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Amount Received (ETB)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                _buildAccDropdown('Deposit To (Cash/Bank ID)', selCashAcc, (v) => setDialogState(() => selCashAcc = v)),
                const SizedBox(height: 8),
                _buildAccDropdown('Credit Account (AR ID)', selArAcc, (v) => setDialogState(() => selArAcc = v)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                final amt = double.tryParse(amtCtrl.text) ?? 0.0;
                if (amt <= 0 || (selCashAcc ?? '').isEmpty || (selArAcc ?? '').isEmpty) return;

                final compTin = companyProfile?['tin']?.toString() ?? '0000000000';
                final qrData =
                    'RECEIPT|SELLER_TIN:$compTin|CUSTOMER:${inv['party_name']}|TIN:${inv['party_tin'] ?? ''}|RCP:${recNoCtrl.text}|INV:${inv['reference_no']}|DATE:${recDateCtrl.text}|PAID:${amt.toStringAsFixed(2)}';

                await dbHelper.recordCustomerReceipt(
                  docId: inv['id'] as int,
                  receiptDate: recDateCtrl.text.trim(),
                  receiptNo: recNoCtrl.text.trim(),
                  customerName: inv['party_name']?.toString() ?? '',
                  customerTin: inv['party_tin']?.toString() ?? '',
                  amount: amt,
                  cashAccountId: selCashAcc!,
                  arAccountId: selArAcc!,
                  qrPayload: qrData,
                );

                if (ctx.mounted) Navigator.pop(ctx);
                await _loadInitialData();
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Customer Receipt Recorded & Posted to General Ledger!')),
                );
              },
              child: const Text('Post Receipt'),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // WINDOWS-SAFE & ANDROID PDF RECEIPT WITH QR CODE
  // ===========================================================================
  Future<void> _printDocumentWithQr(Map<String, dynamic> doc) async {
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
                    pw.Text('Invoice No: ${doc['reference_no'] ?? ''}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
                    pw.Text('FS No: ${doc['fs_no'] ?? '-'}', style: const pw.TextStyle(fontSize: 10)),
                    pw.Text('Date: ${doc['doc_date'] ?? ''}', style: const pw.TextStyle(fontSize: 10)),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 14),
            pw.TableHelper.fromTextArray(
              headers: ['Description', 'VAT Category', 'Taxable Base', 'VAT (15%)', 'Total'],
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
                pw.Text('Prepared By: ______________________', style: const pw.TextStyle(fontSize: 10)),
                pw.Text('Approved By: ______________________', style: const pw.TextStyle(fontSize: 10)),
              ],
            ),
          ],
        ),
      ),
    );

    final Uint8List bytes = await pdf.save();
    if (!kIsWeb && Platform.isWindows) {
      final docsDir = await getApplicationDocumentsDirectory();
      final safeRef = (doc['reference_no']?.toString() ?? 'receipt').replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final filePath = p.join(docsDir.path, '${safeRef}_${DateTime.now().millisecondsSinceEpoch}.pdf');
      final file = File(filePath);
      await file.writeAsBytes(bytes, flush: true);
      await Process.run('cmd', ['/c', 'start', '', filePath]);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('PDF saved & opened: $filePath')),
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
