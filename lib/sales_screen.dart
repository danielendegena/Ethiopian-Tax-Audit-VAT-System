import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'database_helper.dart';
import 'export_service.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key});

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  final DatabaseHelper _dbHelper = DatabaseHelper();
  final _formKey = GlobalKey<FormState>();

  Map<String, dynamic>? _company;
  List<Map<String, dynamic>> _customers = [];
  List<Map<String, dynamic>> _coa = [];
  List<Map<String, dynamic>> _salesList = [];

  Map<String, dynamic>? _selectedCustomer;
  DateTime _selectedDate = DateTime.now();

  final TextEditingController _invoiceCtrl = TextEditingController();
  final TextEditingController _fsNoCtrl = TextEditingController();
  final TextEditingController _itemNameCtrl = TextEditingController();
  final TextEditingController _amountCtrl = TextEditingController();

  String _vatType = 'Standard 15%';
  double _whtRate = 0.03;

  // 7 Accounts Linked to COA (3 Debits + 4 Credits)
  String? _drAcc1;
  String? _drAcc2;
  String? _drAcc3;
  String? _crAcc1;
  String? _crAcc2;
  String? _crAcc3;
  String? _crAcc4;

  final TextEditingController _drAmt1Ctrl = TextEditingController(text: '0');
  final TextEditingController _drAmt2Ctrl = TextEditingController(text: '0');
  final TextEditingController _drAmt3Ctrl = TextEditingController(text: '0');
  final TextEditingController _crAmt1Ctrl = TextEditingController(text: '0');
  final TextEditingController _crAmt2Ctrl = TextEditingController(text: '0');
  final TextEditingController _crAmt3Ctrl = TextEditingController(text: '0');
  final TextEditingController _crAmt4Ctrl = TextEditingController(text: '0');

  double _vatAmount = 0.0;
  double _whtAmount = 0.0;
  double _netReceivable = 0.0;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final db = await _dbHelper.database;
    final compRows = await db.query('company', limit: 1);
    _company = compRows.isNotEmpty ? compRows.first : null;
    _customers = await db.query('customers', orderBy: 'name ASC');
    _coa = await db.query('chart_of_accounts', orderBy: 'account_id ASC');
    _salesList = await db.query('sales', orderBy: 'id DESC');

    if (_customers.isNotEmpty && _selectedCustomer == null) {
      _selectedCustomer = _customers.first;
      _whtRate = (_selectedCustomer!['wht_rate'] as num?)?.toDouble() ?? 0.03;
    }
    setState(() {});
  }

  void _recalculate() {
    double amt = double.tryParse(_amountCtrl.text) ?? 0.0;
    double vat = (_vatType == 'Standard 15%') ? amt * 0.15 : 0.0;
    double wht = amt * _whtRate;
    setState(() {
      _vatAmount = vat;
      _whtAmount = wht;
      _netReceivable = amt + vat - wht;
    });
  }

  void _showQuickAddCustomerDialog() {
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
          title: const Text('Quick Add Customer (Maintain Format)'),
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
                  decoration: const InputDecoration(labelText: 'WHT Rate (3%, 0%, 30%)', border: OutlineInputBorder(), isDense: true),
                  items: const [
                    DropdownMenuItem(value: 0.03, child: Text('3% WHT')),
                    DropdownMenuItem(value: 0.0, child: Text('0% WHT')),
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
                await _loadData();
                setState(() {
                  _selectedCustomer = _customers.firstWhere((c) => c['customer_id'] == cidCtrl.text.trim());
                  _whtRate = whtRate;
                  _recalculate();
                });
              },
              child: const Text('Save & Select'),
            ),
          ],
        ),
      ),
    );
  }
    void _showQrReceiptDialog(Map<String, dynamic> saleRecord) {
    String sellerName = (_company?['name'] as String?) ?? 'Seller Company';
    String sellerTin = (_company?['tin_no'] as String?) ?? 'N/A';
    String qrData = (saleRecord['qr_payload'] as String?) ?? '';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Official Sales Receipt & QR Code', textAlign: TextAlign.center),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(sellerName.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF004D40))),
              Text('Seller TIN: $sellerTin', style: const TextStyle(fontSize: 12)),
              const Divider(),
              Text('Buyer: ${saleRecord['customer_name']} (${saleRecord['customer_id']})', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
              Text('Buyer TIN: ${saleRecord['customer_tin'] ?? '-'}', style: const TextStyle(fontSize: 12)),
              Text('Date: ${saleRecord['date']} | Inv: ${saleRecord['invoice_no']} | FS: ${saleRecord['fs_no']}', style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 6),
              Text('Item: ${saleRecord['item_name']}', style: const TextStyle(fontSize: 12.5)),
              Text('Sale Amount: ${(saleRecord['amount'] as num).toStringAsFixed(2)} ETB', style: const TextStyle(fontSize: 12.5)),
              Text('VAT (15%): ${(saleRecord['vat_amount'] as num).toStringAsFixed(2)} ETB | WHT: ${(saleRecord['wht_amount'] as num).toStringAsFixed(2)} ETB', style: const TextStyle(fontSize: 12.5)),
              Text('Net Total: ${(saleRecord['total_amount'] as num).toStringAsFixed(2)} ETB', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              const SizedBox(height: 12),
              SizedBox(
                width: 170,
                height: 170,
                child: QrImageView(
                  data: qrData,
                  version: QrVersions.auto,
                  size: 170.0,
                ),
              ),
              const SizedBox(height: 6),
              Text('Archived in Source Documents until: ${saleRecord['saved_until']}', style: const TextStyle(fontSize: 11, color: Colors.teal)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Save in Vault (10+ Yrs)'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade700, foregroundColor: Colors.white),
            onPressed: () {
              ExportService.exportAndPrintPdf(
                company: _company,
                reportTitle: 'SALES INVOICE & FISCAL RECEIPT (FS: ${saleRecord['fs_no']})',
                periodLabel: 'Date: ${saleRecord['date']} | Invoice No: ${saleRecord['invoice_no']}',
                lines: [
                  ReportExportLine(label: 'Buyer: ${saleRecord['customer_name']} (ID: ${saleRecord['customer_id']}, TIN: ${saleRecord['customer_tin']})', amount: 0, isSectionHeader: true),
                  ReportExportLine(label: 'Item Description: ${saleRecord['item_name']}', amount: (saleRecord['amount'] as num).toDouble()),
                  ReportExportLine(label: 'Output VAT (${saleRecord['vat_type']})', amount: (saleRecord['vat_amount'] as num).toDouble()),
                  ReportExportLine(label: 'Withholding Tax (${((saleRecord['wht_rate'] as num) * 100).toStringAsFixed(0)}%)', amount: (saleRecord['wht_amount'] as num).toDouble()),
                  ReportExportLine(label: 'Net Invoice Total (ETB)', amount: (saleRecord['total_amount'] as num).toDouble(), isBold: true),
                ],
              );
            },
            icon: const Icon(Icons.print, size: 16),
            label: const Text('Print Receipt'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveSale() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedCustomer == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select or Quick Add a Customer first!')));
      return;
    }

    double amt = double.parse(_amountCtrl.text);
    String dateStr = '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';
    String savedUntil = '${_selectedDate.year + 10}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';

    String sellerName = (_company?['name'] as String?) ?? 'Seller';
    String sellerTin = (_company?['tin_no'] as String?) ?? '-';
    String buyerName = (_selectedCustomer!['name'] as String?) ?? 'Buyer';
    String buyerTin = (_selectedCustomer!['tin_no'] as String?) ?? '-';

    String qrPayload =
        'SELLER:$sellerName(TIN:$sellerTin)|BUYER:$buyerName(TIN:$buyerTin)|DATE:$dateStr|INV:${_invoiceCtrl.text.trim()}|FS:${_fsNoCtrl.text.trim()}|ITEM:${_itemNameCtrl.text.trim()}|VAL:${amt.toStringAsFixed(2)}|VAT:${_vatAmount.toStringAsFixed(2)}|WHT:${_whtAmount.toStringAsFixed(2)}';

    final record = {
      'date': dateStr,
      'customer_id': _selectedCustomer!['customer_id'],
      'customer_name': buyerName,
      'customer_tin': buyerTin,
      'invoice_no': _invoiceCtrl.text.trim(),
      'fs_no': _fsNoCtrl.text.trim(),
      'item_name': _itemNameCtrl.text.trim(),
      'amount': amt,
      'vat_type': _vatType,
      'vat_amount': _vatAmount,
      'wht_rate': _whtRate,
      'wht_amount': _whtAmount,
      'total_amount': _netReceivable,
      'dr_acc_1': _drAcc1 ?? '',
      'dr_amt_1': double.tryParse(_drAmt1Ctrl.text) ?? 0.0,
      'dr_acc_2': _drAcc2 ?? '',
      'dr_amt_2': double.tryParse(_drAmt2Ctrl.text) ?? 0.0,
      'dr_acc_3': _drAcc3 ?? '',
      'dr_amt_3': double.tryParse(_drAmt3Ctrl.text) ?? 0.0,
      'cr_acc_1': _crAcc1 ?? '',
      'cr_amt_1': double.tryParse(_crAmt1Ctrl.text) ?? 0.0,
      'cr_acc_2': _crAcc2 ?? '',
      'cr_amt_2': double.tryParse(_crAmt2Ctrl.text) ?? 0.0,
      'cr_acc_3': _crAcc3 ?? '',
      'cr_amt_3': double.tryParse(_crAmt3Ctrl.text) ?? 0.0,
      'cr_acc_4': _crAcc4 ?? '',
      'cr_amt_4': double.tryParse(_crAmt4Ctrl.text) ?? 0.0,
      'qr_payload': qrPayload,
      'saved_until': savedUntil,
    };

    final db = await _dbHelper.database;
    await db.insert('sales', record);

    _invoiceCtrl.clear();
    _fsNoCtrl.clear();
    _itemNameCtrl.clear();
    _amountCtrl.clear();
    _drAmt1Ctrl.text = '0';
    _drAmt2Ctrl.text = '0';
    _drAmt3Ctrl.text = '0';
    _crAmt1Ctrl.text = '0';
    _crAmt2Ctrl.text = '0';
    _crAmt3Ctrl.text = '0';
    _crAmt4Ctrl.text = '0';
    _recalculate();
    await _loadData();

    if (mounted) {
      _showQrReceiptDialog(record);
    }
  }
    Widget _coaLineRow(String label, String? selectedVal, ValueChanged<String?> onChanged, TextEditingController amtCtrl, Color badgeColor) {
    List<String> coaItems = _coa.map((a) => '${a['account_id']} - ${a['account_name']}').toList();
    if (selectedVal != null && !coaItems.contains(selectedVal)) {
      selectedVal = null;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: DropdownButtonFormField<String>(
              value: selectedVal,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: label,
                labelStyle: TextStyle(color: badgeColor, fontWeight: FontWeight.w600, fontSize: 12),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              items: coaItems.map((e) => DropdownMenuItem(value: e, child: Text(e, style: const TextStyle(fontSize: 12)))).toList(),
              onChanged: onChanged,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: TextField(
              controller: amtCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'ETB', border: OutlineInputBorder(), isDense: true),
              onChanged: (_) => setState(() {}),
            ),
          ),
        ],
      ),
    );
  }

  List<Map<String, dynamic>> _buildLiveJournalRows() {
    String dateStr = '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';
    List<Map<String, dynamic>> rows = [];

    void addRow(String? acc, TextEditingController ctrl, bool isDebit) {
      double v = double.tryParse(ctrl.text) ?? 0.0;
      if ((acc != null && acc.isNotEmpty) || v > 0) {
        rows.add({
          'date': dateStr,
          'account': acc ?? 'Select Account',
          'dr': isDebit ? v : 0.0,
          'cr': isDebit ? 0.0 : v,
        });
      }
    }

    addRow(_drAcc1, _drAmt1Ctrl, true);
    addRow(_drAcc2, _drAmt2Ctrl, true);
    addRow(_drAcc3, _drAmt3Ctrl, true);
    addRow(_crAcc1, _crAmt1Ctrl, false);
    addRow(_crAcc2, _crAmt2Ctrl, false);
    addRow(_crAcc3, _crAmt3Ctrl, false);
    addRow(_crAcc4, _crAmt4Ctrl, false);
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    String dateStr = '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';
    final journalRows = _buildLiveJournalRows();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sales & Invoicing (ሽያጭ)'),
        backgroundColor: Colors.teal.shade700,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Card(
              elevation: 3,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<Map<String, dynamic>>(
                              value: _selectedCustomer,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Customer Name & ID *',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              items: _customers
                                  .map((c) => DropdownMenuItem(
                                        value: c,
                                        child: Text('${c['customer_id']} - ${c['name']}', style: const TextStyle(fontSize: 13)),
                                      ))
                                  .toList(),
                              onChanged: (val) {
                                setState(() {
                                  _selectedCustomer = val;
                                  if (val != null) {
                                    _whtRate = (val['wht_rate'] as num?)?.toDouble() ?? 0.03;
                                    _recalculate();
                                  }
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton(
                            icon: const Icon(Icons.person_add, color: Colors.teal),
                            tooltip: 'Quick Add Customer',
                            onPressed: _showQuickAddCustomerDialog,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _invoiceCtrl,
                              decoration: const InputDecoration(labelText: 'Invoice No *', border: OutlineInputBorder(), isDense: true),
                              validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextFormField(
                              controller: _fsNoCtrl,
                              decoration: const InputDecoration(labelText: 'FS No *', border: OutlineInputBorder(), isDense: true),
                              validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
                            ),
                          ),
                        ],
                      ),
                                            const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: Text('Date: $dateStr', style: const TextStyle(fontWeight: FontWeight.bold))),
                          TextButton.icon(
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: _selectedDate,
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2035),
                              );
                              if (picked != null) setState(() => _selectedDate = picked);
                            },
                            icon: const Icon(Icons.calendar_today, size: 16),
                            label: const Text('Pick Date'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _itemNameCtrl,
                        decoration: const InputDecoration(labelText: 'Item Name / Description *', border: OutlineInputBorder(), isDense: true),
                        validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _amountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Sale Amount (ETB) *', border: OutlineInputBorder(), isDense: true),
                        onChanged: (_) => _recalculate(),
                        validator: (v) => double.tryParse(v ?? '') == null ? 'Enter valid amount' : null,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _vatType,
                              decoration: const InputDecoration(labelText: 'VAT Option', border: OutlineInputBorder(), isDense: true),
                              items: ['Standard 15%', 'Zero-Rated 0%', 'Exempt']
                                  .map((e) => DropdownMenuItem(value: e, child: Text(e, style: const TextStyle(fontSize: 12.5))))
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() => _vatType = v);
                                  _recalculate();
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<double>(
                              value: _whtRate,
                              decoration: const InputDecoration(labelText: 'Standard WHT', border: OutlineInputBorder(), isDense: true),
                              items: const [
                                DropdownMenuItem(value: 0.03, child: Text('3% WHT')),
                                DropdownMenuItem(value: 0.0, child: Text('0% WHT')),
                                DropdownMenuItem(value: 0.30, child: Text('30% WHT')),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() => _whtRate = v);
                                  _recalculate();
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 20),
                      const Text('Linked Chart of Accounts (3 Debit + 4 Credit)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.teal)),
                      const SizedBox(height: 8),
                      _coaLineRow('Dr Account 1 (Cash / A/R)', _drAcc1, (v) => setState(() => _drAcc1 = v), _drAmt1Ctrl, Colors.blue.shade800),
                      _coaLineRow('Dr Account 2 (COGS / WHT)', _drAcc2, (v) => setState(() => _drAcc2 = v), _drAmt2Ctrl, Colors.blue.shade800),
                      _coaLineRow('Dr Account 3 (Other Dr)', _drAcc3, (v) => setState(() => _drAcc3 = v), _drAmt3Ctrl, Colors.blue.shade800),
                      _coaLineRow('Cr Account 1 (Sales Revenue)', _crAcc1, (v) => setState(() => _crAcc1 = v), _crAmt1Ctrl, Colors.deepOrange.shade800),
                      _coaLineRow('Cr Account 2 (VAT Payable)', _crAcc2, (v) => setState(() => _crAcc2 = v), _crAmt2Ctrl, Colors.deepOrange.shade800),
                      _coaLineRow('Cr Account 3 (Inventory)', _crAcc3, (v) => setState(() => _crAcc3 = v), _crAmt3Ctrl, Colors.deepOrange.shade800),
                      _coaLineRow('Cr Account 4 (WHT / Other Cr)', _crAcc4, (v) => setState(() => _crAcc4 = v), _crAmt4Ctrl, Colors.deepOrange.shade800),
                      const Divider(),
                      Text('Output VAT: ${_vatAmount.toStringAsFixed(2)} ETB | WHT: ${_whtAmount.toStringAsFixed(2)} ETB | Net Total: ${_netReceivable.toStringAsFixed(2)} ETB',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.teal.shade700, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 12)),
                          onPressed: _saveSale,
                          icon: const Icon(Icons.qr_code_2),
                          label: const Text('Post to Sale Invoice & Generate QR Receipt'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
                      const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Journal Entry Preview (4-Column Table)', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.indigo)),
                    const SizedBox(height: 6),
                    Table(
                      border: TableBorder.all(color: Colors.grey.shade400),
                      columnWidths: const {
                        0: FlexColumnWidth(1.3),
                        1: FlexColumnWidth(2.4),
                        2: FlexColumnWidth(1.1),
                        3: FlexColumnWidth(1.1),
                      },
                      children: [
                        TableRow(
                          decoration: BoxDecoration(color: Colors.teal.shade50),
                          children: const [
                            Padding(padding: EdgeInsets.all(6), child: Text('Date', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                            Padding(padding: EdgeInsets.all(6), child: Text('Account', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                            Padding(padding: EdgeInsets.all(6), child: Text('Dr', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                            Padding(padding: EdgeInsets.all(6), child: Text('Cr', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                          ],
                        ),
                        ...journalRows.map((r) => TableRow(
                              children: [
                                Padding(padding: const EdgeInsets.all(6), child: Text(r['date'], style: const TextStyle(fontSize: 11))),
                                Padding(padding: const EdgeInsets.all(6), child: Text(r['account'], style: const TextStyle(fontSize: 11))),
                                Padding(padding: const EdgeInsets.all(6), child: Text((r['dr'] as double).toStringAsFixed(2), textAlign: TextAlign.right, style: const TextStyle(fontSize: 11))),
                                Padding(padding: const EdgeInsets.all(6), child: Text((r['cr'] as double).toStringAsFixed(2), textAlign: TextAlign.right, style: const TextStyle(fontSize: 11))),
                              ],
                            )),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('Posted Sales Invoices (Tap QR Icon for Receipt)', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 6),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _salesList.length,
              itemBuilder: (ctx, i) {
                final s = _salesList[i];
                return Card(
                  child: ListTile(
                    title: Text('${s['customer_name']} | Inv: ${s['invoice_no']} | FS: ${s['fs_no']}'),
                    subtitle: Text('Date: ${s['date']} | Sale: ${s['amount']} | VAT: ${(s['vat_amount'] as num).toStringAsFixed(2)}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.qr_code, color: Colors.teal),
                      onPressed: () => _showQrReceiptDialog(s),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

