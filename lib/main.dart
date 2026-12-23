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

// ============================================================
// MAIN APPLICATION
// ============================================================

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

// ============================================================
// STARTUP, ACTIVATION AND LOGIN
// ============================================================

class StartupGateScreen extends StatefulWidget {
  const StartupGateScreen({super.key});

  @override
  State<StartupGateScreen> createState() =>
      _StartupGateScreenState();
}

class _StartupGateScreenState extends State<StartupGateScreen> {
  bool _isLoading = true;
  bool _isActivated = false;
  bool _hasCompany = false;

  String? _savedPassword;
  String _errorMessage = '';

  final TextEditingController _passwordController =
      TextEditingController();

  @override
  void initState() {
    super.initState();
    _checkAppState();
  }

  Future<void> _checkAppState() async {
    try {
      final db = await DatabaseHelper.instance.database;

      // Correct database column names:
      // setting_key and setting_value
      final settings = await db.query('app_settings');

      final Map<String, String> settingsMap = {
        for (final row in settings)
          row['setting_key'].toString():
              row['setting_value'].toString(),
      };

      final companies = await db.query(
        'company',
        limit: 1,
      );

      final savedPassword =
          settingsMap['app_password'] ??
          await DatabaseHelper.instance.getAppPassword();

      if (!mounted) return;

      setState(() {
        _isActivated =
            settingsMap['is_activated'] == 'true';

        _savedPassword = savedPassword;

        _hasCompany = companies.isNotEmpty;

        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage =
            'Unable to load application settings: $e';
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
      setState(() {
        _errorMessage =
            'Incorrect password. Please try again.';
      });
    }
  }

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_errorMessage.startsWith(
      'Unable to load application settings:',
    )) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Application Startup'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              _errorMessage,
              style: const TextStyle(
                color: Colors.red,
              ),
            ),
          ),
        ),
      );
    }

    if (!_isActivated) {
      return ActivationScreen(
        nextScreen: _hasCompany
            ? const MainDashboardScreen()
            : const CompanySetupScreen(),
      );
    }

    if (_savedPassword != null &&
        _savedPassword!.isNotEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('System Login'),
        ),
        body: Center(
          child: Container(
            constraints: const BoxConstraints(
              maxWidth: 400,
            ),
            padding: const EdgeInsets.all(24),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.lock_outline,
                      size: 48,
                      color: Color(0xFF006B3F),
                    ),

                    const SizedBox(height: 12),

                    const Text(
                      'ET Tax & VAT Accounting',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 16),

                    TextField(
                      controller: _passwordController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Enter User Password',
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: (_) =>
                          _verifyPassword(),
                    ),

                    if (_errorMessage.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        _errorMessage,
                        style: const TextStyle(
                          color: Colors.red,
                        ),
                      ),
                    ],

                    const SizedBox(height: 16),

                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              const Color(0xFF006B3F),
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
// ============================================================
// PART 2/5 - COMPANY PROFILE & TAXPAYER REGISTRATION
// ============================================================

class CompanySetupScreen extends StatefulWidget {
  final Map<String, dynamic>? existingCompany;

  const CompanySetupScreen({
    super.key,
    this.existingCompany,
  });

  @override
  State<CompanySetupScreen> createState() =>
      _CompanySetupScreenState();
}

