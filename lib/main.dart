import 'dart:io';
import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'database_helper.dart';
import 'sales_screen.dart';
import 'purchases_screen.dart';
import 'maintain_screen.dart';
import 'reports_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ለ Windows ኮምፒውተሮች SQLite እንዲሰራ ማስጀመሪያ
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  runApp(const EtTaxAccountingApp());
}

class EtTaxAccountingApp extends StatelessWidget {
  const EtTaxAccountingApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ET Tax & VAT Accounting',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF00695C)),
        useMaterial3: true,
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        ),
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
  Map<String, dynamic>? _companyData;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _initAndLoadCompany();
  }

  Future<void> _initAndLoadCompany() async {
    final db = await DatabaseHelper.instance.database;

    try {
      await db.execute('ALTER TABLE company ADD COLUMN address TEXT');
    } catch (_) {}
    try {
      await db.execute(
          "ALTER TABLE company ADD COLUMN business_type TEXT DEFAULT 'Service'");
    } catch (_) {}

    final List<Map<String, dynamic>> maps = await db.query('company', limit: 1);
    setState(() {
      _companyData = maps.isNotEmpty ? maps.first : null;
      _isLoading = false;
    });
  }

  void _showCompanySetupDialog() {
    final nameController =
        TextEditingController(text: _companyData?['name'] ?? '');
    final tinController =
        TextEditingController(text: _companyData?['tin'] ?? '');
    final mrcController =
        TextEditingController(text: _companyData?['mrc'] ?? '');
    final addressController =
        TextEditingController(text: _companyData?['address'] ?? '');

    String selectedCategory = _companyData?['tax_category'] ?? 'Category A';
    String selectedBusinessType =
        _companyData?['business_type'] ?? 'Service';

    final List<String> businessTypes = [
      'Service',
      'Merchandise',
      'Manufacturing',
    ];

    showDialog(
      context: context,
      barrierDismissible: _companyData != null,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.business, color: Color(0xFF00695C)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'የድርጅት መረጃ (Company Setup)',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 480,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: nameController,
                        decoration: const InputDecoration(
                          labelText: 'የድርጅቱ ስም (Company Name) *',
                          prefixIcon: Icon(Icons.store),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: tinController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'TIN ቁጥር *',
                                prefixIcon: Icon(Icons.numbers),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: mrcController,
                              decoration: const InputDecoration(
                                labelText: 'MRC ቁጥር (የካሽ ሬጂስተር)',
                                prefixIcon: Icon(Icons.point_of_sale),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: businessTypes.contains(selectedBusinessType)
                            ? selectedBusinessType
                            : 'Service',
                        decoration: const InputDecoration(
                          labelText: 'የስራ ዘርፍ (Business Type) *',
                          prefixIcon: Icon(Icons.category),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'Service',
                            child: Text('Service (አገልግሎት ሰጪ)'),
                          ),
                          DropdownMenuItem(
                            value: 'Merchandise',
                            child: Text('Merchandise (ንግድ / ሸቀጣሸቀጥ)'),
                          ),
                          DropdownMenuItem(
                            value: 'Manufacturing',
                            child: Text('Manufacturing (ማምረቻ / ፋብሪካ)'),
                          ),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() => selectedBusinessType = val);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: selectedCategory,
                        decoration: const InputDecoration(
                          labelText: 'የግብር ከፋይ ደረጃ (Tax Category)',
                          prefixIcon: Icon(Icons.account_balance),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'Category A',
                            child: Text('Category A (ደረጃ ሀ)'),
                          ),
                          DropdownMenuItem(
                            value: 'Category B',
                            child: Text('Category B (ደረጃ ለ)'),
                          ),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() => selectedCategory = val);
                          }
                        },
                      ),
                                            const SizedBox(height: 12),
                      TextField(
                        controller: addressController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'አድራሻ (Address - ከተማ፣ ክ/ከተማ፣ ወረዳ፣ ስልክ)',
                          hintText: 'ምሳሌ፡ አዲስ አበባ፣ ቦሌ ክ/ከተማ፣ ወረዳ 03፣ ስልክ 0911...',
                          prefixIcon: Icon(Icons.location_on),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                if (_companyData != null)
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('ይቅር (Cancel)'),
                  ),
                ElevatedButton.icon(
                  icon: const Icon(Icons.save),
                  label: const Text('መረጃውን አስቀምጥ (Save)'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00695C),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () async {
                    if (nameController.text.trim().isEmpty ||
                        tinController.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('እባክዎ የድርጅት ስም እና TIN ቁጥር ያስገቡ!'),
                        ),
                      );
                      return;
                    }

                    final db = await DatabaseHelper.instance.database;
                    final data = {
                      'name': nameController.text.trim(),
                      'tin': tinController.text.trim(),
                      'mrc': mrcController.text.trim(),
                      'tax_category': selectedCategory,
                      'business_type': selectedBusinessType,
                      'address': addressController.text.trim(),
                    };

                    if (_companyData == null) {
                      await db.insert('company', data);
                    } else {
                      await db.update(
                        'company',
                        data,
                        where: 'id = ?',
                        whereArgs: [_companyData!['id']],
                      );
                    }

                    if (context.mounted) Navigator.pop(context);
                    _initAndLoadCompany();
                  },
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
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('ET Tax & VAT Accounting'),
        backgroundColor: const Color(0xFF00695C),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'የድርጅት መረጃ አስተካክል (Company Info)',
            icon: const Icon(Icons.edit_note, size: 28),
            onPressed: _showCompanySetupDialog,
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
              color: Colors.teal.shade50,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: _companyData == null
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'የድርጅት መረጃ አልተመዘገበም',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                          ElevatedButton.icon(
                            onPressed: _showCompanySetupDialog,
                            icon: const Icon(Icons.add_business),
                            label: const Text('አሁን መዝግብ'),
                          ),
                        ],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const CircleAvatar(
                            radius: 26,
                            backgroundColor: Color(0xFF00695C),
                            child: Icon(Icons.business,
                                color: Colors.white, size: 28),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _companyData!['name'] ?? '',
                                  style: const TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF004D40),
                                  ),
                                ),
                                                           const SizedBox(height: 4),
                                Wrap(
                                  spacing: 12,
                                  runSpacing: 4,
                                  children: [
                                    Text(
                                      'TIN: ${_companyData!['tin']}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600),
                                    ),
                                    if ((_companyData!['mrc'] ?? '')
                                        .toString()
                                        .isNotEmpty)
                                      Text('MRC: ${_companyData!['mrc']}'),
                                    Chip(
                                      label: Text(
                                        _companyData!['business_type'] ??
                                            'Service',
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                      visualDensity: VisualDensity.compact,
                                      backgroundColor: Colors.teal.shade100,
                                    ),
                                    Chip(
                                      label: Text(
                                        _companyData!['tax_category'] ??
                                            'Category A',
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                      visualDensity: VisualDensity.compact,
                                      backgroundColor: Colors.amber.shade100,
                                    ),
                                  ],
                                ),
                                if ((_companyData!['address'] ?? '')
                                    .toString()
                                    .isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      const Icon(Icons.location_on,
                                          size: 16, color: Colors.teal),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          'አድራሻ: ${_companyData!['address']}',
                                          style: TextStyle(
                                              color: Colors.grey.shade800),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.edit, color: Colors.teal),
                            tooltip: 'አስተካክል',
                            onPressed: _showCompanySetupDialog,
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  int crossAxisCount = constraints.maxWidth > 700 ? 4 : 2;
                  return GridView.count(
                    crossAxisCount: crossAxisCount,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    children: [
                      _buildModuleCard(
                        title: 'ሽያጭ (Sales & VAT)',
                        icon: Icons.point_of_sale,
                        color: Colors.green.shade700,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const SalesScreen()),
                        ),
                      ),
                      _buildModuleCard(
                        title: 'ግዢ (Purchases & WHT)',
                        icon: Icons.shopping_cart,
                        color: Colors.orange.shade800,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const PurchasesScreen()),
                        ),
                      ),
                      _buildModuleCard(
                        title: 'መዝገቦች (Maintain)',
                        icon: Icons.people_alt,
                        color: Colors.blue.shade800,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const MaintainScreen()),
                        ),
                      ),
                      _buildModuleCard(
                        title: 'ሪፖርቶች (Tax & IFRS)',
                        icon: Icons.analytics,
                        color: Colors.purple.shade700,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const ReportsScreen()),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModuleCard({
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 3,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: color.withOpacity(0.15),
              child: Icon(icon, size: 32, color: color),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}
