import 'dart:io';
import 'package:flutter/material.dart';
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

  // ለ Windows እና Linux ኮምፒውተሮች SQLite ማስነሻ
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  runApp(const ETTaxAccountingApp());
}

class ETTaxAccountingApp extends StatelessWidget {
  const ETTaxAccountingApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ET Tax & VAT Accounting',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1B5E20)),
        useMaterial3: true,
      ),
      home: const AppStartupRouter(),
    );
  }
}

class AppStartupRouter extends StatefulWidget {
  const AppStartupRouter({super.key});

  @override
  State<AppStartupRouter> createState() => _AppStartupRouterState();
}

class _AppStartupRouterState extends State<AppStartupRouter> {
  bool _isLoading = true;
  bool _isActivated = false;
  bool _hasCompany = false;

  @override
  void initState() {
    super.initState();
    _checkAppState();
  }

  Future<void> _checkAppState() async {
    final db = await DatabaseHelper.instance.database;

    // 1. Activation ማረጋገጥ
    final actRows = await db.query(
      'app_settings',
      where: 'key = ?',
      whereArgs: ['is_activated'],
    );
    final activated = actRows.isNotEmpty && actRows.first['value'] == 'true';

    // 2. Company መመዝገቡን ማረጋገጥ
    final compRows = await db.query('company', limit: 1);

    if (mounted) {
      setState(() {
        _isActivated = activated;
        _hasCompany = compRows.isNotEmpty;
        _isLoading = false;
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
        nextScreen: _hasCompany
            ? const MainDashboardScreen()
            : const CompanySetupScreen(),
      );
        }
    }
    if (!_hasCompany) {
      return const CompanySetupScreen();
    }
    return const MainDashboardScreen();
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
  final _vatController = TextEditingController();
  final _addressController = TextEditingController();
  final _capitalController = TextEditingController(text: '0');

  String _businessType = 'Merchandise';
  String _taxCategory = 'Category A';
  String _entityType = 'PLC';
  bool _isVatRegistered = true;
    Future<void> _saveCompany() async {
    if (!_formKey.currentState!.validate()) return;

    try {
      final db = await DatabaseHelper.instance.database;
      final vatNo = _vatController.text.trim();
      final isVatReg = vatNo.isNotEmpty || _isVatRegistered;

      await db.insert('company', {
        'name': _nameController.text.trim(),
        'tin': _tinController.text.trim(),
        'vat_number': vatNo,
        'address': _addressController.text.trim(),
        'tax_category': _taxCategory,
        'taxpayer_category': _taxCategory,
        'business_type': _businessType,
        'entity_type': _entityType,
        'is_vat_registered': isVatReg ? 1 : 0,
        'fiscal_year_start': '2018-01-01',
        'capital': double.tryParse(_capitalController.text.trim()) ?? 0.0,
      });

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const MainDashboardScreen()),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('ስህተት ተፈጥሯል: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('የድርጅት መረጃ መመዝገቢያ (Company Setup)'),
        backgroundColor: const Color(0xFF1B5E20),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'የድርጅቱ ስም (Company Name) *',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => v == null || v.trim().isEmpty ? 'የድርጅቱን ስም ያስገቡ' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _tinController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'የግብር ከፋይ መለያ ቁጥር (TIN) *',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => v == null || v.trim().isEmpty ? 'TIN ቁጥር ያስገቡ' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _vatController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'የ VAT ምዝገባ ቁጥር (VAT No - ከሌለ ባዶ ይተዉት)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _addressController,
                decoration: const InputDecoration(
                  labelText: 'አድራሻ (ከተማ / ክፍለ ከተማ / ወረዳ)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _entityType,
                decoration: const InputDecoration(
                  labelText: 'የድርጅት ሕጋዊ ዓይነት (Entity Type)',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'Sole Proprietorship', child: Text('Sole Proprietorship (የግል ንግድ)')),
                  DropdownMenuItem(value: 'PLC', child: Text('PLC (ኃ/የተ/የግ/ማ)')),
                  DropdownMenuItem(value: 'Share Company', child: Text('Share Company (አክሲዮን ማህበር)')),
                  DropdownMenuItem(value: 'Partnership', child: Text('Partnership (የሽርክና ማህበር)')),
                  DropdownMenuItem(value: 'NGO', child: Text('NGO (መንግስታዊ ያልሆነ ድርጅት)')),
                ],
                onChanged: (val) => setState(() => _entityType = val!),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _businessType,
                decoration: const InputDecoration(
                  labelText: 'የስራ ዘርፍ (Business Type)',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'Merchandise', child: Text('ንግድ (Merchandise)')),
                  DropdownMenuItem(value: 'Service', child: Text('አገልግሎት (Service)')),
                  DropdownMenuItem(value: 'Manufacturing', child: Text('ማምረቻ (Manufacturing)')),
                ],
                onChanged: (val) => setState(() => _businessType = val!),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _taxCategory,
                decoration: const InputDecoration(
                  labelText: 'የግብር ከፋይ ደረጃ (Taxpayer Category)',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'Category A', child: Text('ደረጃ ሀ (Category A)')),
                  DropdownMenuItem(value: 'Category B', child: Text('ደረጃ ለ (Category B)')),
                ],
                onChanged: (val) => setState(() => _taxCategory = val!),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _capitalController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'መነሻ ካፒታል (Initial Capital - ETB)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: _saveCompany,
                icon: const Icon(Icons.save),
                label: const Text('መረጃውን አስቀምጥ (Save Company)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1B5E20),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ],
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
    final rows = await db.query('company', limit: 1);
    if (rows.isNotEmpty && mounted) {
      setState(() => _company = rows.first);
    }
  }

  @override
  Widget build(BuildContext context) {
    final compName = _company?['name'] ?? 'ET Tax & VAT Accounting';
    final tin = _company?['tin'] ?? '';
    final entity = _company?['entity_type'] ?? '';

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(compName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text('TIN: $tin | $entity', style: const TextStyle(fontSize: 12)),
          ],
        ),
        backgroundColor: const Color(0xFF1B5E20),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.backup),
            tooltip: 'Backup Database',
            onPressed: () async {
              final path = await DatabaseHelper.instance.backupDatabase();
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Backup ተቀምጧል: $path')),
              );
            },
          ),
        ],
      ),
      body: GridView.count(
        padding: const EdgeInsets.all(16),
        crossAxisCount: MediaQuery.of(context).size.width > 600 ? 3 : 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        children: [
          _buildMenuCard('ሽያጭ (Sales)', Icons.point_of_sale, Colors.green, const SalesScreen()),
          _buildMenuCard('ግዢ (Purchases)', Icons.shopping_cart, Colors.blue, const PurchasesScreen()),
          _buildMenuCard('ደመወዝ (Payroll)', Icons.people, Colors.orange, const PayrollScreen()),
          _buildMenuCard('Maintain (ደንበኞች/ዕቃዎች)', Icons.inventory, Colors.purple, const MaintainScreen()),
          _buildMenuCard('Accounting Tasks', Icons.account_balance, Colors.teal, const AccountingTasksScreen()),
          _buildMenuCard('ሪፖርቶች (Reports)', Icons.bar_chart, Colors.redAccent, const ReportsScreen()),
        ],
      ),
    );
  }

  Widget _buildMenuCard(String title, IconData icon, Color color, Widget screen) {
    return Card(
      elevation: 3,
      child: InkWell(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => screen)),
        borderRadius: BorderRadius.circular(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: color.withOpacity(0.15),
              child: Icon(icon, size: 30, color: color),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
          ],
        ),
      ),
    );
  }
}
