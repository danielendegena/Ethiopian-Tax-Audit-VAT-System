import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'database_helper.dart';
import 'export_service.dart';

class PurchasesScreen extends StatefulWidget {
  const PurchasesScreen({super.key});

  @override
  State<PurchasesScreen> createState() => _PurchasesScreenState();
}

class _PurchasesScreenState extends State<PurchasesScreen> {
  final DatabaseHelper _dbHelper = DatabaseHelper();
  final _formKey = GlobalKey<FormState>();

  Map<String, dynamic>? _company;
  List<Map<String, dynamic>> _vendors = [];
  List<Map<String, dynamic>> _coa = [];
  List<Map<String, dynamic>> _purchaseList = [];

  Map<String, dynamic>? _selectedVendor;
  DateTime _selectedDate = DateTime.now();

  final TextEditingController _billNoCtrl = TextEditingController();
  final TextEditingController _fsNoCtrl = TextEditingController();
  final TextEditingController _itemNameCtrl = TextEditingController();
  final TextEditingController _amountCtrl = TextEditingController();

  String _vatType = '15%';
  double _whtRate = 0.03;

  // 5 Accounts Linked to COA (3 Debits + 2 Credits)
  String? _drAcc1;
  String? _drAcc2;
  String? _drAcc3;
  String? _crAcc1;
  String? _crAcc2;

  final TextEditingController _drAmt1Ctrl = TextEditingController(text: '0');
  final TextEditingController _drAmt2Ctrl = TextEditingController(text: '0');
  final TextEditingController _drAmt3Ctrl = TextEditingController(text: '0');
  final TextEditingController _crAmt1Ctrl = TextEditingController(text: '0');
  final TextEditingController _crAmt2Ctrl = TextEditingController(text: '0');

  double _vatAmount = 0.0;
  double _whtAmount = 0.0;
  double _netPayable = 0.0;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final db = await _dbHelper.database;
    final compRows = await db.query('company', limit: 1);
    _company = compRows.isNotEmpty ? compRows.first : null;
    _vendors = await db.query('vendors', orderBy: 'name ASC');
    _coa = await db.query('chart_of_accounts', orderBy: 'account_id ASC');
    _purchaseList = await db.query('purchases', orderBy: 'id DESC');

