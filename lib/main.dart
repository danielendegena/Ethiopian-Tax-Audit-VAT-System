import 'dart:io';
import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'database_helper.dart';
import 'activation_screen.dart';
import 'sales_screen.dart';
import 'purchases_screen.dart';
import 'maintain_screen.dart';
import 'payroll_screen.dart';
import 'reports_screen.dart';
import 'accounting_tasks_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  await DatabaseHelper.instance.database;
  runApp(const EtTaxAuditApp());
}

class EtTaxAuditApp extends StatelessWidget {
  const EtTaxAuditApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ET Tax & VAT Accounting',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF006B3F),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF006B3F),
          foregroundColor: Colors.white,
          elevation: 2,
        ),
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
  bool _isLoading = true;
  bool _isActivated = false;
  bool _hasCompany = false;
  String? _savedPassword;
  final TextEditingController _passwordController = TextEditingController();
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    _checkAppState();
  }

  Future<void> _checkAppState() async {
    final db = await DatabaseHelper.instance.database;
    final settings = await db.query('app_settings');
    final Map<String, String> settingsMap = {
      for (var row in settings) row['key'].toString(): row['value'].toString()
    };
    final companies = await db.query('company', limit: 1);

    setState(() {
      _isActivated = settingsMap['is_activated'] == 'true';
      _savedPassword = settingsMap['app_password'];
      _hasCompany = companies.isNotEmpty;
      _isLoading = false;
    });
  }

  void _verifyPassword() {
    if (_passwordController.text.trim() == _savedPassword) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => _hasCompany
              ? const MainDashboardScreen()
              : const CompanySetupScreen(),
        ),
      );
    } else {
      setState(() => _errorMessage = 'Incorrect password. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!_isActivated) {
  return ActivationScreen(
    nextScreen: _hasCompany
        ? const MainDashboardScreen()
        : const CompanySetupScreen(),
  );
    }
    if (_savedPassword != null && _savedPassword!.isNotEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('System Login')),
        body: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 400),
            padding: const EdgeInsets.all(24),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lock_outline,
                        size: 48, color: Color(0xFF006B3F)),
                    const SizedBox(height: 12),
                    const Text('ET Tax & VAT Accounting',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _passwordController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Enter User Password',
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: (_) => _verifyPassword(),
                    ),
                    if (_errorMessage.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(_errorMessage,
                          style: const TextStyle(color: Colors.red)),
                    ],
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF006B3F),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: _verifyPassword,
                        child: const Text('Unlock System'),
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
    return _hasCompany
        ? const MainDashboardScreen()
        : const CompanySetupScreen();
  }
}
class CompanySetupScreen extends StatefulWidget {
  const CompanySetupScreen({super.key});

  @override
  State<CompanySetupScreen> createState() => _CompanySetupScreenState();
}

