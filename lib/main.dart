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

  // Initialize SQLite for Windows/Linux/macOS desktop platforms
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  // Ensure database and default data (Customer, Vendor, Inventory) are initialized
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
          seedColor: const Color(0xFF1B5E20),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          centerTitle: false,
          elevation: 2,
        ),
      ),
      home: const AuthGateScreen(),
    );
  }
}

/// Checks activation and password lock status before showing the Dashboard
class AuthGateScreen extends StatefulWidget {
  const AuthGateScreen({super.key});

  @override
  State<AuthGateScreen> createState() => _AuthGateScreenState();
}

class _AuthGateScreenState extends State<AuthGateScreen> {
  final TextEditingController _passwordController = TextEditingController();
  bool _isLoading = true;
  bool _isActivated = true;
  bool _hasPassword = false;
  String? _savedPassword;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _checkSecurityState();
  }

  Future<void> _checkSecurityState() async {
    final db = await DatabaseHelper.instance.database;
    final settings = await db.query('app_settings');

    String? password;
    bool activated = true;

    for (var row in settings) {
      if (row['key'] == 'app_password' &&
          row['value'] != null &&
          (row['value'] as String).isNotEmpty) {
        password = row['value'] as String;
      }
      if (row['key'] == 'is_activated') {
        activated = row['value'] == '1' || row['value'] == 'true';
      }
    }

    if (mounted) {
      setState(() {
        _isActivated = activated;
        _savedPassword = password;
        _hasPassword = password != null && password.isNotEmpty;
        _isLoading = false;
      });
    }
  }

  void _verifyPassword() {
    if (_passwordController.text == _savedPassword) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const MainDashboardScreen()),
      );
    } else {
      setState(() {
        _errorText = 'Incorrect password. Please try again.';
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

    if (!_isActivated) {
      return ActivationScreen(
        nextScreen: _hasPassword
            ? const AuthGateScreen()
            : const MainDashboardScreen(),
      );
    }

    if (!_hasPassword) {
      return const MainDashboardScreen();
    }

    return Scaffold(
      appBar: AppBar(title: const Text('System Login')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Card(
            margin: const EdgeInsets.all(24),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.lock_outline, size: 48, color: Color(0xFF1B5E20)),
                  const SizedBox(height: 16),
                  const Text(
                    'ET Tax & VAT Accounting',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _passwordController,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: 'Enter Active User Password',
                      border: const OutlineInputBorder(),
                      errorText: _errorText,
                    ),
                    onSubmitted: (_) => _verifyPassword(),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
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
}

/// Main Dashboard with Company Profile Setup, Password Settings & Accounting Navigation
class MainDashboardScreen extends StatefulWidget {
  const MainDashboardScreen({super.key});

  @override
  State<MainDashboardScreen> createState() => _MainDashboardScreenState();
}

class _MainDashboardScreenState extends State<MainDashboardScreen> {
  Map<String, dynamic>? _company;
  bool _loadingCompany = true;

  @override
  void initState() {
    super.initState();
    _loadCompanyProfile();
  }

  Future<void> _loadCompanyProfile() async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query('company', limit: 1);
    if (mounted) {
      setState(() {
        _company = rows.isNotEmpty ? rows.first : null;
        _loadingCompany = false;
      });
    }
  }

  void _openPasswordDialog() async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query('app_settings', where: 'key = ?', whereArgs: ['app_password']);
    final currentPwd = rows.isNotEmpty ? (rows.first['value'] ?? '').toString() : '';
    final pwdCtrl = TextEditingController(text: currentPwd);

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('System Password Security'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Set a password to lock the accounting system on startup. Leave blank to disable password lock.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: pwdCtrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Active User Password',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              await db.insert(
                'app_settings',
                {'key': 'app_password', 'value': pwdCtrl.text.trim()},
                conflictAlgorithm: ConflictAlgorithm.replace,
              );
              if (ctx.mounted) {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Password security updated')),
                );
              }
            },
            child: const Text('Save Password'),
          ),
        ],
      ),
    );
  }
  void _openCompanySetupDialog() {
    final nameCtrl = TextEditingController(text: _company?['name'] ?? '');
    final tinCtrl = TextEditingController(text: _company?['tin'] ?? '');
    final vatCtrl = TextEditingController(text: _company?['vat_number'] ?? '');
    final addressCtrl = TextEditingController(text: _company?['address'] ?? '');
    String taxCategory = _company?['category'] ?? 'Category A';
    String entityType = _company?['entity_type'] ?? 'PLC / Private Limited';
    String businessType = _company?['business_type'] ?? 'Merchandise';

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Company Profile Setup'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Company / Taxpayer Name *',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: tinCtrl,
                      decoration: const InputDecoration(
                        labelText: 'TIN Number *',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: vatCtrl,
                      decoration: const InputDecoration(
                        labelText: 'VAT Registration No.',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: addressCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Business Address (Sub-city / Woreda)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: taxCategory,
                      decoration: const InputDecoration(
                        labelText: 'Taxpayer Category',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'Category A', child: Text('Category A')),
                        DropdownMenuItem(value: 'Category B', child: Text('Category B')),
                      ],
                      onChanged: (val) {
                        if (val != null) setDialogState(() => taxCategory = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: entityType,
                      decoration: const InputDecoration(
                        labelText: 'Legal Entity Type',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'Sole Proprietorship', child: Text('Sole Proprietorship')),
                        DropdownMenuItem(value: 'PLC / Private Limited', child: Text('PLC / Private Limited')),
                        DropdownMenuItem(value: 'Share Company (S.C.)', child: Text('Share Company (S.C.)')),
                        DropdownMenuItem(value: 'Partnership / NGO', child: Text('Partnership / NGO')),
                      ],
                      onChanged: (val) {
                        if (val != null) setDialogState(() => entityType = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: businessType,
                      decoration: const InputDecoration(
                        labelText: 'Business Type',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'Service', child: Text('Service')),
                        DropdownMenuItem(value: 'Merchandise', child: Text('Merchandise')),
                        DropdownMenuItem(value: 'Manufacturing', child: Text('Manufacturing')),
                      ],
                      onChanged: (val) {
                        if (val != null) setDialogState(() => businessType = val);
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () async {
                    if (nameCtrl.text.trim().isEmpty || tinCtrl.text.trim().isEmpty) {
                      return;
                    }
                    final db = await DatabaseHelper.instance.database;
                    final data = {
                      'name': nameCtrl.text.trim(),
                      'tin': tinCtrl.text.trim(),
                      'vat_number': vatCtrl.text.trim(),
                      'address': addressCtrl.text.trim(),
                      'category': taxCategory,
                      'entity_type': entityType,
                      'business_type': businessType,
                      'is_vat_registered': 1,
                    };

                    if (_company == null) {
                      await db.insert('company', data);
                    } else {
                      await db.update(
                        'company',
                        data,
                        where: 'id = ?',
                        whereArgs: [_company!['id']],
                      );
                    }

                    if (ctx.mounted) Navigator.pop(ctx);
                    _loadCompanyProfile();
                  },
                  child: const Text('Save Profile'),
                ),
              ],
            );
          },
        );
      },
    );
  }
 
    @override
  Widget build(BuildContext context) {
    final modules = [
      _NavModule(
        title: 'Sales & Invoicing',
        subtitle: 'VAT (15%, 0%, Exempt), 3% WHT & Returns',
        icon: Icons.point_of_sale,
        color: Colors.green.shade700,
        screen: const SalesScreen(),
      ),
      _NavModule(
        title: 'Purchases & Expenses',
        subtitle: 'Input VAT, 3% / 30% WHT & Returns',
        icon: Icons.shopping_cart_checkout,
        color: Colors.orange.shade800,
        screen: const PurchasesScreen(),
      ),
      _NavModule(
        title: 'Maintain',
        subtitle: 'Chart of Accounts, Customers, Vendors, Inventory',
        icon: Icons.folder_shared,
        color: Colors.blue.shade700,
        screen: const MaintainScreen(),
      ),
      _NavModule(
        title: 'Payroll & Pension',
        subtitle: 'Allowances, Taxable Gross Pay, 7% & 11% Pension',
        icon: Icons.payments,
        color: Colors.teal.shade700,
        screen: const PayrollScreen(),
      ),
      _NavModule(
        title: 'Accounting Tasks',
        subtitle: 'Sources of Documents, Receipts/Payments, Bank Recon, Closing',
        icon: Icons.account_balance,
        color: Colors.indigo.shade700,
        screen: const AccountingTasksScreen(),
      ),
      _NavModule(
        title: 'Tax & IFRS Reports',
        subtitle: '3-Line Header, 4 IFRS Statements, VAT, WHT & Audits',
        icon: Icons.assessment,
        color: Colors.purple.shade700,
        screen: const ReportsScreen(),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('ET Tax & VAT Accounting'),
        actions: [
          IconButton(
            tooltip: 'Password Security',
            icon: const Icon(Icons.lock),
            onPressed: _openPasswordDialog,
          ),
          IconButton(
            tooltip: 'Company Profile Setup',
            icon: const Icon(Icons.business),
            onPressed: _openCompanySetupDialog,
          ),
        ],
      ),
      body: _loadingCompany
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.apartment, size: 36),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _company == null
                            ? const Text(
                                'No company profile set. Tap Setup to configure TIN, Category, and Address.',
                                style: TextStyle(fontWeight: FontWeight.w500),
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _company!['name'] ?? 'Unnamed Company',
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'TIN: ${_company!['tin'] ?? '-'}  |  ${_company!['category'] ?? 'Category A'}  |  ${_company!['business_type'] ?? 'Merchandise'}',
                                  ),
                                  if ((_company!['address'] ?? '').toString().isNotEmpty)
                                    Text('Address: ${_company!['address']}'),
                                ],
                              ),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: _openCompanySetupDialog,
                        icon: const Icon(Icons.edit, size: 18),
                        label: const Text('Setup'),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 340,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 2.1,
                    ),
                    itemCount: modules.length,
                    itemBuilder: (context, index) {
                      final mod = modules[index];
                      return Card(
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => mod.screen),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: mod.color.withOpacity(0.15),
                                  foregroundColor: mod.color,
                                  radius: 24,
                                  child: Icon(mod.icon),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        mod.title,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        mod.subtitle,
                                        style: Theme.of(context).textTheme.bodySmall,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

class _NavModule {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Widget screen;

  const _NavModule({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.screen,
  });
}

  
