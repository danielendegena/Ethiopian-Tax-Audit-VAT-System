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
  const ETTaxAccountingApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ET Tax & VAT Accounting',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
      ),
      home: const ActivationScreen(nextScreen: MainDashboardScreen()),
    );
  }
}

class MainDashboardScreen extends StatefulWidget {
  const MainDashboardScreen({Key? key}) : super(key: key);

  @override
  State<MainDashboardScreen> createState() => _MainDashboardScreenState();
}

class _MainDashboardScreenState extends State<MainDashboardScreen> {
  Map<String, dynamic>? _companyData;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCompany();
  }

  Future<void> _loadCompany() async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.query('company', limit: 1);
    setState(() {
      _companyData = res.isNotEmpty ? res.first : null;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_companyData == null) {
      return CompanySetupScreen(onSaved: _loadCompany);
    }

    final vatNo = (_companyData!['vat_number'] ?? '').toString().trim();

    return Scaffold(
      appBar: AppBar(
        title: Text(_companyData!['name'] ?? 'ET Tax & VAT Accounting'),
        backgroundColor: Colors.blue[800],
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.business),
            tooltip: 'የድርጅት መረጃ (Company Setup)',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => CompanySetupScreen(
                    existingData: _companyData,
                    onSaved: () {
                      Navigator.pop(context);
                      _loadCompany();
                    },
                  ),
                ),
              );
            },
          )
        ],
      ),
            body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              color: Colors.blue[50],
              child: ListTile(
                leading: const Icon(Icons.verified_user, color: Colors.blue, size: 36),
                title: Text(
                  '${_companyData!['name']}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                subtitle: Text(
                  'TIN: ${_companyData!['tin']} | VAT No: ${vatNo.isEmpty ? "የለም (Non-VAT)" : vatNo}\n'
                  'ደረጃ: ${_companyData!['taxpayer_category']} | ዘርፍ: ${_companyData!['business_type'] ?? 'Service'}\n'
                  'አድራሻ: ${_companyData!['address'] ?? '-'}',
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text('ዋና ተግባራት (Modules)',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Expanded(
              child: GridView.count(
                crossAxisCount: MediaQuery.of(context).size.width > 600 ? 3 : 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                children: [
                  _buildMenuCard(
                    title: 'ሽያጭ (Sales & VAT)',
                    icon: Icons.point_of_sale,
                    color: Colors.green,
                    onTap: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const SalesScreen())),
                  ),
                  _buildMenuCard(
                    title: 'ግዢ (Purchases & WHT)',
                    icon: Icons.shopping_cart,
                    color: Colors.orange,
                    onTap: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const PurchasesScreen())),
                  ),
                  _buildMenuCard(
                    title: 'ደመወዝ እና ጡረታ\n(Payroll & Pension)',
                    icon: Icons.payments,
                    color: Colors.indigo,
                    onTap: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const PayrollScreen())),
                  ),
                  _buildMenuCard(
                    title: 'የታክስ እና IFRS ሪፖርቶች\n(Reports & Audit)',
                    icon: Icons.analytics,
                    color: Colors.teal,
                    onTap: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const ReportsScreen())),
                  ),
                  _buildMenuCard(
                    title: 'መዝገቦች (Maintain)',
                    icon: Icons.people_alt,
                    color: Colors.purple,
                    onTap: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const MaintainScreen())),
                  ),
                  _buildMenuCard(
                    title: 'የሂሳብ ስራዎች\n(Tasks & Journal)',
                    icon: Icons.account_balance,
                    color: Colors.brown,
                    onTap: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const AccountingTasksScreen())),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuCard({
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Card(
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: color.withOpacity(0.15),
              child: Icon(icon, size: 30, color: color),
            ),
            const SizedBox(height: 12),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          ],
        ),
      ),
    );
  }
}
  class CompanySetupScreen extends StatefulWidget {
  final Map<String, dynamic>? existingData;
  final VoidCallback onSaved;

  const CompanySetupScreen({Key? key, this.existingData, required this.onSaved})
      : super(key: key);

  @override
  State<CompanySetupScreen> createState() => _CompanySetupScreenState();
}