class _CompanySetupScreenState extends State<CompanySetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _tinController = TextEditingController();
  final _vatRegController = TextEditingController();
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();

  String _taxpayerCategory = 'Category A';
  String _entityType = 'PLC (Private Limited Company)';
  String _businessSector = 'Merchandise / Trading';
  bool _isVatRegistered = true;

  @override
  void initState() {
    super.initState();
    _loadExistingCompany();
  }

  Future<void> _loadExistingCompany() async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.query('company', limit: 1);
    if (res.isNotEmpty) {
      final c = res.first;
      setState(() {
        _nameController.text = c['name']?.toString() ?? '';
        _tinController.text = c['tin']?.toString() ?? '';
        _vatRegController.text = c['vat_number']?.toString() ?? '';
        _addressController.text = c['address']?.toString() ?? '';
        _phoneController.text = c['phone']?.toString() ?? '';
        _emailController.text = c['email']?.toString() ?? '';
        _taxpayerCategory = c['category']?.toString() ?? 'Category A';
        _entityType =
            c['entity_type']?.toString() ?? 'PLC (Private Limited Company)';
        _businessSector =
            c['business_type']?.toString() ?? 'Merchandise / Trading';
        _isVatRegistered = (c['is_vat_registered'] ?? 1) == 1;
      });
    }
  }

  Future<void> _saveCompany() async {
    if (!_formKey.currentState!.validate()) return;

    final db = await DatabaseHelper.instance.database;
    await db.delete('company');
    await db.insert('company', {
      'name': _nameController.text.trim(),
      'tin': _tinController.text.trim(),
      'vat_number': _isVatRegistered ? _vatRegController.text.trim() : '',
      'category': _taxpayerCategory,
      'entity_type': _entityType,
      'business_type': _businessSector,
      'address': _addressController.text.trim(),
      'phone': _phoneController.text.trim(),
      'email': _emailController.text.trim(),
      'is_vat_registered': _isVatRegistered ? 1 : 0,
    });

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const MainDashboardScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Company Profile Setup')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Business / Company Name *',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        v == null || v.isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _tinController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'TIN Number (10 Digits) *',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        v == null || v.isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _taxpayerCategory,
                    decoration: const InputDecoration(
                      labelText: 'Taxpayer Category',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                          value: 'Category A', child: Text('Category A')),
                      DropdownMenuItem(
                          value: 'Category B', child: Text('Category B')),
                    ],
                    onChanged: (val) =>
                        setState(() => _taxpayerCategory = val!),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _entityType,
                    decoration: const InputDecoration(
                      labelText: 'Entity Legal Form',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                          value: 'Sole Proprietorship',
                          child: Text('Sole Proprietorship')),
                      DropdownMenuItem(
                          value: 'PLC (Private Limited Company)',
                          child: Text('PLC (Private Limited Company)')),
                      DropdownMenuItem(
                          value: 'Share Company (S.C.)',
                          child: Text('Share Company (S.C.)')),
                      DropdownMenuItem(
                          value: 'Partnership', child: Text('Partnership')),
                    ],
                    onChanged: (val) => setState(() => _entityType = val!),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _businessSector,
                    decoration: const InputDecoration(
                      labelText: 'Business Type / Sector',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                          value: 'Service', child: Text('Service')),
                      DropdownMenuItem(
                          value: 'Merchandise / Trading',
                          child: Text('Merchandise / Trading')),
                      DropdownMenuItem(
                          value: 'Manufacturing', child: Text('Manufacturing')),
                    ],
                    onChanged: (val) =>
                        setState(() => _businessSector = val!),
                  ),
                                    const SizedBox(height: 12),
                  TextFormField(
                    controller: _addressController,
                    decoration: const InputDecoration(
                      labelText: 'Business Address *',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        v == null || v.isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone No. *',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.phone),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Company Email *',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.email),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    title: const Text('VAT Registered (15%)'),
                    value: _isVatRegistered,
                    onChanged: (val) =>
                        setState(() => _isVatRegistered = val),
                  ),
                  if (_isVatRegistered) ...[
                    TextFormField(
                      controller: _vatRegController,
                      decoration: const InputDecoration(
                        labelText: 'VAT Registration Number',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF006B3F),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    onPressed: _saveCompany,
                    icon: const Icon(Icons.save),
                    label: const Text('Save & Open Dashboard',
                        style: TextStyle(fontSize: 16)),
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

class MainDashboardScreen extends StatefulWidget {
  const MainDashboardScreen({super.key});

  @override
  State<MainDashboardScreen> createState() => _MainDashboardScreenState();
}

class _MainDashboardScreenState extends State<MainDashboardScreen> {
  Map<String, dynamic>? _company;

  @override
  void initState() {
    super.initState();
    _loadCompany();
  }

  Future<void> _loadCompany() async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.query('company', limit: 1);
    if (res.isNotEmpty) setState(() => _company = res.first);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_company?['name'] ?? 'ET Tax & VAT Accounting'),
        actions: [
          IconButton(
            icon: const Icon(Icons.business),
            tooltip: 'Edit Company Profile',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CompanySetupScreen()),
            ).then((_) => _loadCompany()),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_company != null)
              Card(
                color: Colors.green.shade50,
                child: ListTile(
                  leading: const Icon(Icons.verified_user,
                      color: Color(0xFF006B3F), size: 36),
                  title: Text(
                      '${_company!['name']} (${_company!['category']})',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                    'Phone: ${_company!['phone'] ?? ''} | Email: ${_company!['email'] ?? ''}\n'
                    'TIN: ${_company!['tin']} | ${_company!['address'] ?? ''}',
                  ),
                ),
              ),
            const SizedBox(height: 16),
            Expanded(
              child: GridView.count(
                crossAxisCount:
                    MediaQuery.of(context).size.width > 700 ? 3 : 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                children: [
                  _card('Sales & Invoicing', 'Partial Received, VAT & WHT',
                      Icons.point_of_sale, Colors.blue.shade700,
                      const SalesScreen()),
                  _card('Purchases & Expenses', 'Partial Pay, VAT & 3%/30% WHT',
                      Icons.shopping_cart, Colors.orange.shade800,
                      const PurchasesScreen()),
                  _card('Payroll & Allowances',
                      'Taxable & Non-Taxable Allowances', Icons.people,
                      Colors.teal.shade700, const PayrollScreen()),
                  _card('Sources of Documents & JE',
                      '10-Yr Receipts Vault & Journal', Icons.receipt_long,
                      Colors.indigo.shade700, const AccountingTasksScreen()),
                  _card('Maintain Records',
                      'COA, Customers, Vendors & Items', Icons.folder_shared,
                      Colors.purple.shade700, const MaintainScreen()),
                  _card('Financial & Audit Reports',
                      'FS, GL, TB, VAT, WHT & General Audit', Icons.analytics,
                      const Color(0xFF006B3F), const ReportsScreen()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(
      String title, String sub, IconData icon, Color color, Widget dest) {
    return Card(
      elevation: 3,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => dest)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                  radius: 24,
                  backgroundColor: color.withOpacity(0.15),
                  child: Icon(icon, size: 28, color: color)),
              const SizedBox(height: 10),
              Text(title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14)),
              const SizedBox(height: 4),
              Text(sub,
                  textAlign: TextAlign.center,
                  style:
                      TextStyle(fontSize: 11, color: Colors.grey.shade700)),
            ],
          ),
        ),
      ),
    );
  }
}