class _CompanySetupScreenState
    extends State<CompanySetupScreen> {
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

  final List<String> _categories = [
    'Category A',
    'Category B',
    'Category C',
  ];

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
    _loadExistingCompany();
  }

  // ----------------------------------------------------------
  // LOAD EXISTING COMPANY DATA
  // ----------------------------------------------------------

  void _loadExistingCompany() {
    final c = widget.existingCompany;

    if (c == null) return;

    _nameController.text =
        (c['name'] ?? c['company_name'] ?? '').toString();

    _tinController.text =
        (c['tin'] ?? c['tin_number'] ?? '').toString();

    _addressController.text =
        (c['address'] ?? '').toString();

    _phoneController.text =
        (c['phone'] ?? '').toString();

    _emailController.text =
        (c['email'] ?? '').toString();

    _vatNumberController.text =
        (c['vat_number'] ?? c['vat_reg_no'] ?? '').toString();

    final category =
        (c['tax_category'] ??
                c['category'] ??
                c['taxpayer_category'] ??
                '')
            .toString();

    if (_categories.contains(category)) {
      _taxpayerCategory = category;
    }

    final legalForm =
        (c['legal_form'] ?? c['entity_type'] ?? '').toString();

    if (_legalForms.contains(legalForm)) {
      _legalForm = legalForm;
    }

    final businessType =
        (c['business_type'] ?? '').toString();

    if (_businessTypes.contains(businessType)) {
      _businessType = businessType;
    }

    final vatValue =
        c['vat_registered'] ?? c['is_vat_registered'];

    if (vatValue != null) {
      _isVatRegistered =
          vatValue == 1 ||
          vatValue == true ||
          vatValue.toString() == '1';
    }
  }

  // ----------------------------------------------------------
  // SAVE COMPANY WITHOUT REPLACING EXISTING RECORD
  // ----------------------------------------------------------

  Future<void> _saveCompany() async {
    if (_isSaving) return;

    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.orange,
          content: Text(
            'Please complete all required fields.',
          ),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final db = await DatabaseHelper.instance.database;

      // Read the real company table structure.
      final colsInfo =
          await db.rawQuery('PRAGMA table_info(company)');

      final existingCols = colsInfo
          .map((row) => row['name'].toString())
          .toSet();

      if (existingCols.isEmpty) {
        throw Exception(
          'Company table was not found in the database.',
        );
      }

      final allValues = <String, dynamic>{
        'name': _nameController.text.trim(),
        'tin': _tinController.text.trim(),
        'vat_number': _isVatRegistered
            ? _vatNumberController.text.trim()
            : '',
        'tax_category': _taxpayerCategory,
        'entity_type': _legalForm,
        'legal_form': _legalForm,
        'business_type': _businessType,
        'address': _addressController.text.trim(),
        'phone': _phoneController.text.trim(),
        'email': _emailController.text.trim(),
        'vat_registered': _isVatRegistered ? 1 : 0,
      };

      // Only use columns that really exist.
      final filteredData = <String, dynamic>{};

      for (final entry in allValues.entries) {
        if (existingCols.contains(entry.key)) {
          filteredData[entry.key] = entry.value;
        }
      }

      if (filteredData.isEmpty) {
        throw Exception(
          'No compatible company columns were found.',
        );
      }

      // Check whether a company record already exists.
      final existingRows = await db.query(
        'company',
        limit: 1,
      );

      await db.transaction((txn) async {
        if (existingRows.isNotEmpty) {
          // UPDATE existing record.
          // This preserves its ID and other database records.
          final companyId = existingRows.first['id'];

          if (companyId != null) {
            await txn.update(
              'company',
              filteredData,
              where: 'id = ?',
              whereArgs: [companyId],
            );
          } else {
            throw Exception(
              'Existing company ID is missing.',
            );
          }
        } else {
          // INSERT only when there is no company record.
          await txn.insert(
            'company',
            filteredData,
          );
        }
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.green,
          content: Text(
            'Company profile saved successfully.',
          ),
        ),
      );

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => const MainDashboardScreen(),
        ),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;

      setState(() => _isSaving = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 6),
          content: Text(
            'Error saving company: $e',
          ),
        ),
      );
    }
  }

  // ----------------------------------------------------------
  // DISPOSE CONTROLLERS
  // ----------------------------------------------------------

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

  // ----------------------------------------------------------
  // COMPANY PROFILE SCREEN
  // ----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Company Profile & Tax Registration',
        ),
      ),

      body: Center(
        child: Container(
          constraints: const BoxConstraints(
            maxWidth: 720,
          ),
          padding: const EdgeInsets.all(20),

          child: Card(
            elevation: 2,

            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),

              child: Form(
                key: _formKey,

                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.stretch,

                  children: [
                    const Text(
                      'Company & Taxpayer Registration (MoR)',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF006B3F),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // COMPANY NAME
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Company / Business Name *',
                        prefixIcon: Icon(Icons.business),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Company Name is required';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 14),

                    // TIN
                    TextFormField(
                      controller: _tinController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'TIN Number *',
                        prefixIcon: Icon(Icons.badge_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'TIN Number is required';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 14),

                    // TAXPAYER CATEGORY
                    DropdownButtonFormField<String>(
                      value: _taxpayerCategory,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Taxpayer Category',
                        border: OutlineInputBorder(),
                      ),
                      items: _categories.map((c) {
                        return DropdownMenuItem(
                          value: c,
                          child: Text(c),
                        );
                      }).toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setState(() {
                            _taxpayerCategory = v;
                          });
                        }
                      },
                    ),

                    const SizedBox(height: 14),

                    // LEGAL FORM
                    DropdownButtonFormField<String>(
                      value: _legalForm,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Entity Legal Form',
                        border: OutlineInputBorder(),
                      ),
                      items: _legalForms.map((f) {
                        return DropdownMenuItem(
                          value: f,
                          child: Text(f),
                        );
                      }).toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setState(() {
                            _legalForm = v;
                          });
                        }
                      },
                    ),

                    const SizedBox(height: 14),

                    // BUSINESS TYPE
                    DropdownButtonFormField<String>(
                      value: _businessType,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Business Type / Sector',
                        border: OutlineInputBorder(),
                      ),
                      items: _businessTypes.map((b) {
                        return DropdownMenuItem(
                          value: b,
                          child: Text(b),
                        );
                      }).toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setState(() {
                            _businessType = v;
                          });
                        }
                      },
                    ),

                    const SizedBox(height: 14),

                    // ADDRESS
                    TextFormField(
                      controller: _addressController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Business Address *',
                        prefixIcon: Icon(
                          Icons.location_on_outlined,
                        ),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Business Address is required';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 14),

                    // PHONE
                    TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Phone Number *',
                        prefixIcon: Icon(Icons.phone),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Phone Number is required';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 14),

                    // EMAIL - OPTIONAL
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Company Email (Optional)',
                        prefixIcon: Icon(Icons.email),
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 14),

                    // VAT REGISTRATION
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'VAT Registered',
                      ),
                      subtitle: const Text(
                        'Enable if the business is VAT registered.',
                      ),
                      activeColor: const Color(0xFF006B3F),
                      value: _isVatRegistered,
                      onChanged: (val) {
                        setState(() {
                          _isVatRegistered = val;
                        });
                      },
                    ),

                    if (_isVatRegistered) ...[
                      const SizedBox(height: 8),

                      TextFormField(
                        controller: _vatNumberController,
                        decoration: const InputDecoration(
                          labelText:
                              'VAT Registration Number',
                          prefixIcon: Icon(
                            Icons.confirmation_number,
                          ),
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],

                    const SizedBox(height: 24),

                    // SAVE BUTTON
                    SizedBox(
                      height: 50,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              const Color(0xFF006B3F),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(24),
                          ),
                        ),

                        onPressed:
                            _isSaving ? null : _saveCompany,

                        icon: _isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.save),

                        label: Text(
                          _isSaving
                              ? 'Saving...'
                              : 'Save & Open Dashboard',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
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
  State<MainDashboardScreen> createState() =>
      _MainDashboardScreenState();
}