class _CompanySetupScreenState extends State<CompanySetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _tinCtrl = TextEditingController();
  final _vatRegCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  String _category = 'Category A';
  String _businessType = 'Service';

  @override
  void initState() {
    super.initState();
    if (widget.existingData != null) {
      _nameCtrl.text = widget.existingData!['name']?.toString() ?? '';
      _tinCtrl.text = widget.existingData!['tin']?.toString() ?? '';
      _vatRegCtrl.text = widget.existingData!['vat_number']?.toString() ?? '';
      _addressCtrl.text = widget.existingData!['address']?.toString() ?? '';
      _category = (widget.existingData!['tax_category'] ??
              widget.existingData!['taxpayer_category'] ??
              'Category A')
          .toString();
      _businessType = widget.existingData!['business_type']?.toString() ?? 'Service';
    }
  }

  Future<void> _ensureCompanyColumns(dynamic db) async {
    final tableInfo = await db.rawQuery('PRAGMA table_info(company)');
    final existingCols = tableInfo.map((row) => row['name'].toString()).toSet();

    if (!existingCols.contains('vat_number')) {
      await db.execute('ALTER TABLE company ADD COLUMN vat_number TEXT');
    }
    if (!existingCols.contains('address')) {
      await db.execute('ALTER TABLE company ADD COLUMN address TEXT');
    }
    if (!existingCols.contains('business_type')) {
      await db.execute('ALTER TABLE company ADD COLUMN business_type TEXT');
    }
    if (!existingCols.contains('taxpayer_category')) {
      await db.execute('ALTER TABLE company ADD COLUMN taxpayer_category TEXT');
    }
    if (!existingCols.contains('is_vat_registered')) {
      await db.execute('ALTER TABLE company ADD COLUMN is_vat_registered INTEGER DEFAULT 0');
    }
  }

  Future<void> _saveCompany() async {
    if (!_formKey.currentState!.validate()) return;
    try {
      final db = await DatabaseHelper.instance.database;
      await _ensureCompanyColumns(db);

      final vatText = _vatRegCtrl.text.trim();
      final data = {
        'name': _nameCtrl.text.trim(),
        'tin': _tinCtrl.text.trim(),
        'vat_number': vatText,
        'address': _addressCtrl.text.trim(),
        'tax_category': _category,
        'taxpayer_category': _category,
        'business_type': _businessType,
        'is_vat_registered': vatText.isNotEmpty ? 1 : 0,
      };

      if (widget.existingData == null) {
        await db.insert('company', data);
      } else {
        await db.update('company', data,
            where: 'id = ?', whereArgs: [widget.existingData!['id']]);
      }
      widget.onSaved();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('ስህተት ተፈጥሯል: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('የድርጅት መረጃ መመዝገቢያ (Company Setup)')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                    labelText: 'የድርጅቱ ስም (Company Name)',
                    border: OutlineInputBorder()),
                validator: (v) => v!.isEmpty ? 'የድርጅቱን ስም ያስገቡ' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _tinCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'የግብር ከፋይ መለያ ቁጥር (TIN)',
                    border: OutlineInputBorder()),
                validator: (v) => v!.isEmpty ? 'TIN ቁጥር ያስገቡ' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _vatRegCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'የ VAT ምዝገባ ቁጥር (VAT No - ከሌለ ባዶ ይተዉት)',
                    hintText: 'ለምሳሌ: 1234567890',
                    border: OutlineInputBorder()),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _addressCtrl,
                decoration: const InputDecoration(
                    labelText: 'አድራሻ (ከተማ / ክፍለ ከተማ / ወረዳ)',
                    border: OutlineInputBorder()),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                value: _businessType,
                decoration: const InputDecoration(
                    labelText: 'የስራ ዘርፍ (Business Type)',
                    border: OutlineInputBorder()),
                items: const [
                  DropdownMenuItem(value: 'Service', child: Text('አገልግሎት (Service)')),
                  DropdownMenuItem(value: 'Merchandise', child: Text('ንግድ (Merchandise)')),
                  DropdownMenuItem(value: 'Manufacturing', child: Text('ማምረቻ (Manufacturing)')),
                ],
                onChanged: (val) => setState(() => _businessType = val!),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                value: _category,
                decoration: const InputDecoration(
                    labelText: 'የግብር ከፋይ ደረጃ (Taxpayer Category)',
                    border: OutlineInputBorder()),
                items: const [
                  DropdownMenuItem(value: 'Category A', child: Text('ደረጃ ሀ (Category A)')),
                  DropdownMenuItem(value: 'Category B', child: Text('ደረጃ ለ (Category B)')),
                ],
                onChanged: (val) => setState(() => _category = val!),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _saveCompany,
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue[800],
                      foregroundColor: Colors.white),
                  child: const Text('መረጃውን አስቀምጥ (Save Company)',
                      style: TextStyle(fontSize: 16)),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }
}
