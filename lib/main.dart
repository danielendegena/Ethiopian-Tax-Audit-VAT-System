import 'package:flutter/material.dart';
import 'database_helper.dart';
import 'sales_screen.dart';
import 'purchases_screen.dart';
import 'reports_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DatabaseHelper.instance.database;
  runApp(const EtTaxAccountingApp());
}

class EtTaxAccountingApp extends StatelessWidget {
  const EtTaxAccountingApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ET Tax & IFRS Accounting',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: const MainDashboardScreen(),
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
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCompany();
  }

  Future<void> _loadCompany() async {
    final company = await DatabaseHelper.instance.getCompany();
    setState(() {
      _company = company;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_company == null) {
      return CompanySetupScreen(onSaved: _loadCompany);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_company!['name'] ?? 'ET Tax Accounting'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Company Settings',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CompanySetupScreen(
                    existingCompany: _company,
                    onSaved: _loadCompany,
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TIN: ${_company!['tin']}  |  Category: ${_company!['category']}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'VAT Registered: ${_company!['vat_registered'] == 1 ? "Yes (15%)" : "No"}',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: GridView.count(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                children: [
                  _buildMenuCard(
                    title: 'Sales & Revenue',
                    subtitle: '15% VAT, 0%, Exempt & 3% WHT',
                    icon: Icons.point_of_sale,
                    color: Colors.green,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SalesScreen()),
                    ),
                  ),
                  _buildMenuCard(
                    title: 'Purchases & Assets',
                    subtitle: 'Expenses, WHT (3%/30%) & Fixed Assets',
                    icon: Icons.shopping_cart,
                    color: Colors.orange,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const PurchasesScreen()),
                    ),
                  ),
                  _buildMenuCard(
                    title: 'Payroll & Pension',
                    subtitle: 'Income Tax (>2,000 ETB) & 7%/11%',
                    icon: Icons.people,
                    color: Colors.blue,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const PayrollScreen()),
                    ),
                  ),
                  _buildMenuCard(
                    title: 'Tax & IFRS Reports',
                    subtitle: 'VAT/WHT Audits & 4 IFRS Statements',
                    icon: Icons.analytics,
                    color: Colors.purple,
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
      ),
    );
  }

  Widget _buildMenuCard({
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
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.all(14.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: color.withOpacity(0.15),
                child: Icon(icon, size: 28, color: color),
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
                style: TextStyle(fontSize: 11, color: Colors.grey[700]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- COMPANY SETUP SCREEN (CATEGORY A & B) ---
class CompanySetupScreen extends StatefulWidget {
  final Map<String, dynamic>? existingCompany;
  final VoidCallback onSaved;

  const CompanySetupScreen({
    super.key,
    this.existingCompany,
    required this.onSaved,
  });

  @override
  State<CompanySetupScreen> createState() => _CompanySetupScreenState();
}

class _CompanySetupScreenState extends State<CompanySetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _tinController = TextEditingController();
  final _capitalController = TextEditingController(text: '0');
  String _category = 'Category A';
  bool _vatRegistered = true;

  @override
  void initState() {
    super.initState();
    if (widget.existingCompany != null) {
      _nameController.text = widget.existingCompany!['name'] ?? '';
      _tinController.text = widget.existingCompany!['tin'] ?? '';
      _category = widget.existingCompany!['category'] ?? 'Category A';
      _vatRegistered = (widget.existingCompany!['vat_registered'] ?? 1) == 1;
    }
  }

  Future<void> _saveCompany() async {
    if (!_formKey.currentState!.validate()) return;

    await DatabaseHelper.instance.saveCompany({
      'name': _nameController.text.trim(),
      'tin': _tinController.text.trim(),
      'category': _category,
      'vat_registered': _vatRegistered ? 1 : 0,
      'opening_capital': double.tryParse(_capitalController.text) ?? 0.0,
    });

    widget.onSaved();
    if (mounted && Navigator.canPop(context)) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Company & Tax Profile Setup')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Business / Company Name',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => v == null || v.isEmpty ? 'Enter company name' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _tinController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'TIN Number (10 Digits)',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => v == null || v.isEmpty ? 'Enter TIN' : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _category,
                decoration: const InputDecoration(
                  labelText: 'Taxpayer Category',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'Category A',
                    child: Text('Category A (Turnover >= 2,000,000 ETB)'),
                  ),
                  DropdownMenuItem(
                    value: 'Category B',
                    child: Text('Category B (Turnover < 2,000,000 ETB)'),
                  ),
                ],
                onChanged: (val) => setState(() => _category = val!),
              ),
              child: ListView(
children: [
TextField(
controller: _empNameController,
decoration: const InputDecoration(
labelText: 'Employee Full Name',
border: OutlineInputBorder(),
),
),
const SizedBox(height: 12),
TextField(
controller: basicSalaryController,
keyboardType: TextInputType.number,
decoration: const InputDecoration(
labelText: 'Basic Salary (ETB)',
border: OutlineInputBorder(),
),
onChanged: () => _calculatePayroll(),
),
const SizedBox(height: 12),
TextField(
controller: allowanceController,
keyboardType: TextInputType.number,
decoration: const InputDecoration(
labelText: 'Taxable Allowance (ETB)',
border: OutlineInputBorder(),
),
onChanged: () => _calculatePayroll(),
),
const SizedBox(height: 16),
Card(
color: Colors.blue.shade50,
child: Padding(
padding: const EdgeInsets.all(16.0),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Text('Income Tax (Payable): ${_incomeTax.toStringAsFixed(2)} ETB'),
Text('Employee Pension (7%): ${_empPension.toStringAsFixed(2)} ETB'),
Text('Employer Pension (11%): ${_employerPension.toStringAsFixed(2)} ETB'),
const Divider(),
Text(
'Net Salary Paid: ${_netPay.toStringAsFixed(2)} ETB',
style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
),
],
),
),
),
const SizedBox(height: 16),
ElevatedButton.icon(
onPressed: _recordPayroll,
icon: const Icon(Icons.check_circle),
label: const Text('Post Payroll to Ledger'),
style: ElevatedButton.styleFrom(
padding: const EdgeInsets.symmetric(vertical: 14),
),
),
],
),
),
);
}
}
