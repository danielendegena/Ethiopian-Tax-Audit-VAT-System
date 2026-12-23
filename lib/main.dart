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
import 'report_center_screen.dart';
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
    try {
      final db = await DatabaseHelper.instance.database;
      final settings = await db.query('app_settings');
      final Map<String, String> settingsMap = {
        for (var row in settings)
          row['key'].toString(): row['value'].toString()
      };
      final companies = await db.query('company', limit: 1);

      if (!mounted) return;
      setState(() {
        _isActivated = settingsMap['is_activated'] == 'true';
        _savedPassword = settingsMap['app_password'];
        _hasCompany = companies.isNotEmpty;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isActivated = true;
        _hasCompany = false;
        _isLoading = false;
      });
    }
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
                        child: const Text('Login'),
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
  final Map<String, dynamic>? existingCompany;
  const CompanySetupScreen({super.key, this.existingCompany});

  @override
  State<CompanySetupScreen> createState() => _CompanySetupScreenState();
}

class _CompanySetupScreenState extends State<CompanySetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _tinController = TextEditingController();
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _vatNumberController = TextEditingController();

  String _taxpayerCategory = 'Category A';
  String _legalForm = 'Sole Proprietorship';
  String _businessType = 'Merchandise / Trading';
  bool _isVatRegistered = true;
  bool _isSaving = false;

  final List<String> _categories = ['Category A', 'Category B', 'Category C'];
  final List<String> _legalForms = [
    'Sole Proprietorship',
    'Partnership',
    'PLC (Private Limited Company)',
    'Share Company (S.C.)',
    'NGO / Association',
    'Public Enterprise',
  ];
  final List<String> _businessTypes = [
    'Merchandise / Trading',
    'Service',
    'Manufacturing',
    'Construction / Contracting',
    'Import / Export',
  ];

  @override
  void initState() {
    super.initState();
    final c = widget.existingCompany;
    if (c != null) {
      _nameController.text = (c['name'] ?? c['company_name'] ?? '').toString();
      _tinController.text = (c['tin'] ?? c['tin_number'] ?? '').toString();
      _addressController.text = (c['address'] ?? '').toString();
      _phoneController.text = (c['phone'] ?? '').toString();
      _emailController.text = (c['email'] ?? '').toString();
      _vatNumberController.text =
          (c['vat_number'] ?? c['vat_reg_no'] ?? '').toString();

      final cat = (c['category'] ?? c['taxpayer_category'] ?? '').toString();
      if (_categories.contains(cat)) _taxpayerCategory = cat;

      final lf = (c['legal_form'] ?? '').toString();
      if (_legalForms.contains(lf)) _legalForm = lf;

      final bt = (c['business_type'] ?? '').toString();
      if (_businessTypes.contains(bt)) _businessType = bt;

      final vatReg = c['vat_registered'] ?? c['is_vat_registered'];
      if (vatReg != null) {
        _isVatRegistered = vatReg == 1 || vatReg == true || vatReg == '1';
      }
    }
  }

  Future<void> _saveCompany() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.orange,
          content: Text(
              'Please fill all required (*) fields, including Company Name.'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final db = await DatabaseHelper.instance.database;

      final colsInfo = await db.rawQuery('PRAGMA table_info(company)');
      final existingCols =
          colsInfo.map((row) => row['name'].toString()).toSet();

      final allValues = <String, dynamic>{
        'id': 1,
        'name': _nameController.text.trim(),
        'company_name': _nameController.text.trim(),
        'tin': _tinController.text.trim(),
        'tin_number': _tinController.text.trim(),
        'tax_category': _taxpayerCategory,
        'taxpayer_category': _taxpayerCategory,
        'legal_form': _legalForm,
        'business_type': _businessType,
        'address': _addressController.text.trim(),
        'phone': _phoneController.text.trim(),
        'email': _emailController.text.trim(),
        'vat_registered': _isVatRegistered ? 1 : 0,
        'is_vat_registered': _isVatRegistered ? 1 : 0,
        'vat_number': _isVatRegistered ? _vatNumberController.text.trim() : '',
        'vat_reg_no': _isVatRegistered ? _vatNumberController.text.trim() : '',
      };

      final filteredData = <String, dynamic>{};
      for (final entry in allValues.entries) {
        if (existingCols.contains(entry.key)) {
          filteredData[entry.key] = entry.value;
        }
      }

      if (filteredData.isEmpty) {
        filteredData.addAll({
          'id': 1,
          'name': _nameController.text.trim(),
          'tin': _tinController.text.trim(),
          'category': _taxpayerCategory,
          'legal_form': _legalForm,
          'business_type': _businessType,
          'address': _addressController.text.trim(),
          'phone': _phoneController.text.trim(),
          'email': _emailController.text.trim(),
          'vat_registered': _isVatRegistered ? 1 : 0,
          'vat_number': _vatNumberController.text.trim(),
        });
      }

      await db.insert(
        'company',
        filteredData,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const MainDashboardScreen()),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 6),
          content: Text('Error saving company: $e'),
        ),
      );
    }
  }

    @override
  void dispose() {
    _nameController.dispose();
    _tinController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _vatNumberController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Company Profile & Tax Registration'),
      ),
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 720),
          padding: const EdgeInsets.all(20),
          child: Card(
            elevation: 2,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Company & Taxpayer Registration (MoR)',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF006B3F),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Company / Business Name *',
                        prefixIcon: Icon(Icons.business),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Company Name is required'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _tinController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'TIN Number (10 Digits) *',
                        prefixIcon: Icon(Icons.badge_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'TIN Number is required'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      value: _taxpayerCategory,
                      decoration: const InputDecoration(
                        labelText: 'Taxpayer Category',
                        border: OutlineInputBorder(),
                      ),
                      items: _categories
                          .map(
                              (c) => DropdownMenuItem(value: c, child: Text(c)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _taxpayerCategory = v);
                      },
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      value: _legalForm,
                      decoration: const InputDecoration(
                        labelText: 'Entity Legal Form',
                        border: OutlineInputBorder(),
                      ),
                      items: _legalForms
                          .map(
                              (f) => DropdownMenuItem(value: f, child: Text(f)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _legalForm = v);
                      },
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      value: _businessType,
                      decoration: const InputDecoration(
                        labelText: 'Business Type / Sector',
                        border: OutlineInputBorder(),
                      ),
                      items: _businessTypes
                          .map(
                              (b) => DropdownMenuItem(value: b, child: Text(b)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _businessType = v);
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _addressController,
                      decoration: const InputDecoration(
                        labelText: 'Business Address *',
                        prefixIcon: Icon(Icons.location_on_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Business Address is required'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Phone No. *',
                        prefixIcon: Icon(Icons.phone),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Phone Number is required'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Company Email *',
                        prefixIcon: Icon(Icons.email),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Company Email is required'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('VAT Registered (15%)'),
                      activeColor: const Color(0xFF006B3F),
                      value: _isVatRegistered,
                      onChanged: (val) =>
                          setState(() => _isVatRegistered = val),
                    ),
                    if (_isVatRegistered) ...[
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _vatNumberController,
                        decoration: const InputDecoration(
                          labelText: 'VAT Registration Number',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                    const SizedBox(height: 22),
                    SizedBox(
                      height: 48,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF006B3F),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                        onPressed: _isSaving ? null : _saveCompany,
                        icon: _isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.save),
                        label: Text(
                          _isSaving ? 'Saving...' : 'Save & Open Dashboard',
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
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
  bool _loading = true;
  double _totalSales = 0.0;
  double _totalPurchases = 0.0;
  double _netVatPayable = 0.0;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    try {
      final db = await DatabaseHelper.instance.database;
      final companies = await db.query('company', limit: 1);
      double sales = 0.0;
      double purchases = 0.0;
      double outputVat = 0.0;
      double inputVat = 0.0;

      try {
        final txns = await db.query('transactions');
        for (final t in txns) {
          final type = (t['type'] ?? t['tx_type'] ?? '').toString().toLowerCase();
          final amount =
              double.tryParse((t['total_amount'] ?? t['amount'] ?? 0).toString()) ?? 0.0;
          final vat =
              double.tryParse((t['vat_amount'] ?? 0).toString()) ?? 0.0;

          if (type.contains('sale') || type.contains('income')) {
            sales += amount;
            outputVat += vat;
          } else if (type.contains('purchase') || type.contains('expense')) {
            purchases += amount;
            inputVat += vat;
          }
        }
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _company = companies.isNotEmpty ? companies.first : null;
        _totalSales = sales;
        _totalPurchases = purchases;
        _netVatPayable = outputVat - inputVat;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  void _openModule(Widget screen) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => screen),
    ).then((_) => _loadDashboardData());
  }

  @override
  Widget build(BuildContext context) {
    final companyName =
        (_company?['name'] ?? _company?['company_name'] ?? 'ET Tax & VAT Accounting')
            .toString();
    final tin = (_company?['tin'] ?? _company?['tin_number'] ?? '-').toString();
    final category =
        (_company?['category'] ?? _company?['taxpayer_category'] ?? 'Category A')
            .toString();
    final businessType = (_company?['business_type'] ?? '').toString();

    return Scaffold(
      appBar: AppBar(
        title: Text(companyName),
        actions: [
          IconButton(
            tooltip: 'Edit Company Profile',
            icon: const Icon(Icons.business),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CompanySetupScreen(existingCompany: _company),
                ),
              ).then((_) => _loadDashboardData());
            },
          ),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _loadDashboardData,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    color: const Color(0xFFE8F5E9),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          const Icon(Icons.verified_user,
                              size: 36, color: Color(0xFF006B3F)),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  companyName,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF006B3F),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'TIN: $tin  |  $category${businessType.isNotEmpty ? '  |  $businessType' : ''}',
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      _summaryCard('Total Sales', _totalSales, Colors.green.shade700),
                      _summaryCard('Total Purchases', _totalPurchases, Colors.blue.shade700),
                      _summaryCard(
                        'Net VAT Payable',
                        _netVatPayable,
                        _netVatPayable >= 0 ? Colors.orange.shade800 : Colors.teal,
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Accounting & Tax Modules',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: MediaQuery.of(context).size.width > 900 ? 3 : 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 2.3,
                    children: [
                      _moduleTile(
                        title: 'Sales & Output VAT',
                        subtitle: 'Invoices, 15% VAT, WHT',
                        icon: Icons.point_of_sale,
                        color: const Color(0xFF006B3F),
                        onTap: () => _openModule(const SalesScreen()),
                      ),
                      _moduleTile(
                        title: 'Purchases & Input VAT',
                        subtitle: 'Bills, 3%/30% WHT, Expenses',
                        icon: Icons.shopping_cart_checkout,
                        color: Colors.indigo,
                        onTap: () => _openModule(const PurchasesScreen()),
                      ),
                      _moduleTile(
                        title: 'Maintain & Master Data',
                        subtitle: 'Accounts, Customers, Vendors, Assets',
                        icon: Icons.account_tree,
                        color: Colors.teal.shade700,
                        onTap: () => _openModule(const MaintainScreen()),
                      ),
                      _moduleTile(
                        title: 'Payroll & Pension',
                        subtitle: 'ET Tax Brackets, 7% & 11% Pension',
                        icon: Icons.people_alt,
                        color: Colors.deepPurple,
                        onTap: () => _openModule(const PayrollScreen()),
                      ),
                      _moduleTile(
                        title: 'Accounting Tasks',
                        subtitle: 'Journal Entries, Bank Rec, Closing',
                        icon: Icons.book,
                        color: Colors.brown.shade700,
                        onTap: () => _openModule(const AccountingTasksScreen()),
                      ),
                      _moduleTile(
                        title: 'Tax Audit & IFRS Reports',
                        subtitle: 'MoR VAT, WHT Schedule, 4 Statements',
                        icon: Icons.analytics,
                        color: Colors.red.shade800,
                        onTap: () => _openModule(const ReportsScreen()),
                      ),
                      _moduleTile(
                        title: 'Advanced Report Center',
                        subtitle: 'Monthly, Quarterly, Annual & Multi-Year',
                        icon: Icons.assessment_outlined,
                        color: Colors.blueGrey.shade800,
                        onTap: () => _openModule(const ReportCenterScreen()),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }

  Widget _summaryCard(String title, double value, Color color) {
    return Container(
      width: 240,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
          const SizedBox(height: 6),
          Text(
            'ETB ${value.toStringAsFixed(2)}',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _moduleTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withOpacity(0.12),
                child: Icon(icon, color: color),
              ),
              const SizedBox(width: 12),
                            Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

