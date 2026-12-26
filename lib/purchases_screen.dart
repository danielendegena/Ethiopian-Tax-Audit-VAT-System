import 'package:flutter/material.dart';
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
  List<Map<String, dynamic>> _purchasesList = [];

  Map<String, dynamic>? _selectedVendor;
  DateTime _selectedDate = DateTime.now();

  final TextEditingController _billNoCtrl = TextEditingController();
  final TextEditingController _receiptNoCtrl = TextEditingController();
  final TextEditingController _itemDescCtrl = TextEditingController();
  final TextEditingController _amountCtrl = TextEditingController();

  String _vatType = 'Standard 15%';
  String _whtType = '3% WHT (TIN Provided)';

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
  double _netPayable = 0.0;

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
    _vendors = await db.query('vendors', where: 'company_id = ?', whereArgs: [compId], orderBy: 'name ASC');
    _coa = await db.query('chart_of_accounts', where: 'company_id = ?', whereArgs: [compId], orderBy: 'account_id ASC');
    _purchasesList = await db.query('purchases', where: 'company_id = ?', whereArgs: [compId], orderBy: 'id DESC');

    if (_vendors.isNotEmpty) {
      if (_selectedVendor == null || !_vendors.any((v) => v['id'] == _selectedVendor!['id'])) {
        _selectedVendor = _vendors.first;
      }
    } else {
      _selectedVendor = null;
    }
    setState(() {});
  }

  void _recalculate() {
    double amt = double.tryParse(_amountCtrl.text) ?? 0.0;
    double vat = (_vatType == 'Standard 15%') ? amt * 0.15 : 0.0;

    double whtRate = 0.0;
    if (_whtType.startsWith('3%')) {
      whtRate = 0.03;
    } else if (_whtType.startsWith('30%')) {
      whtRate = 0.30;
    }

    double wht = amt * whtRate;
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
    final begBalCtrl = TextEditingController(text: '0');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Quick Add Vendor (Maintain Format)'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: vidCtrl, decoration: const InputDecoration(labelText: 'Vendor ID *', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Vendor Name *', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: tinCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Vendor TIN No (Optional)', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: vatCtrl, decoration: const InputDecoration(labelText: 'VAT Registration No', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone No', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: emailCtrl, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email Address', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: addrCtrl, decoration: const InputDecoration(labelText: 'Address', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: begBalCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Beginning A/P Balance (ETB)', border: OutlineInputBorder(), isDense: true)),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo.shade700, foregroundColor: Colors.white),
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              final db = await _dbHelper.database;
              await db.insert('vendors', {
                'company_id': DatabaseHelper.currentCompanyId,
                'vendor_id': vidCtrl.text.trim(),
                'name': nameCtrl.text.trim(),
                'tin_no': tinCtrl.text.trim(),
                'vat_reg_no': vatCtrl.text.trim(),
                'phone_no': phoneCtrl.text.trim(),
                'email': emailCtrl.text.trim(),
                'address': addrCtrl.text.trim(),
                'beginning_balance': double.tryParse(begBalCtrl.text) ?? 0.0,
                'wht_rate': tinCtrl.text.trim().isEmpty ? 0.30 : 0.03,
              });
              if (mounted) Navigator.pop(ctx);
              await _loadData();
            },
            child: const Text('Save Vendor'),
          ),
        ],
      ),
    );
  }
  Future<void> _savePurchase() async {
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

    await db.insert('purchases', {
      'company_id': compId,
      'date': dateStr,
      'bill_no': _billNoCtrl.text.trim(),
      'receipt_no': _receiptNoCtrl.text.trim(),
      'vendor_id': _selectedVendor?['vendor_id'] ?? '',
      'vendor_name': _selectedVendor?['name'] ?? 'Cash Supplier',
      'vendor_tin': _selectedVendor?['tin_no'] ?? '',
      'item_description': _itemDescCtrl.text.trim(),
      'vat_type': _vatType,
      'wht_type': _whtType,
      'amount': amt,
      'vat_amount': _vatAmount,
      'wht_amount': _whtAmount,
      'net_payable': _netPayable,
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
        'ref_no': _billNoCtrl.text.trim(),
        'source_doc': 'Vendor Bill / Receipt #${_receiptNoCtrl.text.trim()}',
        'account_id': parts.first.trim(),
        'account_name': parts.length > 1 ? parts[1].trim() : accStr,
        'description': 'Purchase from ${_selectedVendor?['name'] ?? 'Vendor'} - ${_itemDescCtrl.text.trim()}',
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

    _billNoCtrl.clear();
    _receiptNoCtrl.clear();
    _itemDescCtrl.clear();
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
        const SnackBar(content: Text('የግዢ ሰነድና 7ቱ Accounts በትክክል ተመዝግበዋል!'), backgroundColor: Colors.green),
      );
    }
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
        title: const Text('Purchases / Receive Inventory (7 Accounts)'),
        backgroundColor: Colors.indigo.shade700,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.print),
            tooltip: 'Print Purchases Register',
            onPressed: () {
              ExportService.exportAndPrintPdf(
                company: _company,
                reportTitle: 'PURCHASES & INPUT VAT REGISTER',
                periodLabel: 'As of $dateStr',
                lines: _purchasesList
                    .map((p) => ReportExportLine(
                          label: '${p['date']} | Bill:${p['bill_no']} Rec:${p['receipt_no']} - ${p['vendor_name']} (InVAT: ${(p['vat_amount'] as num).toStringAsFixed(2)})',
                          amount: (p['amount'] as num).toDouble(),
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
                reportTitle: 'PURCHASES & INPUT VAT REGISTER',
                periodLabel: 'As of $dateStr',
                lines: _purchasesList
                    .map((p) => ReportExportLine(
                          label: '${p['date']} | Bill:${p['bill_no']} | Rec:${p['receipt_no']} | ${p['vendor_name']} | TIN:${p['vendor_tin']} | InVAT:${p['vat_amount']} | WHT:${p['wht_amount']}',
                          amount: (p['amount'] as num).toDouble(),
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
                              value: _vendors.contains(_selectedVendor) ? _selectedVendor : null,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Select Vendor (From Maintain) *',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              items: _vendors
                                  .map((v) => DropdownMenuItem(
                                        value: v,
                                        child: Text('${v['vendor_id']} - ${v['name']} (TIN: ${v['tin_no']})', style: const TextStyle(fontSize: 12.5)),
                                      ))
                                  .toList(),
                              onChanged: (val) {
                                setState(() {
                                  _selectedVendor = val;
                                  if ((val?['tin_no'] ?? '').toString().trim().isEmpty) {
                                    _whtType = '30% WHT (No TIN Provided)';
                                  } else {
                                    _whtType = '3% WHT (TIN Provided)';
                                  }
                                  _recalculate();
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton.filled(
                            style: IconButton.styleFrom(backgroundColor: Colors.indigo.shade700),
                            onPressed: _showQuickAddVendorDialog,
                            icon: const Icon(Icons.store, color: Colors.white),
                            tooltip: 'Quick Add Vendor',
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: Text('Bill Date: $dateStr', style: const TextStyle(fontWeight: FontWeight.bold))),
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
                              controller: _billNoCtrl,
                              decoration: const InputDecoration(labelText: 'Vendor Bill / Ref No *', border: OutlineInputBorder(), isDense: true),
                              validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextFormField(
                              controller: _receiptNoCtrl,
                              decoration: const InputDecoration(labelText: 'Official Receipt / FS No *', border: OutlineInputBorder(), isDense: true),
                              validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _itemDescCtrl,
                        decoration: const InputDecoration(labelText: 'Purchased Item / Expense Description *', border: OutlineInputBorder(), isDense: true),
                        validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _vatType,
                              decoration: const InputDecoration(labelText: 'Input VAT Type', border: OutlineInputBorder(), isDense: true),
                              items: const [
                                DropdownMenuItem(value: 'Standard 15%', child: Text('Standard 15% Input VAT')),
                                DropdownMenuItem(value: 'Zero-Rated 0%', child: Text('Zero-Rated 0%')),
                                DropdownMenuItem(value: 'Exempt', child: Text('VAT Exempt / No Receipt')),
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
                            child: DropdownButtonFormField<String>(
                              value: _whtType,
                              isExpanded: true,
                              decoration: const InputDecoration(labelText: 'Withholding Tax (WHT)', border: OutlineInputBorder(), isDense: true),
                              items: const [
                                DropdownMenuItem(value: '3% WHT (TIN Provided)', child: Text('3% WHT (TIN Provided)', style: TextStyle(fontSize: 12))),
                                DropdownMenuItem(value: '30% WHT (No TIN Provided)', child: Text('30% WHT (No TIN)', style: TextStyle(fontSize: 12))),
                                DropdownMenuItem(value: '0% No WHT', child: Text('0% No WHT', style: TextStyle(fontSize: 12))),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  _whtType = v;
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
                        decoration: const InputDecoration(labelText: 'Purchase Amount Before VAT (ETB) *', border: OutlineInputBorder(), isDense: true),
                        onChanged: (_) => _recalculate(),
                        validator: (v) => (double.tryParse(v ?? '') ?? 0) <= 0 ? 'Enter amount' : null,
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: Colors.indigo.shade50, borderRadius: BorderRadius.circular(8)),
                        child: Column(
                          children: [
                            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Input VAT (15%):'), Text('${_vatAmount.toStringAsFixed(2)} ETB')]),
                            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Less: WHT Payable to MoR:'), Text('- ${_whtAmount.toStringAsFixed(2)} ETB')]),
                            const Divider(),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Net Cash / A/P Payable to Vendor:', style: TextStyle(fontWeight: FontWeight.bold)),
                                Text('${_netPayable.toStringAsFixed(2)} ETB', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.indigo)),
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
                      _accountRow(label: '1. Debit Account (Inventory / Expense / Asset)', selectedValue: _drAcc1, amtCtrl: _drAmt1Ctrl, onChanged: (v) => setState(() => _drAcc1 = v)),
                      _accountRow(label: '2. Debit Account (15% Input VAT Receivable)', selectedValue: _drAcc2, amtCtrl: _drAmt2Ctrl, onChanged: (v) => setState(() => _drAcc2 = v)),
                      _accountRow(label: '3. Debit Account (Freight / Customs Duty)', selectedValue: _drAcc3, amtCtrl: _drAmt3Ctrl, onChanged: (v) => setState(() => _drAcc3 = v)),
                      const Divider(),
                      _accountRow(label: '4. Credit Account (Cash / Bank / A/P)', selectedValue: _crAcc1, amtCtrl: _crAmt1Ctrl, onChanged: (v) => setState(() => _crAcc1 = v)),
                      _accountRow(label: '5. Credit Account (3% / 30% WHT Payable)', selectedValue: _crAcc2, amtCtrl: _crAmt2Ctrl, onChanged: (v) => setState(() => _crAcc2 = v)),
                      _accountRow(label: '6. Credit Account (Purchase Discount)', selectedValue: _crAcc3, amtCtrl: _crAmt3Ctrl, onChanged: (v) => setState(() => _crAcc3 = v)),
                      _accountRow(label: '7. Credit Account (Other Accruals)', selectedValue: _crAcc4, amtCtrl: _crAmt4Ctrl, onChanged: (v) => setState(() => _crAcc4 = v)),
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
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo.shade700, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 12)),
                          onPressed: _savePurchase,
                          icon: const Icon(Icons.save),
                          label: const Text('Post Vendor Bill & 7 COA Entries'),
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
              child: Text('Posted Vendor Bills & Purchases', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 6),
            ..._purchasesList.map((p) => Card(
                  child: ListTile(
                    dense: true,
                    title: Text('${p['bill_no']} - ${p['vendor_name']} (Rec: ${p['receipt_no']})', style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('${p['date']} | Amt: ${p['amount']} | InVAT: ${p['vat_amount']} | WHT: ${p['wht_amount']}'),
                    trailing: Text(
                      '${(p['net_payable'] as num).toStringAsFixed(2)} ETB',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.indigo),
                    ),
                  ),
                )),
          ],
        ),
      ),
    );
  }
}



            
                  
                      

      

  

  
  
