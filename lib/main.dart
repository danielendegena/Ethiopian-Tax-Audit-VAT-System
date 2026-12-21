import 'dart:io';
import 'package:flutter/material.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'database_helper.dart';
import 'maintain_screen.dart';
import 'accounting_tasks_screen.dart';
import 'reports_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Windows ላይ SQLite እንዲሰራ ይህ የግድ ያስፈልጋል
  if (Platform.isWindows || Platform.isLinux) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  await DatabaseHelper.instance.database;
  runApp(const EtPeachtreeApp());
}

class EtPeachtreeApp extends StatelessWidget {
  const EtPeachtreeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ET Peachtree & IFRS ERP',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF00695C)),
        useMaterial3: true,
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _checking = true;
  String? _savedPass;
  final _passCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _checkPassword();
  }

  Future<void> _checkPassword() async {
    try {
      final db = await DatabaseHelper.instance.database;
      final res = await db.query('app_settings', where: 'key = ?', whereArgs: ['app_password']);
      if (res.isNotEmpty) {
        _savedPass = res.first['value'] as String?;
      }
    } catch (_) {}
    setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_savedPass == null || _savedPass!.isEmpty) {
      return const MainDashboard();
    }
    return Scaffold(
      appBar: AppBar(title: const Text('ET Peachtree ERP - Login')),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.lock_outline, size: 64, color: Colors.teal),
            const SizedBox(height: 16),
            const Text('የይለፍ ቃል ያስገቡ (Enter Password)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            TextField(controller: _passCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Password / PIN', border: OutlineInputBorder())),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                if (_passCtrl.text.trim() == _savedPass) {
                  setState(() => _savedPass = null);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('የተሳሳተ Password!'), backgroundColor: Colors.red));
                }
              },
              child: const Text('ክፈት (Unlock)'),
            ),
          ],
        ),
      ),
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
  double initialCapital = 0.0;
  List<String> _notifications = [];

  @override
  void initState() {
    super.initState();
    _loadDashboardInfo();
  }

  Future<void> _loadDashboardInfo() async {
    final db = await DatabaseHelper.instance.database;
    final company = await db.query('company', limit: 1);
    List<String> alerts = [];

    int day = DateTime.now().day;
    if (day >= 20) {
      alerts.add('ማሳሰቢያ፡ ወርሃዊ የVAT እና የደመወዝ ግብር (Payroll Tax) እስከ ወሩ 30 ቀን ድረስ ማሳወቅ አለብዎት!');
    }

    try {
      final lowStock = await db.rawQuery('SELECT item_name, qty_on_hand FROM inventory WHERE qty_on_hand <= reorder_level');
      for (var item in lowStock) {
        alerts.add('የዕቃ ክምችት ማስጠንቀቂያ: ${item['item_name']} (${item['qty_on_hand']} ብቻ ቀርቷል)');
      }
    } catch (_) {}

    setState(() {
      if (company.isNotEmpty) {
        companyName = (company.first['name'] as String?) ?? 'Setup Company Profile';
        tinNumber = (company.first['tin'] as String?) ?? 'No TIN Set';
        taxpayerCategory = (company.first['tax_category'] as String?) ?? 'Category A';
        initialCapital = (company.first['capital'] as num?)?.toDouble() ?? 0.0;
      }
      _notifications = alerts;
    });
  }

    void _openCompanySetupDialog() {
    final nameCtrl = TextEditingController(text: companyName == 'Setup Company Profile' ? '' : companyName);
    final tinCtrl = TextEditingController(text: tinNumber == 'No TIN Set' ? '' : tinNumber);
    final capCtrl = TextEditingController(text: initialCapital > 0 ? '$initialCapital' : '');
    String selectedCat = taxpayerCategory;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Company & Capital Setup'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'የድርጅቱ ስም (Company Name)', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: tinCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'TIN Number (10 Digits)', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: capCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'መነሻ ካፒታል (Initial Capital ETB)', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: selectedCat,
                  decoration: const InputDecoration(labelText: 'Taxpayer Category', border: OutlineInputBorder()),
                  items: ['Category A', 'Category B'].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (v) { if (v != null) setS(() => selectedCat = v); },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('ይቅር')),
            ElevatedButton(
              onPressed: () async {
                final db = await DatabaseHelper.instance.database;
                double cap = double.tryParse(capCtrl.text) ?? 0.0;
                await db.delete('company');
                await db.insert('company', {
                  'name': nameCtrl.text.trim(),
                  'tin': tinCtrl.text.trim(),
                  'tax_category': selectedCat,
                  'entity_type': 'PLC / Sole Prop',
                  'fiscal_year_start': '${DateTime.now().year}-01-01',
                  'capital': cap,
                });
                if (mounted) { Navigator.pop(ctx); _loadDashboardInfo(); }
              },
              child: const Text('አስቀምጥ'),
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
        title: const Text('ET Peachtree & IFRS ERP'),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(icon: const Icon(Icons.business), onPressed: _openCompanySetupDialog),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              elevation: 2,
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.account_balance)),
                title: Text(companyName, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('TIN: $tinNumber | $taxpayerCategory | Cap: ${initialCapital.toStringAsFixed(0)}'),
                trailing: IconButton(icon: const Icon(Icons.edit), onPressed: _openCompanySetupDialog),
              ),
            ),
            if (_notifications.isNotEmpty)
              Card(
                color: Colors.amber.shade100,
                child: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: _notifications.map((n) => Row(
                      children: [
                        const Icon(Icons.notifications_active, color: Colors.deepOrange, size: 18),
                        const SizedBox(width: 6),
                        Expanded(child: Text(n, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
                      ],
                    )).toList(),
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Expanded(
              child: GridView.count(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                children: [
                  _menuCard(
                    title: 'Maintain (መዝገቦች)',
                    subtitle: 'COA, Customers, Vendors, Stock, Staff',
                    icon: Icons.folder_shared,
                    color: Colors.indigo.shade800,
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MaintainScreen())).then((_) => _loadDashboardInfo()),
                  ),
                  _menuCard(
                    title: 'Tasks (ግብይቶች)',
                    subtitle: 'Sales, Purchases, Payroll, Assets, Bank Rec',
                    icon: Icons.swap_horiz,
                    color: Colors.brown.shade800,
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountingTasksScreen())).then((_) => _loadDashboardInfo()),
                  ),
                  _menuCard(
                    title: 'Reports (ሪፖርቶች)',
                    subtitle: 'MoR VAT Form, WHT & 4 IFRS Statements',
                    icon: Icons.assessment,
                    color: Colors.purple.shade800,
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReportsScreen())),
                  ),
                  _menuCard(
                    title: 'Company & Backup',
                    subtitle: 'TIN, Capital, Password & Restore',
                    icon: Icons.settings_backup_restore,
                    color: Colors.teal.shade800,
                    onTap: _openCompanySetupDialog,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _menuCard({required String title, required String subtitle, required IconData icon, required Color color, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Card(
        elevation: 3,
        child: Padding(
          padding: const EdgeInsets.all(14.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 42, color: color),
              const SizedBox(height: 10),
              Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              const SizedBox(height: 4),
              Text(subtitle, textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
            ],
          ),
        ),
      ),
    );
  }
}

