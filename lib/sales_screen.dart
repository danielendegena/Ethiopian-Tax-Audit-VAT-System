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
    int compId = DatabaseHelper.currentCompanyId;

    final compRows = await db.query('company', where: 'id = ?', whereArgs: [compId], limit: 1);
    _company = compRows.isNotEmpty ? compRows.first : null;
    _customers = await db.query('customers', where: 'company_id = ?', whereArgs: [compId], orderBy: 'name ASC');
    _coa = await db.query('chart_of_accounts', where: 'company_id = ?', whereArgs: [compId], orderBy: 'account_id ASC');
    _salesList = await db.query('sales', where: 'company_id = ?', whereArgs: [compId], orderBy: 'id DESC');

    if (_customers.isNotEmpty) {
      if (_selectedCustomer == null || !_customers.any((c) => c['id'] == _selectedCustomer!['id'])) {
        _selectedCustomer = _customers.first;
        _whtRate = (_selectedCustomer!['wht_rate'] as num?)?.toDouble() ?? 0.03;
      }
    } else {
      _selectedCustomer = null;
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
                TextField(controller: begBalCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Beginning A/R Balance (ETB)', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                DropdownButtonFormField<double>(
                  value: whtRate,
                  decoration: const InputDecoration(labelText: 'WHT Rate', border: OutlineInputBorder(), isDense: true),
                  items: const [
                    DropdownMenuItem(value: 0.03, child: Text('3% Withholding Tax')),
                    DropdownMenuItem(value: 0.0, child: Text('0% Exempt')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDState(() => whtRate = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.teal.shade700, foregroundColor: Colors.white),
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty || tinCtrl.text.trim().isEmpty) return;
                final db = await _dbHelper.database;
                await db.insert('customers', {
                  'company_id': DatabaseHelper.currentCompanyId,
                  'customer_id': cidCtrl.text.trim(),
                  'name': nameCtrl.text.trim(),
                  'tin_no': tinCtrl.text.trim(),
                  'vat_reg_no': vatCtrl.text.trim(),
                  'phone_no': phoneCtrl.text.trim(),
                  'email': emailCtrl.text.trim(),
                  'address': addrCtrl.text.trim(),
                  'beginning_balance': double.tryParse(begBalCtrl.text) ?? 0.0,
                  'wht_rate': whtRate,
                });
                if (mounted) Navigator.pop(ctx);
                await _loadData();
              },
              child: const Text('Save Customer'),
            ),
          ],
        ),
      ),
    );
    }
    Future<void> _saveSale() async {
    if (!_formKey.currentState!.validate()) return;

    double amt = double.tryParse(_amountCtrl.text) ?? 0.0;
    double d1 = double.tryParse(_drAmt1Ctrl.text) ?? 0.0;
    double d2 = double.tryParse(_drAmt2Ctrl.text) ?? 0.0;
    double d3 = double.tryParse(_drAmt3Ctrl.text) ?? 0.0;
    double c1 = double.tryParse(_crAmt1Ctrl.text) ?? 0.0;
    double c2 = double.tryParse(_crAmt2Ctrl.text) ?? 0.0;
    double c3 = double.tryParse(_crAmt3Ctrl.text) ?? 0.0;
    double c4 = double.tryParse(_crAmt4Ctrl.text) ?? 0.0;

    double totalDr = d1 + d2 + d3;
    double totalCr = c1 + c2 + c3 + c4;

    if ((totalDr > 0 || totalCr > 0) && (totalDr - totalCr).abs() > 0.01) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('የ7ቱ Accounts ድምር እኩል አይደለም! Total Debit (${totalDr.toStringAsFixed(2)}) != Total Credit (${totalCr.toStringAsFixed(2)})'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    String dateStr = '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';

    final db = await _dbHelper.database;
    int compId = DatabaseHelper.currentCompanyId;

    await db.insert('sales', {
      'company_id': compId,
      'date': dateStr,
      'invoice_no': _invoiceCtrl.text.trim(),
      'fs_no': _fsNoCtrl.text.trim(),
      'customer_id': _selectedCustomer?['customer_id'] ?? '',
      'customer_name': _selectedCustomer?['name'] ?? 'Walk-in Customer',
      'customer_tin': _selectedCustomer?['tin_no'] ?? '',
      'item_name': _itemNameCtrl.text.trim(),
      'vat_type': _vatType,
      'amount': amt,
      'vat_amount': _vatAmount,
      'wht_amount': _whtAmount,
      'net_receivable': _netReceivable,
      'dr_acc_1': _drAcc1 ?? '',
      'dr_amt_1': d1,
      'dr_acc_2': _drAcc2 ?? '',
      'dr_amt_2': d2,
      'dr_acc_3': _drAcc3 ?? '',
      'dr_amt_3': d3,
      'cr_acc_1': _crAcc1 ?? '',
      'cr_amt_1': c1,
      'cr_acc_2': _crAcc2 ?? '',
      'cr_amt_2': c2,
      'cr_acc_3': _crAcc3 ?? '',
      'cr_amt_3': c3,
      'cr_acc_4': _crAcc4 ?? '',
      'cr_amt_4': c4,
    });

    Future<void> postLine(String? accStr, double dr, double cr) async {
      if (accStr == null || accStr.isEmpty || (dr == 0 && cr == 0)) return;
      final parts = accStr.split(' - ');
      await db.insert('journal_entries', {
        'company_id': compId,
        'date': dateStr,
        'ref_no': _invoiceCtrl.text.trim(),
        'source_doc': 'Sales Invoice / FS #${_fsNoCtrl.text.trim()}',
        'account_id': parts.first.trim(),
        'account_name': parts.length > 1 ? parts[1].trim() : accStr,
        'description': 'Sale to ${_selectedCustomer?['name'] ?? 'Customer'} - ${_itemNameCtrl.text.trim()}',
        'debit': dr,
        'credit': cr,
      });
    }

    await postLine(_drAcc1, d1, 0);
    await postLine(_drAcc2, d2, 0);
    await postLine(_drAcc3, d3, 0);
    await postLine(_crAcc1, 0, c1);
    await postLine(_crAcc2, 0, c2);
    await postLine(_crAcc3, 0, c3);
    await postLine(_crAcc4, 0, c4);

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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('የሽያጭ ደረሰኝና 7ቱ Accounts በትክክል ተመዝግበዋል!'), backgroundColor: Colors.green),
      );
    }
  }

  void _showQrInvoiceDialog(Map<String, dynamic> sale) {
    String qrData = 'SELLER:${_company?['name'] ?? ''}|TIN:${_company?['tin_no'] ?? ''}|INV:${sale['invoice_no']}|FS:${sale['fs_no']}|BUYER:${sale['customer_name']}|BTIN:${sale['customer_tin']}|AMT:${sale['amount']}|VAT:${sale['vat_amount']}|WHT:${sale['wht_amount']}|DATE:${sale['date']}';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('E-Invoice QR: ${sale['invoice_no']}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 190,
              height: 190,
              child: QrImageView(data: qrData, version: QrVersions.auto, size: 190),
            ),
            const SizedBox(height: 8),
            Text('Customer: ${sale['customer_name']} (TIN: ${sale['customer_tin']})', style: const TextStyle(fontSize: 12)),
            Text('FS No: ${sale['fs_no']} | Net: ${(sale['net_receivable'] as num).toStringAsFixed(2)} ETB', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }
    Widget _accountRow({
    required String label,
    required String? selectedValue,
    required TextEditingController amtCtrl,
    required ValueChanged<String?> onChanged,
  }) {
    final coaItems = _coa.map((a) => '${a['account_id']} - ${a['account_name']}').toList();

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: DropdownButtonFormField<String>(
              value: coaItems.contains(selectedValue) ? selectedValue : null,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: label,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              items: [
                const DropdownMenuItem<String>(value: null, child: Text('-- Select COA Account --', style: TextStyle(fontSize: 11.5, color: Colors.grey))),
                ...coaItems.map((str) => DropdownMenuItem(value: str, child: Text(str, style: const TextStyle(fontSize: 11.5)))),
              ],
              onChanged: onChanged,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: TextField(
              controller: amtCtrl,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Amount',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    String dateStr = '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';

    double totalDr = (double.tryParse(_drAmt1Ctrl.text) ?? 0) +
        (double.tryParse(_drAmt2Ctrl.text) ?? 0) +
        (double.tryParse(_drAmt3Ctrl.text) ?? 0);
    double totalCr = (double.tryParse(_crAmt1Ctrl.text) ?? 0) +
        (double.tryParse(_crAmt2Ctrl.text) ?? 0) +
        (double.tryParse(_crAmt3Ctrl.text) ?? 0) +
        (double.tryParse(_crAmt4Ctrl.text) ?? 0);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sales / Invoicing (7 Accounts)'),
        backgroundColor: Colors.teal.shade700,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.print),
            tooltip: 'Print Sales Register',
            onPressed: () {
              ExportService.exportAndPrintPdf(
                company: _company,
                reportTitle: 'SALES & OUTPUT VAT REGISTER',
                periodLabel: 'As of $dateStr',
                lines: _salesList
                    .map((s) => ReportExportLine(
                          label: '${s['date']} | Inv:${s['invoice_no']} FS:${s['fs_no']} - ${s['customer_name']} (VAT: ${(s['vat_amount'] as num).toStringAsFixed(2)})',
                          amount: (s['amount'] as num).toDouble(),
                        ))
                    .toList(),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.table_view),
            tooltip: 'Export Excel',
            onPressed: () {
              ExportService.exportToExcel(
                company: _company,
                reportTitle: 'SALES & OUTPUT VAT REGISTER',
                periodLabel: 'As of $dateStr',
                lines: _salesList
                    .map((s) => ReportExportLine(
                          label: '${s['date']} | Inv:${s['invoice_no']} | FS:${s['fs_no']} | ${s['customer_name']} | TIN:${s['customer_tin']} | VAT:${s['vat_amount']} | WHT:${s['wht_amount']}',
                          amount: (s['amount'] as num).toDouble(),
                        ))
                    .toList(),
              );
            },
          ),
        ],
      ),
            body: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Card(
              elevation: 3,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<Map<String, dynamic>>(
                              value: _customers.contains(_selectedCustomer) ? _selectedCustomer : null,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Select Customer (From Maintain) *',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              items: _customers
                                  .map((c) => DropdownMenuItem(
                                        value: c,
                                        child: Text('${c['customer_id']} - ${c['name']} (TIN: ${c['tin_no']})', style: const TextStyle(fontSize: 12.5)),
                                      ))
                                  .toList(),
                              onChanged: (val) {
                                setState(() {
                                  _selectedCustomer = val;
                                  _whtRate = (val?['wht_rate'] as num?)?.toDouble() ?? 0.03;
                                  _recalculate();
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton.filled(
                            style: IconButton.styleFrom(backgroundColor: Colors.teal.shade700),
                            onPressed: _showQuickAddCustomerDialog,
                            icon: const Icon(Icons.person_add, color: Colors.white),
                            tooltip: 'Quick Add Customer',
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: Text('Invoice Date: $dateStr', style: const TextStyle(fontWeight: FontWeight.bold))),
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
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _invoiceCtrl,
                              decoration: const InputDecoration(labelText: 'Sales Invoice No *', border: OutlineInputBorder(), isDense: true),
                              validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextFormField(
                              controller: _fsNoCtrl,
                              decoration: const InputDecoration(labelText: 'Cash Register FS No *', border: OutlineInputBorder(), isDense: true),
                              validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _itemNameCtrl,
                        decoration: const InputDecoration(labelText: 'Item / Service Description *', border: OutlineInputBorder(), isDense: true),
                        validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _vatType,
                              decoration: const InputDecoration(labelText: 'VAT Category', border: OutlineInputBorder(), isDense: true),
                              items: const [
                                DropdownMenuItem(value: 'Standard 15%', child: Text('Standard 15% VAT')),
                                DropdownMenuItem(value: 'Zero-Rated 0%', child: Text('Zero-Rated 0% (Export)')),
                                DropdownMenuItem(value: 'Exempt', child: Text('VAT Exempt')),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  _vatType = v;
                                  _recalculate();
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<double>(
                              value: _whtRate,
                              decoration: const InputDecoration(labelText: 'WHT Receivable', border: OutlineInputBorder(), isDense: true),
                              items: const [
                                DropdownMenuItem(value: 0.03, child: Text('3% WHT Deducted')),
                                DropdownMenuItem(value: 0.0, child: Text('0% No WHT')),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  _whtRate = v;
                                  _recalculate();
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _amountCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Sales Amount Before VAT (ETB) *', border: OutlineInputBorder(), isDense: true),
                        onChanged: (_) => _recalculate(),
                        validator: (v) => (double.tryParse(v ?? '') ?? 0) <= 0 ? 'Enter amount' : null,
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: Colors.teal.shade50, borderRadius: BorderRadius.circular(8)),
                        child: Column(
                          children: [
                            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Output VAT (15%):'), Text('${_vatAmount.toStringAsFixed(2)} ETB')]),
                            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Less: 3% WHT Receivable:'), Text('- ${_whtAmount.toStringAsFixed(2)} ETB')]),
                            const Divider(),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Net Cash / A/R Receivable:', style: TextStyle(fontWeight: FontWeight.bold)),
                                Text('${_netReceivable.toStringAsFixed(2)} ETB', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.teal)),
                              ],
                            ),
                          ],
                        ),
                      ),
                                            const Divider(height: 22),
                      const Text(
                        '7 ACCOUNTS LINKED TO CHART OF ACCOUNTS (3 DEBITS + 4 CREDITS)',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF004D40)),
                      ),
                      const SizedBox(height: 8),
                      _accountRow(label: '1. Debit Account (Cash / Bank / A/R)', selectedValue: _drAcc1, amtCtrl: _drAmt1Ctrl, onChanged: (v) => setState(() => _drAcc1 = v)),
                      _accountRow(label: '2. Debit Account (3% WHT Receivable)', selectedValue: _drAcc2, amtCtrl: _drAmt2Ctrl, onChanged: (v) => setState(() => _drAcc2 = v)),
                      _accountRow(label: '3. Debit Account (COGS / Discount)', selectedValue: _drAcc3, amtCtrl: _drAmt3Ctrl, onChanged: (v) => setState(() => _drAcc3 = v)),
                      const Divider(),
                      _accountRow(label: '4. Credit Account (Sales Revenue)', selectedValue: _crAcc1, amtCtrl: _crAmt1Ctrl, onChanged: (v) => setState(() => _crAcc1 = v)),
                      _accountRow(label: '5. Credit Account (15% Output VAT)', selectedValue: _crAcc2, amtCtrl: _crAmt2Ctrl, onChanged: (v) => setState(() => _crAcc2 = v)),
                      _accountRow(label: '6. Credit Account (Inventory Reduction)', selectedValue: _crAcc3, amtCtrl: _crAmt3Ctrl, onChanged: (v) => setState(() => _crAcc3 = v)),
                      _accountRow(label: '7. Credit Account (Other Income / Freight)', selectedValue: _crAcc4, amtCtrl: _crAmt4Ctrl, onChanged: (v) => setState(() => _crAcc4 = v)),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: (totalDr - totalCr).abs() < 0.01 ? Colors.green.shade50 : Colors.red.shade50,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Total Dr: ${totalDr.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                            Text('Total Cr: ${totalCr.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.teal.shade700, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 12)),
                          onPressed: _saveSale,
                          icon: const Icon(Icons.save),
                          label: const Text('Post Sales Invoice & 7 COA Entries'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
                        const SizedBox(height: 12),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('Posted Sales Invoices (Tap QR for E-Invoice)', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 6),
            ..._salesList.map((s) => Card(
                  child: ListTile(
                    dense: true,
                    title: Text('${s['invoice_no']} - ${s['customer_name']} (FS: ${s['fs_no']})', style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('${s['date']} | Amt: ${s['amount']} | VAT: ${s['vat_amount']} | WHT: ${s['wht_amount']}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.qr_code_2, color: Color(0xFF004D40)),
                      onPressed: () => _showQrInvoiceDialog(s),
                    ),
                  ),
                )),
          ],
        ),
      ),
    );
  }
}
