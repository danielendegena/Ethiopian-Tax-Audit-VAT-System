import 'package:flutter/material.dart';
import 'database_helper.dart';
import 'sales_screen.dart';
import 'purchases_screen.dart';
import 'payroll_screen.dart';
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
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF00695C)),
        useMaterial3: true,
      ),
      home: const MainDashboard(),
    );
  }
}

class MainDashboard extends StatefulWidget {
  const MainDashboard({super.key});

  @override
  State<MainDashboard> createState() => _MainDashboardState();
}

class _MainDashboardState extends State<MainDashboard> {
  String companyName = 'Setup Company Profile';
  String tinNumber = 'No TIN Set';
  String taxpayerCategory = 'Category A';

  @override
  void initState() {
    super.initState();
    _loadCompanyInfo();
  }

  Future<void> _loadCompanyInfo() async {
    try {
      final db = await DatabaseHelper.instance.database;
      final List<Map<String, dynamic>> company = await db.query('company', limit: 1);
      if (company.isNotEmpty) {
        setState(() {
          companyName = company.first['name'] ?? 'Setup Company Profile';
          tinNumber = company.first['tin'] ?? 'No TIN Set';
          taxpayerCategory = company.first['category'] ?? 'Category A';
        });
      }
    } catch (_) {}
  }

  void _openCompanySetupDialog() {
    final nameController = TextEditingController(
      text: companyName == 'Setup Company Profile' ? '' : companyName,
    );
    final tinController = TextEditingController(
      text: tinNumber == 'No TIN Set' ? '' : tinNumber,
    );
    String selectedCategory = taxpayerCategory;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('የድርጅት መረጃ (Company Setup)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'የድርጅቱ ስም (Company Name)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: tinController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'TIN ቁጥር (10 Digits)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: selectedCategory,
                  decoration: const InputDecoration(
                    labelText: 'የግብር ከፋይ ደረጃ (Category)',
                    border: OutlineInputBorder(),
                  ),
                  items: ['Category A', 'Category B']
                      .map((cat) => DropdownMenuItem(value: cat, child: Text(cat)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setDialogState(() => selectedCategory = val);
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('ይቅር (Cancel)'),
            ),
            ElevatedButton(
              onPressed: () async {
                final db = await DatabaseHelper.instance.database;
                await db.delete('company');
                await db.insert('company', {
                  'name': nameController.text.trim(),
                  'tin': tinController.text.trim(),
                  'category': selectedCategory,
                });
                if (mounted) {
                  Navigator.pop(context);
                  _loadCompanyInfo();
                }
              },
              child: const Text('አስቀምጥ (Save)'),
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
        title: const Text('ET Tax & VAT System'),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.business),
            tooltip: 'Company Setup',
            onPressed: _openCompanySetupDialog,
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
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.account_balance)),
                title: Text(
                  companyName,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text('TIN: $tinNumber  |  $taxpayerCategory'),
                trailing: IconButton(
                  icon: const Icon(Icons.edit),
                  onPressed: _openCompanySetupDialog,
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
                    title: 'ሽያጭ (Sales & VAT)',
                    subtitle: '15% VAT, 0%, Exempt & WHT',
                    icon: Icons.point_of_sale,
                    color: Colors.green.shade700,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => SalesScreen()),
                    ),
                  ),
                  _buildMenuCard(
                    title: 'ግዢ እና ወጪ (Purchases)',
                    subtitle: 'Expenses, 3% / 30% WHT',
                    icon: Icons.shopping_cart,
                    color: Colors.orange.shade800,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => PurchasesScreen()),
                    ),
                  ),
                  _buildMenuCard(
                    title: 'ደመወዝ እና ጡረታ (Payroll)',
                    subtitle: 'Income Tax, 7% & 11% Pension',
                    icon: Icons.people,
                    color: Colors.blue.shade700,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => PayrollScreen()),
                    ),
                  ),
                  _buildMenuCard(
                    title: 'ኦዲት እና ሪፖርቶች (Reports)',
                    subtitle: 'VAT, WHT & 4 IFRS Statements',
                    icon: Icons.assessment,
                    color: Colors.purple.shade700,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => ReportsScreen()),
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
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 42, color: color),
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
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

