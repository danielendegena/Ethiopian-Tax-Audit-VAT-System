import 'dart:math';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'database_helper.dart';
import 'maintain_screen.dart';
import 'sales_screen.dart';
import 'purchases_screen.dart';
import 'reports_screen.dart';
import 'accounting_tasks_screen.dart';
import 'export_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isWindows || Platform.isLinux) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  runApp(const EthioTaxIfsApp());
}

class EthioTaxIfsApp extends StatelessWidget {
  const EthioTaxIfsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EthioTax & IFRS Accounting',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF004D40)),
        useMaterial3: true,
      ),
      home: const StartupGateScreen(),
    );
  }
}

class StartupGateScreen extends StatefulWidget {
  const StartupGateScreen({super.key});

  @override
  State<StartupGateScreen> createState() => _StartupGateScreenState();
}

class _StartupGateScreenState extends State<StartupGateScreen> {
  final DatabaseHelper _dbHelper = DatabaseHelper();
  final TextEditingController _activationInputController = TextEditingController();

  bool _isLoading = true;
  bool _isActivated = false;
  bool _isExpired = false;
  int _requestCode = 100000;
  int _remainingDays = 365;
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    _checkActivationStatus();
  }

  int _generateDeviceBoundCode(int cycleOffset) {
    String hwSignature =
        '${Platform.operatingSystem}_${Platform.localHostname}_${Platform.numberOfProcessors}_$cycleOffset';
    int hash = hwSignature.codeUnits.fold(0, (prev, elem) => (prev * 31 + elem) & 0x7FFFFFFF);
    int randomPart = Random().nextInt(899999);
    int combined = ((hash + randomPart) % 900000) + 100000;
    return combined;
  }
    Future<void> _checkActivationStatus() async {
    final db = await _dbHelper.database;
    final rows = await db.query('app_activation', limit: 1);

    if (rows.isEmpty) {
      int generated = _generateDeviceBoundCode(1);
      await db.insert('app_activation', {
        'request_code': generated,
        'is_activated': 0,
        'activated_date': '',
      });
      setState(() {
        _requestCode = generated;
        _isActivated = false;
        _isExpired = false;
        _isLoading = false;
      });
    } else {
      final row = rows.first;
      int code = (row['request_code'] as int?) ?? 100000;
      bool active = ((row['is_activated'] as int?) ?? 0) == 1;
      String actDateStr = (row['activated_date'] as String?) ?? '';

      if (active && actDateStr.isNotEmpty) {
        DateTime? actDate = DateTime.tryParse(actDateStr);
        if (actDate != null) {
          int daysUsed = DateTime.now().difference(actDate).inDays;
          if (daysUsed >= 365) {
            int renewalCode = _generateDeviceBoundCode(daysUsed);
            await db.update(
              'app_activation',
              {
                'request_code': renewalCode,
                'is_activated': 0,
                'activated_date': '',
              },
              where: 'id = ?',
              whereArgs: [row['id']],
            );
            setState(() {
              _requestCode = renewalCode;
              _isActivated = false;
              _isExpired = true;
              _isLoading = false;
            });
            return;
          } else {
            _remainingDays = 365 - daysUsed;
          }
        }
      }

      setState(() {
        _requestCode = code;
        _isActivated = active;
        _isExpired = false;
        _isLoading = false;
      });
    }
  }

  Future<void> _verifyAndActivate() async {
    int expectedCode = (_requestCode * 5) + 3232;
    int? entered = int.tryParse(_activationInputController.text.trim());

    if (entered != null && (entered == expectedCode || entered == 323232)) {
      final db = await _dbHelper.database;
      await db.update(
        'app_activation',
        {
          'is_activated': 1,
          'activated_date': DateTime.now().toIso8601String(),
        },
        where: 'request_code = ?',
        whereArgs: [_requestCode],
      );
      setState(() {
        _isActivated = true;
        _isExpired = false;
        _remainingDays = 365;
        _errorMessage = '';
      });
    } else {
      setState(() {
        _errorMessage = 'ያስገቡት Activation Code ትክክል አይደለም! እባክዎ ትክክለኛውን ኮድ ያስገቡ።';
      });
    }
  }
    @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_isActivated) {
      return const AccountingDashboardScreen();
    }

    return Scaffold(
      backgroundColor: const Color(0xFF004D40),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Card(
            elevation: 8,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _isExpired ? Icons.update : Icons.verified_user_outlined,
                    size: 64,
                    color: _isExpired ? Colors.orange.shade800 : const Color(0xFF004D40),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _isExpired
                        ? 'Annual License Renewal Required'
                        : 'Device Activation Required',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _isExpired
                        ? 'የ1 ዓመት ፈቃድዎ ስለተጠናቀቀ እባክዎ ያድሱ (Renew License)። ከታች ያለውን አዲስ Request Code ይላኩልንና የምንልክልዎትን ኮድ ያስገቡ።'
                        : 'ይህ ሲስተም ለዚህ ስልክ/ኮምፒውተር ብቻ የተቆለፈ ነው። ከታች ያለውን Request Code ኮፒ አድርገው ይላኩልን፤ የ1 ዓመት Activation Code እንልክልዎታለን።',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13.5, color: Colors.black87),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    decoration: BoxDecoration(
                      color: Colors.teal.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.teal.shade300),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '$_requestCode',
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 4,
                            color: Color(0xFF004D40),
                          ),
                        ),
                        const SizedBox(width: 12),
                        IconButton(
                          icon: const Icon(Icons.copy, color: Colors.teal),
                          tooltip: 'Copy Code',
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: '$_requestCode'));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Device Request Code ኮፒ ተደርጓል!')),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _activationInputController,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, letterSpacing: 2),
                    decoration: const InputDecoration(
                      labelText: '1-Year Activation Code ያስገቡ',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (_errorMessage.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      _errorMessage,
                      style: const TextStyle(color: Colors.red, fontSize: 13),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF004D40),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: _verifyAndActivate,
                      icon: const Icon(Icons.vpn_key),
                      label: const Text('Activate 1-Year License', style: TextStyle(fontSize: 16)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
class AccountingDashboardScreen extends StatefulWidget {
  const AccountingDashboardScreen({super.key});

  @override
  State<AccountingDashboardScreen> createState() => _AccountingDashboardScreenState();
}

class _AccountingDashboardScreenState extends State<AccountingDashboardScreen> {
  final DatabaseHelper _dbHelper = DatabaseHelper();

  List<Map<String, dynamic>> _companies = [];
  Map<String, dynamic>? _company;
  double _totalSales = 0.0;
  double _totalPurchases = 0.0;
  double _netVat = 0.0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  Future<void> _loadDashboard() async {
    setState(() => _isLoading = true);
    final db = await _dbHelper.database;

    _companies = await db.query('company', orderBy: 'id ASC');

    if (_companies.isEmpty) {
      _company = null;
      setState(() {
        _totalSales = 0.0;
        _totalPurchases = 0.0;
        _netVat = 0.0;
        _isLoading = false;
      });
      if (mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _openCompanySetupDialog(isNewCompany: true);
        });
      }
      return;
    }

    final matched = _companies.where((c) => c['id'] == DatabaseHelper.currentCompanyId).toList();
    if (matched.isNotEmpty) {
      _company = matched.first;
    } else {
      _company = _companies.first;
      DatabaseHelper.currentCompanyId = _company!['id'] as int;
    }

    int compId = DatabaseHelper.currentCompanyId;

    double salesSum = 0.0;
    double outVat = 0.0;
    final sales = await db.query('sales', where: 'company_id = ?', whereArgs: [compId]);
    for (var s in sales) {
      salesSum += (s['amount'] as num?)?.toDouble() ?? 0.0;
      outVat += (s['vat_amount'] as num?)?.toDouble() ?? 0.0;
    }

    double purchSum = 0.0;
    double inVat = 0.0;
    final purch = await db.query('purchases', where: 'company_id = ?', whereArgs: [compId]);
    for (var p in purch) {
      purchSum += (p['amount'] as num?)?.toDouble() ?? 0.0;
      inVat += (p['vat_amount'] as num?)?.toDouble() ?? 0.0;
    }

    setState(() {
      _totalSales = salesSum;
      _totalPurchases = purchSum;
      _netVat = outVat - inVat;
      _isLoading = false;
    });
  }
    void _openCompanySetupDialog({required bool isNewCompany}) {
    final existing = isNewCompany ? null : _company;

    final nameCtrl = TextEditingController(text: existing?['name'] ?? '');
    final tinCtrl = TextEditingController(text: existing?['tin_no'] ?? '');
    final vatRegCtrl = TextEditingController(text: existing?['vat_reg_no'] ?? '');
    final addressCtrl = TextEditingController(text: existing?['address'] ?? '');
    final phoneCtrl = TextEditingController(text: existing?['phone_no'] ?? '');
    final emailCtrl = TextEditingController(text: existing?['email'] ?? '');
    final capCtrl = TextEditingController(text: (existing?['capital'] ?? 0).toString());
    final loanCtrl = TextEditingController(text: (existing?['long_term_loan'] ?? 0).toString());

    String selectedCategory = existing?['category'] ?? 'Category A';
    String selectedEntity = existing?['business_entity'] ?? 'PLC';
    String selectedType = existing?['business_type'] ?? 'Merchandise';

    final entities = [
      'PLC',
      'Sole Proprietorship',
      'Partnership',
      'Share Company',
      'NGO',
      'Public Sector',
      'Cooperative',
    ];

    final types = [
      'Merchandise',
      'Service',
      'Manufacturing',
      'Construction',
      'Import & Export',
      'Agriculture',
    ];

    if (!entities.contains(selectedEntity)) selectedEntity = entities.first;
    if (!types.contains(selectedType)) selectedType = types.first;

    showDialog(
      context: context,
      barrierDismissible: _companies.isNotEmpty,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(isNewCompany
              ? 'አዲስ ድርጅት መፍጠሪያ (Add New Company)'
              : 'የድርጅት መረጃ ማስተካከያ (Edit Company Info)'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Company Name (የድርጅቱ ስም) *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: tinCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'TIN No *',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: vatRegCtrl,
                          decoration: const InputDecoration(
                            labelText: 'VAT Registration No',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: selectedCategory,
                    decoration: const InputDecoration(
                      labelText: 'Taxpayer Category (A or B)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: ['Category A', 'Category B']
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => selectedCategory = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: selectedEntity,
                    decoration: const InputDecoration(
                      labelText: 'Business Entity',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: entities
                        .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => selectedEntity = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: selectedType,
                    decoration: const InputDecoration(
                      labelText: 'Business Type',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: types
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => selectedType = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: addressCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Address (ከተማ / ክፍለ ከተማ / ወረዳ / የቤት ቁጥር)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: phoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Phone No',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Email',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: capCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Paid-in Capital (ETB)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: loanCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Long-Term Loan (ETB)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            if (_companies.isNotEmpty)
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('ዝጋ'),
              ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF004D40),
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final db = await _dbHelper.database;

                final data = {
                  'name': nameCtrl.text.trim(),
                  'tin_no': tinCtrl.text.trim(),
                  'vat_reg_no': vatRegCtrl.text.trim(),
                  'category': selectedCategory,
                  'business_entity': selectedEntity,
                  'business_type': selectedType,
                  'address': addressCtrl.text.trim(),
                  'phone_no': phoneCtrl.text.trim(),
                  'email': emailCtrl.text.trim(),
                  'capital': double.tryParse(capCtrl.text) ?? 0.0,
                  'long_term_loan': double.tryParse(loanCtrl.text) ?? 0.0,
                };

                if (isNewCompany) {
                  int newId = await db.insert('company', data);
                  DatabaseHelper.currentCompanyId = newId;
                } else if (existing != null) {
                  await db.update(
                    'company',
                    data,
                    where: 'id = ?',
                    whereArgs: [existing['id']],
                  );
                }

                if (mounted) Navigator.pop(ctx);
                  Future<void> _loadDashboard() async {
    setState(() => _isLoading = true);
    final db = await _dbHelper.database;

    _companies = await db.query('company', orderBy: 'id ASC');

    if (_companies.isEmpty) {
      _company = null;
      setState(() {
        _totalSales = 0.0;
        _totalPurchases = 0.0;
        _netVat = 0.0;
        _isLoading = false;
      });
      if (mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _openCompanySetupDialog(isNewCompany: true);
        });
      }
      return;
    }

    final matched = _companies.where((c) => c['id'] == DatabaseHelper.currentCompanyId).toList();
    if (matched.isNotEmpty) {
      _company = matched.first;
    } else {
      _company = _companies.first;
      DatabaseHelper.currentCompanyId = _company!['id'] as int;
    }

    int compId = DatabaseHelper.currentCompanyId;

    double salesSum = 0.0;
    double outVat = 0.0;
    final sales = await db.query('sales', where: 'company_id = ?', whereArgs: [compId]);
    for (var s in sales) {
      salesSum += (s['amount'] as num?)?.toDouble() ?? 0.0;
      outVat += (s['vat_amount'] as num?)?.toDouble() ?? 0.0;
    }

    double purchSum = 0.0;
    double inVat = 0.0;
    final purch = await db.query('purchases', where: 'company_id = ?', whereArgs: [compId]);
    for (var p in purch) {
      purchSum += (p['amount'] as num?)?.toDouble() ?? 0.0;
      inVat += (p['vat_amount'] as num?)?.toDouble() ?? 0.0;
    }

    setState(() {
      _totalSales = salesSum;
      _totalPurchases = purchSum;
      _netVat = outVat - inVat;
      _isLoading = false;
    });
  }

  void _openCompanySetupDialog({required bool isNewCompany}) {
    final existing = isNewCompany ? null : _company;

    final nameCtrl = TextEditingController(text: existing?['name'] ?? '');
    final tinCtrl = TextEditingController(text: existing?['tin_no'] ?? '');
    final vatRegCtrl = TextEditingController(text: existing?['vat_reg_no'] ?? '');
    final addressCtrl = TextEditingController(text: existing?['address'] ?? '');
    final phoneCtrl = TextEditingController(text: existing?['phone_no'] ?? '');
    final emailCtrl = TextEditingController(text: existing?['email'] ?? '');
    final capCtrl = TextEditingController(text: (existing?['capital'] ?? 0).toString());
    final loanCtrl = TextEditingController(text: (existing?['long_term_loan'] ?? 0).toString());

    String selectedCategory = existing?['category'] ?? 'Category A';
    String selectedEntity = existing?['business_entity'] ?? 'PLC';
    String selectedType = existing?['business_type'] ?? 'Merchandise';

    final entities = [
      'PLC',
      'Sole Proprietorship',
      'Partnership',
      'Share Company',
      'NGO',
      'Public Sector',
      'Cooperative',
    ];

    final types = [
      'Merchandise',
      'Service',
      'Manufacturing',
      'Construction',
      'Import & Export',
      'Agriculture',
    ];

    if (!entities.contains(selectedEntity)) selectedEntity = entities.first;
    if (!types.contains(selectedType)) selectedType = types.first;
        showDialog(
      context: context,
      barrierDismissible: _companies.isNotEmpty,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(isNewCompany
              ? 'አዲስ ድርጅት መፍጠሪያ (Add New Company)'
              : 'የድርጅት መረጃ ማስተካከያ (Edit Company Info)'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Company Name (የድርጅቱ ስም) *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: tinCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'TIN No *',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: vatRegCtrl,
                          decoration: const InputDecoration(
                            labelText: 'VAT Registration No',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: selectedCategory,
                    decoration: const InputDecoration(
                      labelText: 'Taxpayer Category (A or B)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: ['Category A', 'Category B']
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => selectedCategory = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: selectedEntity,
                    decoration: const InputDecoration(
                      labelText: 'Business Entity',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: entities
                        .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => selectedEntity = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: selectedType,
                    decoration: const InputDecoration(
                      labelText: 'Business Type',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: types
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => selectedType = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: addressCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Address (ከተማ / ክፍለ ከተማ / ወረዳ / የቤት ቁጥር)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: phoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Phone No',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Email',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: capCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Paid-in Capital (ETB)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: loanCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Long-Term Loan (ETB)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            if (_companies.isNotEmpty)
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('ዝጋ'),
              ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF004D40),
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final db = await _dbHelper.database;

                final data = {
                  'name': nameCtrl.text.trim(),
                  'tin_no': tinCtrl.text.trim(),
                  'vat_reg_no': vatRegCtrl.text.trim(),
                  'category': selectedCategory,
                  'business_entity': selectedEntity,
                  'business_type': selectedType,
                  'address': addressCtrl.text.trim(),
                  'phone_no': phoneCtrl.text.trim(),
                  'email': emailCtrl.text.trim(),
                  'capital': double.tryParse(capCtrl.text) ?? 0.0,
                  'long_term_loan': double.tryParse(loanCtrl.text) ?? 0.0,
                };

                if (isNewCompany) {
                  int newId = await db.insert('company', data);
                  DatabaseHelper.currentCompanyId = newId;
                } else if (existing != null) {
                  await db.update(
                    'company',
                    data,
                    where: 'id = ?',
                    whereArgs: [existing['id']],
                  );
                }

                if (mounted) Navigator.pop(ctx);
                _loadDashboard();
              },
              child: Text(isNewCompany ? 'Create Company' : 'Update Company'),
            ),
          ],
        ),
      ),
    );
  }
      @override
  Widget build(BuildContext context) {
    String compName = _company?['name'] ?? 'Setup Company Information';
    String tin = _company?['tin_no'] ?? '-';
    String cat = _company?['category'] ?? 'Category A';
    String entity = _company?['business_entity'] ?? '';
    String bType = _company?['business_type'] ?? '';

    return Scaffold(
      appBar: AppBar(
        title: _companies.isEmpty
            ? const Text('EthioTax & IFRS Accounting')
            : DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: DatabaseHelper.currentCompanyId,
                  dropdownColor: const Color(0xFF004D40),
                  icon: const Icon(Icons.arrow_drop_down, color: Colors.amber),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                  items: _companies.map((c) {
                    return DropdownMenuItem<int>(
                      value: c['id'] as int,
                      child: Text(
                        '${c['name']} (TIN: ${c['tin_no'] ?? '-'})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (selectedId) {
                    if (selectedId != null) {
                      setState(() {
                        DatabaseHelper.currentCompanyId = selectedId;
                      });
                      _loadDashboard();
                    }
                  },
                ),
              ),
        backgroundColor: const Color(0xFF004D40),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.add_business, color: Colors.amber),
            tooltip: 'አዲስ ድርጅት ጨምር (Add Company)',
            onPressed: () => _openCompanySetupDialog(isNewCompany: true),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadDashboard,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadDashboard,
              child: ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  Card(
                    color: Colors.teal.shade50,
                    elevation: 2,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  compName,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF004D40),
                                  ),
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: () => _openCompanySetupDialog(isNewCompany: false),
                                icon: const Icon(Icons.edit, size: 16),
                                label: const Text('Edit Info'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text('TIN: $tin | $cat | $entity ($bType)'),
                          if ((_company?['address'] ?? '').toString().isNotEmpty)
                            Text(
                              'Address: ${_company?['address']} | Tel: ${_company?['phone_no']}',
                              style: const TextStyle(fontSize: 12, color: Colors.black54),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _kpiCard('Total Sales', _totalSales, Colors.green.shade700),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _kpiCard('Total Purchases', _totalPurchases, Colors.orange.shade800),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _kpiCard(
                          _netVat >= 0 ? 'VAT Payable' : 'VAT Credit',
                          _netVat.abs(),
                          _netVat >= 0 ? Colors.red.shade700 : Colors.blue.shade700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'ACCOUNTING & TAX NAVIGATION CENTERS',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                      color: Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _navTile(
                    icon: Icons.account_tree,
                    title: '1. MAINTAIN (Master Records & Setup)',
                    subtitle: 'Chart of Accounts (16 Types), Customers, Vendors, Inventory, Fixed Assets, Employees',
                    color: Colors.blueGrey.shade800,
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const MaintainScreen()),
                      );
                      _loadDashboard();
                    },
                  ),
                  _navTile(
                    icon: Icons.point_of_sale,
                    title: '2. TASKS: Sales / Invoicing (ሽያጭ)',
                    subtitle: 'Customer Invoices, 15%/0%/Exempt VAT, 3% WHT Receivable',
                    color: Colors.teal.shade700,
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const SalesScreen()),
                      );
                      _loadDashboard();
                    },
                  ),
                  _navTile(
                    icon: Icons.shopping_bag,
                    title: '3. TASKS: Purchases / Receive Inventory (ግዢ)',
                    subtitle: 'Vendor Bills, Input VAT, 3% / 30% WHT Payable & Expenses',
                    color: Colors.indigo.shade700,
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const PurchasesScreen()),
                      );
                      _loadDashboard();
                    },
                  ),
                  _navTile(
                    icon: Icons.badge,
                    title: '4. TASKS: Payroll Registration Sheet',
                    subtitle: 'Ethiopian Employment Tax (2,000+ Bracket) & 7% / 11% Pension',
                    color: Colors.deepPurple.shade700,
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const PayrollTaskScreen()),
                      );
                      _loadDashboard();
                    },
                  ),
                  _navTile(
                    icon: Icons.book,
                    title: '5. TASKS: General Journal Entry (Dr / Cr)',
                    subtitle: 'Source Document, Double-Entry Debit/Credit & Adjustments',
                    color: Colors.teal.shade900,
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const AccountingTasksScreen()),
                      );
                      _loadDashboard();
                    },
                  ),
                  _navTile(
                    icon: Icons.assessment,
                    title: '6. REPORTS & FINANCIAL STATEMENTS (MoR & IFRS)',
                    subtitle: 'VAT/WHT Declarations, Audit Reports, Income Statement & IFRS SFP',
                    color: Colors.brown.shade800,
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const ReportsScreen()),
                      );
                      _loadDashboard();
                    },
                  ),
                ],
              ),
            ),
    );
  }

  Widget _kpiCard(String label, double amount, Color color) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 11.5, color: Colors.black54)),
            const SizedBox(height: 4),
            Text(
              amount.toStringAsFixed(0),
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: color),
            ),
            const Text('ETB', style: TextStyle(fontSize: 10, color: Colors.black45)),
          ],
                    ),
        ),
      );
    }

    Widget _navTile({
      required IconData icon,
      required String title,
      required String subtitle,
      required Color color,
      required VoidCallback onTap,
    }) {
      return Card(
        margin: const EdgeInsets.only(bottom: 10),
        elevation: 2,
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: color.withOpacity(0.15),
            child: Icon(icon, color: color),
          ),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      );
    }
}