class _MainDashboardScreenState extends State<MainDashboardScreen> {
  Map<String, dynamic>? _company;

  bool _loading = true;

  double _totalSales = 0.0;
  double _totalPurchases = 0.0;
  double _outputVat = 0.0;
  double _inputVat = 0.0;
  double _netVat = 0.0;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  double _toDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is num) return value.toDouble();

    return double.tryParse(value.toString()) ?? 0.0;
  }

  Future<void> _loadDashboardData() async {
    if (mounted) {
      setState(() {
        _loading = true;
      });
    }

    try {
      final db = await DatabaseHelper.instance.database;

      final companies = await db.query(
        'company',
        limit: 1,
      );

      double sales = 0.0;
      double purchases = 0.0;
      double outputVat = 0.0;
      double inputVat = 0.0;

      final transactions = await db.query('transactions');

      for (final transaction in transactions) {
        final type = (transaction['type'] ?? '')
            .toString()
            .toLowerCase()
            .trim();

        final status = (transaction['status'] ?? 'Completed')
            .toString()
            .toLowerCase()
            .trim();

        if (status == 'cancelled' ||
            status == 'canceled' ||
            status == 'void') {
          continue;
        }

        final amount = _toDouble(
          transaction['total_amount'],
        );

        final vat = _toDouble(
          transaction['vat_amount'],
        );

        if (type.contains('sale') || type.contains('income')) {
          sales += amount;
          outputVat += vat;
        } else if (type.contains('purchase') ||
            type.contains('expense')) {
          purchases += amount;
          inputVat += vat;
        }
      }

      if (!mounted) return;

      setState(() {
        _company = companies.isNotEmpty ? companies.first : null;

        _totalSales = sales;
        _totalPurchases = purchases;

        _outputVat = outputVat;
        _inputVat = inputVat;

        _netVat = outputVat - inputVat;

        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Dashboard loading error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _openModule(Widget screen) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => screen,
      ),
    ).then((_) {
      if (mounted) {
        _loadDashboardData();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final companyName =
        (_company?['name'] ?? 'ET Tax & VAT Accounting').toString();

    final tin = (_company?['tin'] ?? '-').toString();

    final category =
        (_company?['tax_category'] ?? 'Category A').toString();

    final businessType =
        (_company?['business_type'] ?? '').toString();

    final vatLabel =
        _netVat >= 0 ? 'Net VAT Payable' : 'Net VAT Credit';

    final vatColor =
        _netVat >= 0 ? Colors.orange.shade800 : Colors.teal;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          companyName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'Edit Company Profile',
            icon: const Icon(Icons.business),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CompanySetupScreen(
                    existingCompany: _company,
                  ),
                ),
              ).then((_) {
                if (mounted) {
                  _loadDashboardData();
                }
              });
            },
          ),
          IconButton(
            tooltip: 'Refresh Dashboard',
            icon: const Icon(Icons.refresh),
            onPressed: _loadDashboardData,
          ),
        ],
      ),

      body: _loading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : RefreshIndicator(
              onRefresh: _loadDashboardData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [

                    // COMPANY PROFILE
                    Card(
                      color: const Color(0xFFE8F5E9),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.verified_user,
                              size: 36,
                              color: Color(0xFF006B3F),
                            ),
                            const SizedBox(width: 14),

                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    companyName,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF006B3F),
                                    ),
                                  ),

                                  const SizedBox(height: 5),

                                  Text('TIN: $tin'),

                                  Text('Tax Category: $category'),

                                  if (businessType.isNotEmpty)
                                    Text(
                                      'Business Type: $businessType',
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 18),

                    // FINANCIAL SUMMARY
                    const Text(
                      'Financial Summary',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 12),

                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        _summaryCard(
                          'Total Sales',
                          _totalSales,
                          Colors.green.shade700,
                          Icons.trending_up,
                        ),

                        _summaryCard(
                          'Total Purchases',
                          _totalPurchases,
                          Colors.blue.shade700,
                          Icons.shopping_cart,
                        ),

                        _summaryCard(
                          vatLabel,
                          _netVat.abs(),
                          vatColor,
                          Icons.account_balance,
                        ),

                        _summaryCard(
                          'Output VAT',
                          _outputVat,
                          Colors.deepOrange,
                          Icons.arrow_upward,
                        ),

                        _summaryCard(
                          'Input VAT',
                          _inputVat,
                          Colors.indigo,
                          Icons.arrow_downward,
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // MODULES
                    const Text(
                      'Accounting & Tax Modules',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 12),

                    GridView.count(
                      shrinkWrap: true,
                      physics:
                          const NeverScrollableScrollPhysics(),

                      crossAxisCount:
                          MediaQuery.of(context).size.width > 900
                              ? 3
                              : 2,

                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 2.1,

                      children: [

                        _moduleTile(
                          title: 'Sales & Output VAT',
                          subtitle: 'Sales Invoices and VAT',
                          icon: Icons.point_of_sale,
                          color: const Color(0xFF006B3F),
                          onTap: () {
                            _openModule(
                              const SalesScreen(),
                            );
                          },
                        ),

                        _moduleTile(
                          title: 'Purchases & Input VAT',
                          subtitle: 'Purchases, Expenses, WHT',
                          icon: Icons.shopping_cart_checkout,
                          color: Colors.indigo,
                          onTap: () {
                            _openModule(
                              const PurchasesScreen(),
                            );
                          },
                        ),

                        _moduleTile(
                          title: 'Maintain & Master Data',
                          subtitle: 'Accounts, Parties, Assets',
                          icon: Icons.account_tree,
                          color: Colors.teal,
                          onTap: () {
                            _openModule(
                              const MaintainScreen(),
                            );
                          },
                        ),

                        _moduleTile(
                          title: 'Payroll & Pension',
                          subtitle: 'EIT and Pension',
                          icon: Icons.people_alt,
                          color: Colors.deepPurple,
                          onTap: () {
                            _openModule(
                              const PayrollScreen(),
                            );
                          },
                        ),

                        _moduleTile(
                          title: 'Accounting Tasks',
                          subtitle: 'Journals and Bank Reconciliation',
                          icon: Icons.book,
                          color: Colors.brown,
                          onTap: () {
                            _openModule(
                              const AccountingTasksScreen(),
                            );
                          },
                        ),

                        _moduleTile(
                          title: 'Tax Audit & IFRS Reports',
                          subtitle: 'VAT, WHT and Financial Reports',
                          icon: Icons.analytics,
                          color: Colors.red,
                          onTap: () {
                            _openModule(
                              const ReportsScreen(),
                            );
                          },
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // FOOTER
                    const Center(
                      child: Text(
                        'ET Tax & VAT Accounting System',
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _summaryCard(
    String title,
    double value,
    Color color,
    IconData icon,
  ) {
    return Container(
      width: 240,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.grey.shade300,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                color: color,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: Colors.grey.shade700,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          Text(
            'ETB ${value.toStringAsFixed(2)}',
            style: TextStyle(
              fontSize: 17,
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
          padding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 10,
          ),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withOpacity(0.12),
                child: Icon(
                  icon,
                  color: color,
                ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),

                    const SizedBox(height: 3),

                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                      ),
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

