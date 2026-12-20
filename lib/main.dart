import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'sales_screen.dart';
import 'purchases_screen.dart';
import 'reports_screen.dart';
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dbHelper = DatabaseHelper();
  final company = await dbHelper.getCompany();
  runApp(ETTaxApp(hasCompany: company != null));
}

class ETTaxApp extends StatelessWidget {
  final bool hasCompany;
  const ETTaxApp({super.key, required this.hasCompany});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ET Tax & Accounting',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1B5E20)),
        useMaterial3: true,
      ),
      home: hasCompany ? const DashboardScreen() : const CompanySetupScreen(),
    );
  }
}

class DatabaseHelper {
  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB();
    return _database!;
  }

  Future<Database> _initDB() async {
    String path = p.join(await getDatabasesPath(), 'et_tax_audit.db');
    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE company(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT,
            tin TEXT,
            vat_number TEXT,
            tax_category TEXT,
            address TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE transactions(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            type TEXT,
            description TEXT,
            amount REAL,
            vat_amount REAL,
            wht_amount REAL,
            date TEXT
          )
        ''');
      },
    );
  }

  Future<void> saveCompany(Map<String, dynamic> data) async {
    final db = await database;
    await db.delete('company');
    await db.insert('company', data);
  }

  Future<Map<String, dynamic>?> getCompany() async {
    final db = await database;
    final res = await db.query('company', limit: 1);
    return res.isNotEmpty ? res.first : null;
  }
}

class CompanySetupScreen extends StatefulWidget {
  const CompanySetupScreen({super.key});

  @override
  State<CompanySetupScreen> createState() => _CompanySetupScreenState();
}

class _CompanySetupScreenState extends State<CompanySetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _tinCtrl = TextEditingController();
  final _vatCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  String _category = 'Category A (ደረጃ ሀ)';

  void _submit() async {
    if (_formKey.currentState!.validate()) {
      await DatabaseHelper().saveCompany({
        'name': _nameCtrl.text,
        'tin': _tinCtrl.text,
        'vat_number': _vatCtrl.text,
        'tax_category': _category,
        'address': _addressCtrl.text,
      });
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const DashboardScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('የድርጅት መመዝገቢያ (Company Setup)')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'የድርጅቱ ስም (Company Name)', border: OutlineInputBorder()),
                validator: (v) => v!.isEmpty ? 'እባክዎ የድርጅቱን ስም ያስገቡ' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _tinCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'የግብር ከፋይ መለያ ቁጥር (TIN)', border: OutlineInputBorder()),
                validator: (v) => v!.isEmpty ? 'እባክዎ TIN ያስገቡ' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _vatCtrl,
                decoration: const InputDecoration(labelText: 'የVAT ምዝገባ ቁጥር (ካለ)', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _category,
                decoration: const InputDecoration(labelText: 'የግብር ከፋይ ደረጃ', border: OutlineInputBorder()),
                items: ['Category A (ደረጃ ሀ)', 'Category B (ደረጃ ለ)', 'Category C (ደረጃ ሐ)']
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) => setState(() => _category = v!),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _addressCtrl,
                decoration: const InputDecoration(labelText: 'አድራሻ (ከተማ / ክፍለ ከተማ)', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _submit,
                style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                child: const Text('መዝግብና ቀጥል (Save & Continue)', style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Map<String, dynamic>? company;
  @override
  void initState() {
    super.initState();
    _loadCompany();
  }

  void _loadCompany() async {
    final data = await DatabaseHelper().getCompany();
    setState(() => company = data);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(company?['name'] ?? 'ET Tax & Audit')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: Colors.green.shade50,
            child: ListTile(
              title: Text('TIN: ${company?['tin'] ?? '-'}', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('ደረጃ: ${company?['tax_category'] ?? '-'} | VAT: ${company?['vat_number'] ?? '-'}'),
            ),
          ),
          const SizedBox(height: 16),
          const Text('ዋና ዋና ክፍሎች (Modules)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
            _moduleTile(
            Icons.point_of_sale,
              'የሽያጭ መዝገብ (Sales & Output VAT)',
              '15% VAT እና ደረሰኝ መመዝገቢያ',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SalesScreen()),
              ),
            ),
             _moduleTile(
              Icons.shopping_cart,
              'የግዥ መዝገብ (Purchases & Input VAT)',
              'ተቀናሽ VAT እና 2% Withholding መዝገብ',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const PurchasesScreen()),
              ),
            ),
            _moduleTile(
              Icons.receipt_long,
              'የVAT ማሳወቂያ (VAT Declaration)',
              'ተሰብሳቢ እና ተከፋይ VAT ማጠቃለያ',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ReportsScreen()),
              ),
            ),
            _moduleTile(
              Icons.fact_check,
              'የታክስ ኦዲት ፍተሻ (Tax Audit Check)',
              'የሂሳብ መዝገብ ትክክለኛነት መፈተሻ',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ReportsScreen()),
              ),
            ),
                        _moduleTile(
              Icons.bar_chart,
              'የፋይናንስ ሪፖርት (Financial Reports)',
              'የትርፍና ኪሳራ መግለጫ (Income Statement)',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ReportsScreen()),
              ),
            ),
          ],
        ),
      ),
    );
  }
  Widget _moduleTile(IconData icon, String title, String subtitle,
      {VoidCallback? onTap}) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: Icon(icon, color: const Color(0xFF1B5E20), size: 32),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: onTap,
      ),
     );
    }
}