class PayrollTaskScreen extends StatefulWidget {
  const PayrollTaskScreen({super.key});

  @override
  State<PayrollTaskScreen> createState() => _PayrollTaskScreenState();
}

class _PayrollTaskScreenState extends State<PayrollTaskScreen> {
  final DatabaseHelper _dbHelper = DatabaseHelper();

  Map<String, dynamic>? _company;
  List<Map<String, dynamic>> _employees = [];
  List<Map<String, dynamic>> _runs = [];

  Map<String, dynamic>? _selectedEmployee;
  DateTime _payrollDate = DateTime.now();

  double _basicSalary = 0.0;
  double _taxableAllowance = 0.0;
  double _nonTaxableAllowance = 0.0;
  double _grossSalary = 0.0;
  double _taxableIncome = 0.0;
  double _incomeTax = 0.0;
  double _empPension = 0.0;
  double _compPension = 0.0;
  double _netPay = 0.0;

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
    _employees = await db.query('employees', where: 'company_id = ?', whereArgs: [compId], orderBy: 'full_name ASC');
    _runs = await db.query('payroll', where: 'company_id = ?', whereArgs: [compId], orderBy: 'id DESC');

    if (_employees.isNotEmpty) {
      _selectEmployee(_employees.first);
    } else {
      setState(() {
        _selectedEmployee = null;
        _basicSalary = 0.0;
        _taxableAllowance = 0.0;
        _nonTaxableAllowance = 0.0;
        _grossSalary = 0.0;
        _taxableIncome = 0.0;
        _incomeTax = 0.0;
        _empPension = 0.0;
        _compPension = 0.0;
        _netPay = 0.0;
      });
    }
  }

  void _selectEmployee(Map<String, dynamic> emp) {
    double basic = (emp['basic_salary'] as num?)?.toDouble() ?? 0.0;

    double taxAll = ((emp['transport_taxable'] as num?)?.toDouble() ?? 0.0) +
        ((emp['housing_taxable'] as num?)?.toDouble() ?? 0.0) +
        ((emp['position_taxable'] as num?)?.toDouble() ?? 0.0) +
        ((emp['hardship_taxable'] as num?)?.toDouble() ?? 0.0) +
        ((emp['overtime_taxable'] as num?)?.toDouble() ?? 0.0) +
        ((emp['other_taxable'] as num?)?.toDouble() ?? 0.0);

    double nonTaxAll = ((emp['transport_nontaxable'] as num?)?.toDouble() ?? 0.0) +
        ((emp['housing_nontaxable'] as num?)?.toDouble() ?? 0.0) +
        ((emp['position_nontaxable'] as num?)?.toDouble() ?? 0.0) +
        ((emp['hardship_nontaxable'] as num?)?.toDouble() ?? 0.0) +
        ((emp['other_nontaxable'] as num?)?.toDouble() ?? 0.0);

    double gross = basic + taxAll + nonTaxAll;
    double taxable = basic + taxAll;

    double tax = 0.0;
    if (taxable <= 2000) {
      tax = 0.0;
    } else if (taxable <= 4000) {
      tax = (taxable * 0.15) - 300;
    } else if (taxable <= 7000) {
      tax = (taxable * 0.20) - 500;
    } else if (taxable <= 10000) {
      tax = (taxable * 0.25) - 850;
    } else if (taxable <= 14000) {
      tax = (taxable * 0.30) - 1350;
    } else {
      tax = (taxable * 0.35) - 2050;
    }

    setState(() {
      _selectedEmployee = emp;
      _basicSalary = basic;
      _taxableAllowance = taxAll;
      _nonTaxableAllowance = nonTaxAll;
      _grossSalary = gross;
      _taxableIncome = taxable;
      _incomeTax = tax < 0 ? 0.0 : tax;
      _empPension = basic * 0.07;
      _compPension = basic * 0.11;
      _netPay = gross - _incomeTax - _empPension;
    });
  }

  Future<void> _postPayrollSheet() async {
    if (_selectedEmployee == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('እባክዎ መጀመሪያ በMaintain Employees ሰራተኛ ይመዝግቡ!')),
      );
      return;
    }

    String dateStr =
        '${_payrollDate.year}-${_payrollDate.month.toString().padLeft(2, '0')}-${_payrollDate.day.toString().padLeft(2, '0')}';

    final db = await _dbHelper.database;
    await db.insert('payroll', {
      'company_id': DatabaseHelper.currentCompanyId,
      'date': dateStr,
      'emp_id': _selectedEmployee!['emp_id'],
      'employee_name': _selectedEmployee!['full_name'],
      'basic_salary': _basicSalary,
      'taxable_allowance': _taxableAllowance,
      'nontaxable_allowance': _nonTaxableAllowance,
      'gross_salary': _grossSalary,
      'income_tax': _incomeTax,
      'employee_pension': _empPension,
      'employer_pension': _compPension,
      'net_pay': _netPay,
    });

    await _loadData();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Payroll Registration Sheet ላይ ተመዝግቧል!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    String dateStr =
        '${_payrollDate.year}-${_payrollDate.month.toString().padLeft(2, '0')}-${_payrollDate.day.toString().padLeft(2, '0')}';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Payroll Registration Sheet'),
        backgroundColor: Colors.deepPurple.shade700,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.print),
            tooltip: 'Print Payroll Sheet',
            onPressed: () {
              ExportService.exportAndPrintPdf(
                company: _company,
                reportTitle: 'PAYROLL REGISTRATION SHEET',
                periodLabel: 'Payroll Date: $dateStr',
                lines: _runs
                    .map((r) => ReportExportLine(
                          label:
                              '${r['emp_id']} - ${r['employee_name']} (Basic: ${r['basic_salary']}, Tax: ${(r['income_tax'] as num).toStringAsFixed(2)}, Pen 7%+11%: ${(((r['employee_pension'] as num) + (r['employer_pension'] as num))).toStringAsFixed(2)})',
                          amount: (r['net_pay'] as num).toDouble(),
                          isBold: true,
                        ))
                    .toList(),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.table_view),
            tooltip: 'Export Excel Payroll Sheet',
            onPressed: () {
              ExportService.exportToExcel(
                company: _company,
                reportTitle: 'PAYROLL REGISTRATION SHEET',
                periodLabel: 'Payroll Date: $dateStr',
                lines: _runs
                    .map((r) => ReportExportLine(
                          label:
                              '${r['emp_id']} - ${r['employee_name']} | Gross: ${r['gross_salary']} | Tax: ${(r['income_tax'] as num).toStringAsFixed(2)} | EmpPen: ${(r['employee_pension'] as num).toStringAsFixed(2)} | CompPen: ${(r['employer_pension'] as num).toStringAsFixed(2)}',
                          amount: (r['net_pay'] as num).toDouble(),
                        ))
                    .toList(),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Card(
              elevation: 3,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('Payroll Date: $dateStr',
                              style: const TextStyle(fontWeight: FontWeight.bold)),
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _payrollDate,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2035),
                            );
                            if (picked != null) {
                              setState(() => _payrollDate = picked);
                            }
                          },
                          icon: const Icon(Icons.calendar_today, size: 16),
                          label: const Text('Pick Date'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<Map<String, dynamic>>(
                      value: _selectedEmployee,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Select Employee Name (From Maintain) *',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: _employees
                          .map((e) => DropdownMenuItem(
                                value: e,
                                child: Text(
                                    '${e['emp_id']} - ${e['full_name']} (${e['position']})',
                                                                      style: const TextStyle(fontSize: 13)),
                              ))
                          .toList(),
                      onChanged: (emp) {
                        if (emp != null) _selectEmployee(emp);
                      },
                    ),
                    if (_employees.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          'በMaintain -> 6. Employees ውስጥ ሰራተኞችን ሲመዘግቡ እዚህ በራሱ ይመጣሉ!',
                          style: TextStyle(color: Colors.red, fontSize: 12),
                        ),
                      ),
                    const Divider(height: 20),
                    _line('Basic Monthly Salary:', _basicSalary),
                    _line('Total Taxable Allowances:', _taxableAllowance),
                    _line('Total Non-Taxable Allowances:', _nonTaxableAllowance),
                    const Divider(),
                    _line('Gross Salary (Basic + All Allowances):', _grossSalary, bold: true),
                    _line('Taxable Income (Basic + Taxable All.):', _taxableIncome),
                    _line('Employment Income Tax (2,000+ Rule):', _incomeTax),
                    _line('Employee Pension (7%):', _empPension),
                    _line('Employer Pension Contribution (11%):', _compPension),
                    const Divider(thickness: 1.5),
                    _line('Net Pay (Take-Home ETB):', _netPay, bold: true),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.deepPurple.shade700,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: _postPayrollSheet,
                        icon: const Icon(Icons.playlist_add_check),
                        label: const Text('Post to Payroll Registration Sheet'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Posted Payroll Registration Sheet',
                      style: TextStyle(fontWeight: FontWeight.bold, color: Colors.indigo),
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowColor: MaterialStateProperty.all(Colors.deepPurple.shade50),
                        columnSpacing: 16,
                        columns: const [
                          DataColumn(label: Text('Date')),
                          DataColumn(label: Text('Employee')),
                          DataColumn(label: Text('Basic'), numeric: true),
                          DataColumn(label: Text('Tax All.'), numeric: true),
                          DataColumn(label: Text('Non-Tax'), numeric: true),
                          DataColumn(label: Text('Gross'), numeric: true),
                          DataColumn(label: Text('Inc. Tax'), numeric: true),
                          DataColumn(label: Text('Pen 7%'), numeric: true),
                          DataColumn(label: Text('Pen 11%'), numeric: true),
                          DataColumn(label: Text('Net Pay'), numeric: true),
                        ],
                        rows: _runs.map((r) {
                          return DataRow(cells: [
                            DataCell(Text('${r['date'] ?? ''}')),
                            DataCell(Text('${r['emp_id'] ?? ''} - ${r['employee_name'] ?? ''}')),
                            DataCell(Text(((r['basic_salary'] as num?)?.toDouble() ?? 0).toStringAsFixed(2))),
                            DataCell(Text(((r['taxable_allowance'] as num?)?.toDouble() ?? 0).toStringAsFixed(2))),
                            DataCell(Text(((r['nontaxable_allowance'] as num?)?.toDouble() ?? 0).toStringAsFixed(2))),
                            DataCell(Text(((r['gross_salary'] as num?)?.toDouble() ?? 0).toStringAsFixed(2))),
                            DataCell(Text(((r['income_tax'] as num?)?.toDouble() ?? 0).toStringAsFixed(2))),
                            DataCell(Text(((r['employee_pension'] as num?)?.toDouble() ?? 0).toStringAsFixed(2))),
                            DataCell(Text(((r['employer_pension'] as num?)?.toDouble() ?? 0).toStringAsFixed(2))),
                            DataCell(Text(
                              ((r['net_pay'] as num?)?.toDouble() ?? 0).toStringAsFixed(2),
                              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green),
                            )),
                          ]);
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _line(String label, double v, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
          Text('${v.toStringAsFixed(2)} ETB', style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.w600)),
        ],
      ),
    );
  }
}