    if (_vendors.isNotEmpty && _selectedVendor == null) {
      _selectedVendor = _vendors.first;
      _whtRate = (_selectedVendor!['wht_rate'] as num?)?.toDouble() ?? 0.03;
    }
    setState(() {});
  }

  void _recalculate() {
    double amt = double.tryParse(_amountCtrl.text) ?? 0.0;
    double vat = (_vatType == '15%') ? amt * 0.15 : 0.0;
    double wht = amt * _whtRate;
    setState(() {
      _vatAmount = vat;
      _whtAmount = wht;
      _netPayable = amt + vat - wht;
    });
  }

  void _showQuickAddVendorDialog() {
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
          title: const Text('Quick Add Vendor (Maintain Format)'),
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
                await _loadData();
                setState(() {
                  _selectedVendor = _vendors.firstWhere((v) => v['vendor_id'] == vidCtrl.text.trim());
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
    void _showQrReceiptDialog(Map<String, dynamic> purchRecord) {
    String buyerName = (_company?['name'] as String?) ?? 'Buyer Company';
    String buyerTin = (_company?['tin_no'] as String?) ?? 'N/A';
    String qrData = (purchRecord['qr_payload'] as String?) ?? '';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Purchase Bill & QR Verification', textAlign: TextAlign.center),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Seller (Vendor): ${purchRecord['vendor_name']} (${purchRecord['vendor_id']})',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: Colors.indigo)),
              Text('Seller TIN: ${purchRecord['vendor_tin'] ?? '-'}', style: const TextStyle(fontSize: 12)),
              const Divider(),
              Text('Buyer: $buyerName (TIN: $buyerTin)', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
              Text('Date: ${purchRecord['date']} | Bill: ${purchRecord['bill_no']} | FS: ${purchRecord['fs_no']}', style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 6),
              Text('Item: ${purchRecord['item_name']}', style: const TextStyle(fontSize: 12.5)),
              Text('Purchase Amount: ${(purchRecord['amount'] as num).toStringAsFixed(2)} ETB', style: const TextStyle(fontSize: 12.5)),
              Text('Input VAT: ${(purchRecord['vat_amount'] as num).toStringAsFixed(2)} ETB | WHT: ${(purchRecord['wht_amount'] as num).toStringAsFixed(2)} ETB', style: const TextStyle(fontSize: 12.5)),
              Text('Net Payable: ${(purchRecord['total_amount'] as num).toStringAsFixed(2)} ETB', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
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
              Text('Saved in Source Documents until: ${purchRecord['saved_until']}', style: const TextStyle(fontSize: 11, color: Colors.teal)),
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
                reportTitle: 'PURCHASE BILL & RECEIPT (FS: ${purchRecord['fs_no']})',
                periodLabel: 'Date: ${purchRecord['date']} | Bill No: ${purchRecord['bill_no']}',
                lines: [
                  ReportExportLine(label: 'Vendor: ${purchRecord['vendor_name']} (ID: ${purchRecord['vendor_id']}, TIN: ${purchRecord['vendor_tin']})', amount: 0, isSectionHeader: true),
                  ReportExportLine(label: 'Item Description: ${purchRecord['item_name']}', amount: (purchRecord['amount'] as num).toDouble()),
                  ReportExportLine(label: 'Input VAT (${purchRecord['vat_type']})', amount: (purchRecord['vat_amount'] as num).toDouble()),
                  ReportExportLine(label: 'Withholding Tax (${((purchRecord['wht_rate'] as num) * 100).toStringAsFixed(0)}%)', amount: (purchRecord['wht_amount'] as num).toDouble()),
                  ReportExportLine(label: 'Net Bill Total (ETB)', amount: (purchRecord['total_amount'] as num).toDouble(), isBold: true),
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

  Future<void> _savePurchase() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedVendor == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select or Quick Add a Vendor first!')));
      return;
    }

    double amt = double.parse(_amountCtrl.text);
    String dateStr = '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';
    String savedUntil = '${_selectedDate.year + 10}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';

    String buyerName = (_company?['name'] as String?) ?? 'Buyer';
    String buyerTin = (_company?['tin_no'] as String?) ?? '-';
    String sellerName = (_selectedVendor!['name'] as String?) ?? 'Vendor';
    String sellerTin = (_selectedVendor!['tin_no'] as String?) ?? '-';

    String qrPayload =
        'SELLER:$sellerName(TIN:$sellerTin)|BUYER:$buyerName(TIN:$buyerTin)|DATE:$dateStr|BILL:${_billNoCtrl.text.trim()}|FS:${_fsNoCtrl.text.trim()}|ITEM:${_itemNameCtrl.text.trim()}|VAL:${amt.toStringAsFixed(2)}|VAT:${_vatAmount.toStringAsFixed(2)}|WHT:${_whtAmount.toStringAsFixed(2)}';

    final record = {
      'date': dateStr,
      'vendor_id': _selectedVendor!['vendor_id'],
      'vendor_name': sellerName,
      'vendor_tin': sellerTin,
      'bill_no': _billNoCtrl.text.trim(),
      'fs_no': _fsNoCtrl.text.trim(),
      'item_name': _itemNameCtrl.text.trim(),
      'amount': amt,
      'vat_type': _vatType,
      'vat_amount': _vatAmount,
      'wht_rate': _whtRate,
      'wht_amount': _whtAmount,
      'total_amount': _netPayable,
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
      'qr_payload': qrPayload,
      'saved_until': savedUntil,
    };

    final db = await _dbHelper.database;
    await db.insert('purchases', record);

    _billNoCtrl.clear();
    _fsNoCtrl.clear();
    _itemNameCtrl.clear();
    _amountCtrl.clear();
    _drAmt1Ctrl.text = '0';
    _drAmt2Ctrl.text = '0';
    _drAmt3Ctrl.text = '0';
    _crAmt1Ctrl.text = '0';
    _crAmt2Ctrl.text = '0';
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
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    String dateStr = '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';
    final journalRows = _buildLiveJournalRows();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Purchases & Receiving Inventory (ግዢ)'),
        backgroundColor: Colors.indigo.shade700,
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
                              value: _selectedVendor,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Vendor Name & ID *',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              items: _vendors
                                  .map((v) => DropdownMenuItem(
                                        value: v,
                                        child: Text('${v['vendor_id']} - ${v['name']}', style: const TextStyle(fontSize: 13)),
                                      ))
                                  .toList(),
                              onChanged: (val) {
                                setState(() {
                                  _selectedVendor = val;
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
                            icon: const Icon(Icons.add_business, color: Colors.indigo),
                            tooltip: 'Quick Add Vendor',
                            onPressed: _showQuickAddVendorDialog,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _billNoCtrl,
                              decoration: const InputDecoration(labelText: 'Bill & Receipt No *', border: OutlineInputBorder(), isDense: true),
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
                        decoration: const InputDecoration(labelText: 'Item Name / Expense Description *', border: OutlineInputBorder(), isDense: true),
                        validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _amountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Purchase Amount (ETB) *', border: OutlineInputBorder(), isDense: true),
                        onChanged: (_) => _recalculate(),
                        validator: (v) => double.tryParse(v ?? '') == null ? 'Enter valid amount' : null,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _vatType,
                              decoration: const InputDecoration(labelText: 'Input VAT Option', border: OutlineInputBorder(), isDense: true),
                              items: ['15%', '0%', 'VAT Exempt']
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
                      const Text('Linked Chart of Accounts (3 Debit + 2 Credit)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.indigo)),
                      const SizedBox(height: 8),
                      _coaLineRow('Dr Account 1 (Inventory / Expense)', _drAcc1, (v) => setState(() => _drAcc1 = v), _drAmt1Ctrl, Colors.blue.shade800),
                      _coaLineRow('Dr Account 2 (VAT Receivable)', _drAcc2, (v) => setState(() => _drAcc2 = v), _drAmt2Ctrl, Colors.blue.shade800),
                      _coaLineRow('Dr Account 3 (WHT Receivable)', _drAcc3, (v) => setState(() => _drAcc3 = v), _drAmt3Ctrl, Colors.blue.shade800),
                      _coaLineRow('Cr Account 1 (A/P or N/P)', _crAcc1, (v) => setState(() => _crAcc1 = v), _crAmt1Ctrl, Colors.deepOrange.shade800),
                      _coaLineRow('Cr Account 2 (Cash / Bank)', _crAcc2, (v) => setState(() => _crAcc2 = v), _crAmt2Ctrl, Colors.deepOrange.shade800),
                      const Divider(),
                      Text('Input VAT: ${_vatAmount.toStringAsFixed(2)} ETB | WHT: ${_whtAmount.toStringAsFixed(2)} ETB | Net Payable: ${_netPayable.toStringAsFixed(2)} ETB',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo.shade700, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 12)),
                          onPressed: _savePurchase,
                          icon: const Icon(Icons.qr_code_2),
                          label: const Text('Post Purchase Bill & Generate QR Receipt'),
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
                          decoration: BoxDecoration(color: Colors.indigo.shade50),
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
              child: Text('Posted Purchase Bills (Tap QR Icon for Receipt)', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 6),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _purchaseList.length,
              itemBuilder: (ctx, i) {
                final p = _purchaseList[i];
                return Card(
                  child: ListTile(
                    title: Text('${p['vendor_name']} | Bill: ${p['bill_no']} | FS: ${p['fs_no']}'),
                    subtitle: Text('Date: ${p['date']} | Purch: ${p['amount']} | InVAT: ${(p['vat_amount'] as num).toStringAsFixed(2)}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.qr_code, color: Colors.indigo),
                      onPressed: () => _showQrReceiptDialog(p),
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

