import 'dart:io';
import 'package:flutter/foundation.dart';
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
  if (!kIsWeb && (Platform.isWindows || Platform.isLinux)) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  runApp(const ETTaxAuditApp());
}

class ETTaxAuditApp extends StatelessWidget {
  const ETTaxAuditApp({super.key});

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
          backgroundColor: Color(0xFF1B5E20),
          foregroundColor: Colors.white,
          elevation: 2,
        ),
      ),
      home: const SecurityGateScreen(),
    );
  }
}

class SecurityGateScreen extends StatefulWidget {
  const SecurityGateScreen({super.key});

  @override
  State<SecurityGateScreen> createState() => _SecurityGateScreenState();
}

class _SecurityGateScreenState extends State<SecurityGateScreen> {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;
  bool _checking = true;
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _checkSecurity();
  }

  Future<void> _checkSecurity() async {
    final db = await _dbHelper.database;
    final users = await db.query('users');
    if (users.isEmpty) {
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const MainDashboardScreen()),
        );
      }
    } else {
      setState(() {
        _checking = false;
      });
    }
  }
    Future<void> _attemptLogin() async {
    final db = await _dbHelper.database;
    final res = await db.query(
      'users',
      where: 'username = ? AND password = ?',
      whereArgs: [_userCtrl.text.trim(), _passCtrl.text.trim()],
    );
    if (res.isNotEmpty) {
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const MainDashboardScreen()),
        );
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Invalid Username or Password!'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('ET Tax & VAT Security Login')),
      body: Center(
        child: Card(
          margin: const EdgeInsets.all(24),
          child: Container(
            width: 400,
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock, size: 54, color: Color(0xFF1B5E20)),
                const SizedBox(height: 12),
                const Text(
                  'Company Security Login',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _userCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Username',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.person),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Password',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.key),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1B5E20),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: _attemptLogin,
                    child: const Text('Unlock & Enter System'),
                  ),
                ),
              ],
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
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;
  Map<String, dynamic>? _companyData;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCompanyProfile();
  }

  Future<void> _loadCompanyProfile() async {
    setState(() => _isLoading = true);
    final db = await _dbHelper.database;
    final companies = await db.query('company', limit: 1);
    setState(() {
      _companyData = companies.isNotEmpty ? companies.first : null;
      _isLoading = false;
    });
  }
    void _showUserSecurityDialog() async {
    final db = await _dbHelper.database;
    final users = List<Map<String, dynamic>>.from(await db.query('users'));
    final userCtrl = TextEditingController();
    final passCtrl = TextEditingController();

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Company Users & Security Password'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: userCtrl,
                  decoration: const InputDecoration(
                    labelText: 'New Username',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Password',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  icon: const Icon(Icons.save),
                  label: const Text('Activate / Save User Password'),
                  onPressed: () async {
                    if (userCtrl.text.trim().isEmpty || passCtrl.text.trim().isEmpty) return;
                    await db.insert(
                      'users',
                      {
                        'username': userCtrl.text.trim(),
                        'password': passCtrl.text.trim(),
                        'role': 'Admin',
                      },
                      conflictAlgorithm: ConflictAlgorithm.replace,
                    );
                    userCtrl.clear();
                    passCtrl.clear();
                    final updated = await db.query('users');
                    setDialogState(() {
                      users.clear();
                      users.addAll(updated);
                    });
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Password Security Activated!'),
                          backgroundColor: Colors.green,
                        ),
                      );
                    }
                  },
                ),
                const Divider(height: 24),
                const Text('Active Users:', style: TextStyle(fontWeight: FontWeight.bold)),
                ...users.map((u) => ListTile(
                      dense: true,
                      leading: const Icon(Icons.verified_user, color: Colors.green),
                      title: Text(u['username'].toString()),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () async {
                          await db.delete('users', where: 'id = ?', whereArgs: [u['id']]);
                          final updated = await db.query('users');
                          setDialogState(() {
                            users.clear();
                            users.addAll(updated);
                          });
                        },
                      ),
                    )),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
          ],
        ),
      ),
    );
  }

  void _showCompanySetupDialog() {
    final nameCtrl = TextEditingController(text: _companyData?['name'] ?? '');
    final tinCtrl = TextEditingController(text: _companyData?['tin'] ?? '');
    final vatRegCtrl = TextEditingController(text: _companyData?['vat_number'] ?? '');
    final addressCtrl = TextEditingController(text: _companyData?['address'] ?? '');

    String taxpayerCategory = _companyData?['category'] ?? 'Category A';
    String entityType = _companyData?['entity_type'] ?? 'Merchandise';

    showDialog(
      context: context,
      barrierDismissible: _companyData != null,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Company & Tax Profile Setup'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Company / Business Name *',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: tinCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'TIN Number (10 Digits) *',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: vatRegCtrl,
                  decoration: const InputDecoration(
                    labelText: 'VAT Registration Number',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: addressCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Business Address (City, Sub-city, Woreda)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: taxpayerCategory,
                  decoration: const InputDecoration(
                    labelText: 'Taxpayer Category',
                    border: OutlineInputBorder(),
                  ),
                  items: ['Category A', 'Category B']
                      .map((cat) => DropdownMenuItem(value: cat, child: Text(cat)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => taxpayerCategory = val);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: entityType,
                  decoration: const InputDecoration(
                    labelText: 'Business / Entity Type',
                    border: OutlineInputBorder(),
                  ),
                  items: ['Service', 'Merchandise', 'Manufacturing']
                      .map((type) => DropdownMenuItem(value: type, child: Text(type)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => entityType = val);
                  },
                ),
              ],
            ),
          ),
          actions: [
            if (_companyData != null)
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty || tinCtrl.text.trim().isEmpty) return;
                final db = await _dbHelper.database;
                final data = {
                  'name': nameCtrl.text.trim(),
                  'tin': tinCtrl.text.trim(),
                  'vat_number': vatRegCtrl.text.trim(),
                  'address': addressCtrl.text.trim(),
                  'category': taxpayerCategory,
                  'entity_type': entityType,
                };
                if (_companyData == null) {
                  await db.insert('company', data);
                } else {
                  await db.update('company', data, where: 'id = ?', whereArgs: [_companyData!['id']]);
                }
                if (context.mounted) Navigator.pop(context);
                _loadCompanyProfile();
              },
              child: const Text('Save Profile'),
            ),
          ],
        ),
      ),
    );
  }
    @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ET Tax & VAT Accounting'),
        actions: [
          IconButton(
            icon: const Icon(Icons.security),
            tooltip: 'Company Users & Password Security',
            onPressed: _showUserSecurityDialog,
          ),
          IconButton(
            icon: const Icon(Icons.business),
            tooltip: 'Company Setup',
            onPressed: _showCompanySetupDialog,
          ),
          IconButton(
            icon: const Icon(Icons.verified_user),
            tooltip: 'License & Activation',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const ActivationScreen(nextScreen: MainDashboardScreen()),
              ),
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  color: const Color(0xFFE8F5E9),
                  child: _companyData == null
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Expanded(
                              child: Text(
                                'No company profile configured. Set up your TIN, Category, and Business Type.',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                            ElevatedButton(
                              onPressed: _showCompanySetupDialog,
                              child: const Text('Setup Now'),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _companyData!['name'] ?? '',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1B5E20),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'TIN: ${_companyData!['tin']}  |  ${_companyData!['category']}  |  ${_companyData!['entity_type'] ?? 'Merchandise'}',
                              style: const TextStyle(fontWeight: FontWeight.w500),
                            ),
                            if ((_companyData!['address'] ?? '').toString().isNotEmpty)
                              Text(
                                'Address: ${_companyData!['address']}',
                                style: const TextStyle(color: Colors.black54, fontSize: 13),
                              ),
                          ],
                        ),
                ),
                Expanded(
                  child: GridView.count(
                    padding: const EdgeInsets.all(16),
                    crossAxisCount: MediaQuery.of(context).size.width > 700 ? 3 : 2,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                    children: [
                      _buildModuleCard(
                        title: 'Sales & Invoicing',
                        subtitle: '15% VAT, 0%, Exempt & 3% WHT',
                        icon: Icons.point_of_sale,
                        color: Colors.green.shade700,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const SalesScreen()),
                        ),
                      ),
                      _buildModuleCard(
                        title: 'Purchases & Expenses',
                        subtitle: 'Input VAT & 3%/30% WHT',
                        icon: Icons.shopping_cart_checkout,
                        color: Colors.orange.shade800,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const PurchasesScreen()),
                        ),
                      ),
                      _buildModuleCard(
                        title: 'Maintain Records',
                        subtitle: 'Accounts, Customers, Vendors, Items, Assets',
                        icon: Icons.folder_shared,
                        color: Colors.blue.shade800,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const MaintainScreen()),
                        ),
                      ),
                      _buildModuleCard(
                        title: 'Payroll & Pension',
                        subtitle: 'ET Tax Brackets & 7%/11% Pension',
                        icon: Icons.payments,
                        color: Colors.purple.shade700,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const PayrollScreen()),
                        ),
                      ),
                      _buildModuleCard(
                        title: 'Accounting Tasks',
                        subtitle: 'Journal Entries & Fixed Asset Depreciation',
                        icon: Icons.account_balance,
                        color: Colors.teal.shade700,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const AccountingTasksScreen()),
                        ),
                      ),
                      _buildModuleCard(
                        title: 'Tax Audit & IFRS Reports',
                        subtitle: 'VAT/WHT, Payroll Sheet & 4 IFRS Statements',
                        icon: Icons.analytics,
                        color: Colors.red.shade800,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const ReportsScreen()),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildModuleCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: color.withOpacity(0.12),
                child: Icon(icon, size: 30, color: color),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

