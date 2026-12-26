import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'database_helper.dart';
import 'maintain_screen.dart';
import 'sales_screen.dart';
import 'purchases_screen.dart';
import 'payroll_screen.dart';
import 'accounting_tasks_screen.dart';
import 'reports_screen.dart';
import 'dart:math';
import 'package:flutter/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const EthiopianAccountingApp());
}

class EthiopianAccountingApp extends StatelessWidget {
  const EthiopianAccountingApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ethiopian Tax, Audit & Accounting System',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF17365D),
          primary: const Color(0xFF17365D),
          secondary: const Color(0xFF087E6B),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF17365D),
          foregroundColor: Colors.white,
          elevation: 2,
        ),
      ),
      home: const LicenseStartupGate(),
    );
  }
}
class LicenseStartupGate extends StatelessWidget {
  const LicenseStartupGate({super.key});

  static Future<Map<String, dynamic>> checkLicense() async {
    final db = DatabaseHelper.instance;
    String? deviceId = await db.getAppSetting('device_id');
    if (deviceId == null || !RegExp(r'^\d{6}$').hasMatch(deviceId)) {
      deviceId = (100000 + Random.secure().nextInt(900000)).toString();
      await db.setAppSetting('device_id', deviceId);
    }

    final status = await db.getAppSetting('activation_status');
    final expiryStr = await db.getAppSetting('license_expiry_date');
    final cycle = int.tryParse(await db.getAppSetting('license_year_cycle') ?? '1') ?? 1;

    if (status == 'active' && expiryStr != null) {
      final exp = DateTime.tryParse(expiryStr);
      if (exp != null && !DateTime.now().isAfter(exp.add(const Duration(days: 1)))) {
        return {'valid': true, 'expired': false, 'deviceId': deviceId, 'cycle': cycle};
      }
      // 1 ዓመት ሲሞላው ወደ አዲስ ባለ 6-አኃዝ ቁጥር ይቀየራል
      if (await db.getAppSetting('rotated_$expiryStr') != 'yes') {
        deviceId = (100000 + Random.secure().nextInt(900000)).toString();
        await db.setAppSetting('device_id', deviceId);
        await db.setAppSetting('rotated_$expiryStr', 'yes');
        await db.setAppSetting('activation_status', 'expired');
      }
      return {'valid': false, 'expired': true, 'deviceId': deviceId, 'cycle': cycle + 1};
    }
    return {'valid': false, 'expired': false, 'deviceId': deviceId, 'cycle': cycle};
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: checkLicense(),
      builder: (context, snap) {
        if (!snap.hasData) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        if (snap.data!['valid'] == true) return const SecurityGateScreen();
        return _SimpleActivationPage(
          deviceId: snap.data!['deviceId'],
          cycle: snap.data!['cycle'],
          isRenew: snap.data!['expired'],
        );
      },
    );
  }
}

class _SimpleActivationPage extends StatefulWidget {
  final String deviceId;
  final int cycle;
  final bool isRenew;
  const _SimpleActivationPage({required this.deviceId, required this.cycle, required this.isRenew});

  @override
  State<_SimpleActivationPage> createState() => _SimpleActivationPageState();
}

class _SimpleActivationPageState extends State<_SimpleActivationPage> {
  final _ctrl = TextEditingController();
  String _err = '';

  Future<void> _submit() async {
    final expected = ((int.parse(widget.deviceId) * 5) + 3232).toString();
    if (_ctrl.text.trim() == expected) {
      final expiry = DateFormat('yyyy-MM-dd').format(DateTime.now().add(const Duration(days: 365)));
      await DatabaseHelper.instance.saveActivation(licenseKey: expected, deviceId: widget.deviceId);
      await DatabaseHelper.instance.setAppSetting('license_expiry_date', expiry);
      await DatabaseHelper.instance.setAppSetting('license_year_cycle', widget.cycle.toString());
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const SecurityGateScreen()));
    } else {
      setState(() => _err = 'Invalid Code');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE9EEF5),
      body: Center(
        child: Card(
          margin: const EdgeInsets.all(24),
          child: Container(
            width: 380,
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(widget.isRenew ? '1-Year Renewal (Year ${widget.cycle})' : '1-Year Activation',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
                const SizedBox(height: 12),
                SelectableText('Device Code: ${widget.deviceId}',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                TextButton.icon(
                  onPressed: () => Clipboard.setData(ClipboardData(text: widget.deviceId)),
                  icon: const Icon(Icons.copy, size: 16),
                  label: const Text('Copy 6-Digit Code'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _ctrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Enter Activation / Renewal Code',
                    border: const OutlineInputBorder(),
                    errorText: _err.isEmpty ? null : _err,
                  ),
                ),
                const SizedBox(height: 14),
                ElevatedButton(onPressed: _submit, child: const Text('ACTIVATE / RENEW (1 YEAR)')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
class SecurityGateScreen extends StatefulWidget {
  const SecurityGateScreen({super.key});

  @override
  State<SecurityGateScreen> createState() => _SecurityGateScreenState();
}

class _SecurityGateScreenState extends State<SecurityGateScreen> {
  final TextEditingController _pinController = TextEditingController();
  String _errorMsg = '';

  Future<void> _verifyPassword() async {
    final savedPin = await DatabaseHelper.instance.getAppSetting('app_password') ?? '1234';
    if (_pinController.text.trim() == savedPin) {
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const MainAccountingDashboard()),
      );
    } else {
      setState(() => _errorMsg = 'Invalid Password. Default is 1234.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE9EEF5),
      body: Center(
        child: Card(
          elevation: 6,
          margin: const EdgeInsets.all(24),
          child: Container(
            width: 390,
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.account_balance, size: 54, color: Color(0xFF17365D)),
                const SizedBox(height: 12),
                const Text(
                  'Ethiopian Tax, Audit & Accounting System',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF17365D)),
                ),
                const SizedBox(height: 6),
                const Text('Enter Accounting Password (Default: 1234)', style: TextStyle(color: Colors.black54)),
                const SizedBox(height: 18),
                TextField(
                  controller: _pinController,
                  obscureText: true,
                  onSubmitted: (_) => _verifyPassword(),
                  decoration: InputDecoration(
                    labelText: 'Password',
                    border: const OutlineInputBorder(),
                    errorText: _errorMsg.isEmpty ? null : _errorMsg,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF17365D),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _verifyPassword,
                    icon: const Icon(Icons.lock_open),
                    label: const Text('OPEN COMPANY LEDGER'),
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

class MainAccountingDashboard extends StatefulWidget {
  const MainAccountingDashboard({super.key});

  @override
  State<MainAccountingDashboard> createState() => _MainAccountingDashboardState();
}

class _MainAccountingDashboardState extends State<MainAccountingDashboard> {
  final DatabaseHelper dbHelper = DatabaseHelper.instance;
  final NumberFormat fmt = NumberFormat('#,##0.00');

  String selectedNavCenter = 'Customers & Sales';
  bool isFullScreenCompact = false;
  Map<String, dynamic>? companyProfile;
  int accountCount = 0;
  int customerCount = 0;
  int vendorCount = 0;
  int employeeCount = 0;
  double totalSales = 0.0;
  double totalPurchases = 0.0;

  @override
  void initState() {
    super.initState();
    _refreshDashboardStats();
  }

  Future<void> _refreshDashboardStats() async {
    final db = await dbHelper.database;
    final comp = await dbHelper.getCompanyProfile();
    final accs = await dbHelper.getChartOfAccounts();
    final custs = await db.query('parties', where: "type = 'Customer'");
    final vends = await db.query('parties', where: "type = 'Vendor'");
    final emps = await db.query('employees');
    final sales = await db.rawQuery("SELECT COALESCE(SUM(net_amount), 0) AS s FROM source_documents WHERE doc_type = 'Sales Invoice'");
    final purch = await db.rawQuery("SELECT COALESCE(SUM(net_amount), 0) AS p FROM source_documents WHERE doc_type = 'Purchase Bill'");

    if (!mounted) return;
    setState(() {
      companyProfile = comp;
      accountCount = accs.length;
      customerCount = custs.length;
      vendorCount = vends.length;
      employeeCount = emps.length;
      totalSales = (sales.first['s'] as num).toDouble();
      totalPurchases = (purch.first['p'] as num).toDouble();
    });
  }

  Future<void> _openScreen(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    _refreshDashboardStats();
  }
    @override
  Widget build(BuildContext context) {
    final compName = (companyProfile?['name']?.toString().trim() ?? '').isNotEmpty
        ? companyProfile!['name'].toString()
        : 'Company Not Configured';
    final compTin = companyProfile?['tin']?.toString() ?? '-';
    final taxCat = companyProfile?['tax_category']?.toString() ?? 'Category A';

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(compName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            Text(
              'TIN: $compTin  |  Taxpayer: $taxCat  |  Ethiopian Tax & Audit Accounting System',
              style: const TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Company Setup',
            icon: const Icon(Icons.business),
            onPressed: _showCompanySetupDialog,
          ),
          IconButton(
            tooltip: 'Refresh Dashboard',
            icon: const Icon(Icons.refresh),
            onPressed: _refreshDashboardStats,
          ),
        ],
      ),
      body: Column(
        children: [
          _buildAllActiveTopMenus(),
          Expanded(
            child: Row(
              children: [
                if (!isFullScreenCompact) _buildLeftNavigationSidebar(),
                Expanded(
                  child: Container(
                    color: const Color(0xFFF4F6F9),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildTopKpiCards(),
                          const SizedBox(height: 18),
                          _buildWorkflowCenterCanvas(),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAllActiveTopMenus() {
    return Container(
      height: 40,
      width: double.infinity,
      color: const Color(0xFFDCE4F0),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _topMenuButton('File', [
              const PopupMenuItem(value: 'company', child: Text('Company Information & Tax Category')),
              const PopupMenuItem(value: 'fiscal', child: Text('Fiscal Year & Period Setup')),
              const PopupMenuItem(value: 'backup', child: Text('Backup Database to Documents')),
              const PopupMenuItem(value: 'lock', child: Text('Lock / Switch User')),
            ], (v) {
              if (v == 'company' || v == 'fiscal') _showCompanySetupDialog();
              if (v == 'backup') _backupDatabaseFile();
              if (v == 'lock') {
                Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const SecurityGateScreen()));
              }
            }),
            _topMenuButton('Edit', [
              const PopupMenuItem(value: 'refresh', child: Text('Refresh All Balances & Ledgers')),
              const PopupMenuItem(value: 'password', child: Text('Change Security Password')),
            ], (v) {
              if (v == 'refresh') _refreshDashboardStats();
              if (v == 'password') _showChangePasswordDialog();
            }),
            _topMenuButton('Lists', [
              const PopupMenuItem(value: 'coa', child: Text('Chart of Accounts List')),
              const PopupMenuItem(value: 'cust', child: Text('Customers List')),
              const PopupMenuItem(value: 'vend', child: Text('Vendors List')),
              const PopupMenuItem(value: 'inv', child: Text('Inventory & Services List')),
              const PopupMenuItem(value: 'emp', child: Text('Employees List')),
            ], (_) => _openScreen(const MaintainScreen())),
            _topMenuButton('Maintain', [
              const PopupMenuItem(value: 'coa', child: Text('Chart of Accounts (Register Account ID)')),
              const PopupMenuItem(value: 'cust', child: Text('Customers')),
              const PopupMenuItem(value: 'vend', child: Text('Vendors (3% / 30% WHT)')),
              const PopupMenuItem(value: 'inv', child: Text('Inventory & Measurements')),
              const PopupMenuItem(value: 'emp', child: Text('Employees (Hiring Date & Emergency)')),
              const PopupMenuItem(value: 'asset', child: Text('Fixed Assets (Linked to COA)')),
            ], (_) => _openScreen(const MaintainScreen())),
            _topMenuButton('Tasks', [
              const PopupMenuItem(value: 'sale', child: Text('Sales / Invoicing')),
              const PopupMenuItem(value: 'receipt', child: Text('Receive Money (Customer Receipts)')),
              const PopupMenuItem(value: 'purch', child: Text('Purchases / Receive Inventory')),
              const PopupMenuItem(value: 'pay', child: Text('Pay Bills (Vendor Payments)')),
              const PopupMenuItem(value: 'payroll', child: Text('Payroll Registration Sheet')),
              const PopupMenuItem(value: 'journal', child: Text('General Journal Entry')),
              const PopupMenuItem(value: 'recon', child: Text('Bank Reconciliation')),
            ], (v) {
              if (v == 'sale' || v == 'receipt') _openScreen(const SalesScreen());
              if (v == 'purch' || v == 'pay') _openScreen(const PurchaseScreen());
              if (v == 'payroll') _openScreen(const PayrollScreen());
              if (v == 'journal' || v == 'recon') _openScreen(const AccountingTasksScreen());
            }),
            _topMenuButton('Analysis', [
              const PopupMenuItem(value: 'vat_audit', child: Text('VAT & WHT Audit Analysis')),
              const PopupMenuItem(value: 'gen_audit', child: Text('General Financial Statement Audit')),
              const PopupMenuItem(value: 'cashflow', child: Text('Cash Flow Analysis')),
            ], (v) {
              if (v == 'vat_audit') _openScreen(const ReportsScreen(initialReport: 'VAT & WHT Audit Report'));
              if (v == 'gen_audit') _openScreen(const ReportsScreen(initialReport: 'General Audit Report'));
              if (v == 'cashflow') _openScreen(const ReportsScreen(initialReport: 'Statement of Cash Flows'));
            }),
            _topMenuButton('Reports', [
              const PopupMenuItem(value: 'VAT Declaration Report', child: Text('VAT Declaration Report')),
              const PopupMenuItem(value: 'VAT Report', child: Text('VAT Report (Monthly / Annual / Multi-Year)')),
              const PopupMenuItem(value: 'WHT Declaration Report', child: Text('WHT Declaration Report')),
              const PopupMenuItem(value: 'WHT Report', child: Text('WHT Report')),
              const PopupMenuItem(value: 'Income Tax & Pension Declaration Report', child: Text('Income Tax & Pension Declaration Report')),
              const PopupMenuItem(value: 'VAT & WHT Audit Report', child: Text('VAT & WHT Audit Report')),
              const PopupMenuItem(value: 'General Audit Report', child: Text('General Audit Report')),
              const PopupMenuItem(value: 'Payroll Registration Sheet', child: Text('Payroll Registration Sheet')),
              const PopupMenuItem(value: 'General Ledger Report', child: Text('General Ledger Report')),
              const PopupMenuItem(value: 'Trial Balance', child: Text('Trial Balance')),
              const PopupMenuItem(value: 'Comprehensive Income Statement', child: Text('Comprehensive Income Statement')),
              const PopupMenuItem(value: 'Statement of Financial Position', child: Text('Statement of Financial Position')),
              const PopupMenuItem(value: 'Statement of Cash Flows', child: Text('Statement of Cash Flows')),
              const PopupMenuItem(value: 'Bank Reconciliation Report', child: Text('Bank Reconciliation Report')),
            ], (reportName) => _openScreen(ReportsScreen(initialReport: reportName))),
            _topMenuButton('Services', [
              const PopupMenuItem(value: 'tax_calc', child: Text('Ethiopian Tax Rates Summary (1341/2024 & 1395/2025)')),
              const PopupMenuItem(value: 'backup', child: Text('Export Database Backup')),
            ], (v) {
              if (v == 'tax_calc') _showTaxRatesInfoDialog();
              if (v == 'backup') _backupDatabaseFile();
            }),
            // ALL WINDOW MENU ITEMS ACTIVE!
            _topMenuButton('Window', [
              const PopupMenuItem(value: 'toggle_sidebar', child: Text('Toggle Navigation Sidebar (Expand / Restore)')),
              const PopupMenuItem(value: 'nav_sales', child: Text('Switch Center: Customers & Sales')),
              const PopupMenuItem(value: 'nav_purch', child: Text('Switch Center: Vendors & Purchases')),
              const PopupMenuItem(value: 'nav_inv', child: Text('Switch Center: Inventory & Services')),
              const PopupMenuItem(value: 'nav_payroll', child: Text('Switch Center: Employees & Payroll')),
              const PopupMenuItem(value: 'nav_bank', child: Text('Switch Center: Banking & Reconciliation')),
              const PopupMenuItem(value: 'nav_gl', child: Text('Switch Center: General Ledger & Audit')),
              const PopupMenuItem(value: 'open_reports', child: Text('Open Reports Window')),
            ], (v) {
              if (v == 'toggle_sidebar') {
                setState(() => isFullScreenCompact = !isFullScreenCompact);
              } else if (v == 'nav_sales') {
                setState(() => selectedNavCenter = 'Customers & Sales');
              } else if (v == 'nav_purch') {
                setState(() => selectedNavCenter = 'Vendors & Purchases');
              } else if (v == 'nav_inv') {
                                setState(() => selectedNavCenter = 'Inventory & Services');
              } else if (v == 'nav_payroll') {
                setState(() => selectedNavCenter = 'Employees & Payroll');
              } else if (v == 'nav_bank') {
                setState(() => selectedNavCenter = 'Banking');
              } else if (v == 'nav_gl') {
                setState(() => selectedNavCenter = 'General Ledger');
              } else if (v == 'open_reports') {
                _openScreen(const ReportsScreen());
              }
            }),
            _topMenuButton('Help', [
              const PopupMenuItem(value: 'guide', child: Text('Accounting Workflow Guide')),
              const PopupMenuItem(value: 'tax_rules', child: Text('Ethiopian Tax Compliance Guide')),
            ], (_) => _showTaxRatesInfoDialog()),
          ],
        ),
      ),
    );
  }

  Widget _topMenuButton(
    String title,
    List<PopupMenuEntry<String>> items,
    ValueChanged<String> onSelected,
  ) {
    return PopupMenuButton<String>(
      tooltip: '$title Menu',
      onSelected: onSelected,
      itemBuilder: (_) => items,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: [
            Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: Color(0xFF17365D),
              ),
            ),
            const Icon(Icons.arrow_drop_down, size: 16, color: Color(0xFF17365D)),
          ],
        ),
      ),
    );
  }
    Widget _buildLeftNavigationSidebar() {
    final navItems = [
      {'title': 'Customers & Sales', 'icon': Icons.point_of_sale},
      {'title': 'Vendors & Purchases', 'icon': Icons.shopping_bag},
      {'title': 'Inventory & Services', 'icon': Icons.inventory_2},
      {'title': 'Employees & Payroll', 'icon': Icons.groups},
      {'title': 'Banking', 'icon': Icons.account_balance},
      {'title': 'General Ledger', 'icon': Icons.account_tree},
      {'title': 'Reports & Audit', 'icon': Icons.analytics},
      {'title': 'Company Setup', 'icon': Icons.settings},
    ];

    return Container(
      width: 220,
      color: const Color(0xFF17365D),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            color: const Color(0xFF0F2542),
            child: const Text(
              'NAVIGATION CENTERS',
              style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ),
          Expanded(
            child: ListView(
              children: navItems.map((item) {
                final title = item['title'] as String;
                final icon = item['icon'] as IconData;
                final isSelected = selectedNavCenter == title;
                return ListTile(
                  selected: isSelected,
                  selectedTileColor: const Color(0xFF244D80),
                  leading: Icon(icon, color: isSelected ? Colors.amber : Colors.white70, size: 20),
                  title: Text(
                    title,
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.white70,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      fontSize: 13,
                    ),
                  ),
                  onTap: () {
                    if (title == 'Company Setup') {
                      _showCompanySetupDialog();
                    } else if (title == 'Reports & Audit') {
                      _openScreen(const ReportsScreen());
                    } else {
                      setState(() => selectedNavCenter = title);
                    }
                  },
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopKpiCards() {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _kpiCard('Chart of Accounts', '$accountCount Accounts', Icons.account_tree, const Color(0xFF17365D), () => _openScreen(const MaintainScreen())),
        _kpiCard('Total Sales (ETB)', fmt.format(totalSales), Icons.trending_up, const Color(0xFF087E6B), () => _openScreen(const SalesScreen())),
        _kpiCard('Total Purchases (ETB)', fmt.format(totalPurchases), Icons.shopping_cart, Colors.indigo, () => _openScreen(const PurchaseScreen())),
        _kpiCard('Employees & Payroll', '$employeeCount Staff', Icons.badge, Colors.deepOrange.shade700, () => _openScreen(const PayrollScreen())),
      ],
    );
  }

  Widget _kpiCard(String title, String value, IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 230,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border(left: BorderSide(color: color, width: 4)),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4, offset: const Offset(0, 2))],
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 12, color: Colors.black54)),
                  const SizedBox(height: 4),
                  Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWorkflowCenterCanvas() {
    return Card(
      elevation: 2,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '$selectedNavCenter — Process Workflow',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF17365D)),
                ),
                ElevatedButton.icon(
                  onPressed: () => _openScreen(const ReportsScreen()),
                  icon: const Icon(Icons.bar_chart, size: 18),
                  label: const Text('All 14 Reports & Declarations'),
                ),
              ],
            ),
            const Divider(height: 24),
            _buildWorkflowStepsForCenter(),
          ],
        ),
      ),
    );
  }

  Widget _buildWorkflowStepsForCenter() {
    switch (selectedNavCenter) {
      case 'Vendors & Purchases':
        return _workflowRow([
          _workflowNode('1. Maintain Vendors', 'Register TIN & 3%/30% WHT', Icons.store, () => _openScreen(const MaintainScreen())),
          _workflowNode('2. Purchase Bills', 'Input VAT & 3%/30% WHT + QR', Icons.shopping_cart, () => _openScreen(const PurchaseScreen())),
          _workflowNode('3. Pay Bills (AP)', 'Settle Vendor Balances', Icons.payment, () => _openScreen(const PurchaseScreen())),
          _workflowNode('4. WHT Declaration', 'Monthly 3% & 30% Report', Icons.description, () => _openScreen(const ReportsScreen(initialReport: 'WHT Declaration Report'))),
        ]);
      case 'Inventory & Services':
        return _workflowRow([
          _workflowNode('1. Maintain Inventory', 'Unit/PCs/Kg/Ltr/Package', Icons.inventory_2, () => _openScreen(const MaintainScreen())),
          _workflowNode('2. Receive Stock', 'Record Purchase Bills', Icons.add_shopping_cart, () => _openScreen(const PurchaseScreen())),
          _workflowNode('3. Sell Items', 'Auto Stock Deduction', Icons.point_of_sale, () => _openScreen(const SalesScreen())),
          _workflowNode('4. Fixed Assets', 'Linked to Chart of Accounts', Icons.business, () => _openScreen(const MaintainScreen())),
        ]);
      case 'Employees & Payroll':
        return _workflowRow([
          _workflowNode('1. Maintain Employees', 'Hiring Date & Emergency Contact', Icons.person_add, () => _openScreen(const MaintainScreen())),
          _workflowNode('2. Payroll Sheet', 'Select All, OTE, EIT & 7% PC', Icons.table_chart, () => _openScreen(const PayrollScreen())),
          _workflowNode('3. EIT & PC Declaration', 'Taxable Gross Salary Report', Icons.assignment_turned_in, () => _openScreen(const ReportsScreen(initialReport: 'Income Tax & Pension Declaration Report'))),
        ]);
      case 'Banking':
        return _workflowRow([
          _workflowNode('1. Receive Money', 'Customer Cash/Bank Receipts', Icons.payments, () => _openScreen(const SalesScreen())),
          _workflowNode('2. Pay Bills', 'Vendor Disbursements', Icons.account_balance_wallet, () => _openScreen(const PurchaseScreen())),
          _workflowNode('3. Bank Reconciliation', 'Statement vs Book + Adj. Journal', Icons.account_balance, () => _openScreen(const AccountingTasksScreen())),
          _workflowNode('4. Bank Recon Report', 'Reconciliation & Adjusting Entry', Icons.fact_check, () => _openScreen(const ReportsScreen(initialReport: 'Bank Reconciliation Report'))),
        ]);
      case 'General Ledger':
        return _workflowRow([
          _workflowNode('1. Chart of Accounts', 'Register Account ID & Name', Icons.account_tree, () => _openScreen(const MaintainScreen())),
          _workflowNode('2. General Journal', 'Clean Multi-Line Dr/Cr Entry', Icons.edit_note, () => _openScreen(const AccountingTasksScreen())),
          _workflowNode('3. Trial Balance', '4-Column Account Balance', Icons.balance, () => _openScreen(const ReportsScreen(initialReport: 'Trial Balance'))),
          _workflowNode('4. Financial Statements', 'Income Statement & SFP', Icons.assessment, () => _openScreen(const ReportsScreen(initialReport: 'Statement of Financial Position'))),
        ]);
      default:
        return _workflowRow([
          _workflowNode('1. Maintain Customers', 'Customer TIN & Credit Limit', Icons.people, () => _openScreen(const MaintainScreen())),
          _workflowNode('2. Sales / Invoicing', '15% VAT, WHT & QR Receipt', Icons.receipt_long, () => _openScreen(const SalesScreen())),
          _workflowNode('3. Receive Money', 'Collect Open Invoices (AR)', Icons.payments, () => _openScreen(const SalesScreen())),
          _workflowNode('4. VAT Declaration', 'Output & Input VAT Report', Icons.summarize, () => _openScreen(const ReportsScreen(initialReport: 'VAT Declaration Report'))),
        ]);
    }
  }

  Widget _workflowRow(List<Widget> cards) {
    return Wrap(
      spacing: 14,
      runSpacing: 14,
      alignment: WrapAlignment.start,
      children: cards,
    );
  }

  Widget _workflowNode(String title, String subtitle, IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 215,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFCBD5E1)),
        ),
                child: Column(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: const Color(0xFF17365D),
              child: Icon(icon, color: Colors.white, size: 24),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }
    void _showCompanySetupDialog() {
    final nameCtrl = TextEditingController(text: companyProfile?['name']?.toString() ?? '');
    final tinCtrl = TextEditingController(text: companyProfile?['tin']?.toString() ?? '');
    final vatNoCtrl = TextEditingController(text: companyProfile?['vat_number']?.toString() ?? '');
    final addrCtrl = TextEditingController(text: companyProfile?['address']?.toString() ?? '');
    final phoneCtrl = TextEditingController(text: companyProfile?['phone']?.toString() ?? '');
    final fyCtrl = TextEditingController(text: companyProfile?['fiscal_year_start']?.toString() ?? '2026-07-08');
    String taxCat = companyProfile?['tax_category']?.toString() ?? 'Category A';
    String entityType = companyProfile?['entity_type']?.toString() ?? 'PLC';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Company Information & Tax Setup'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Company / Enterprise Name', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: tinCtrl,
                  decoration: const InputDecoration(labelText: 'Company TIN (10 Digits)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: vatNoCtrl,
                  decoration: const InputDecoration(labelText: 'VAT Registration Number', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: taxCat,
                  decoration: const InputDecoration(labelText: 'Taxpayer Category', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 'Category A', child: Text('Category A (30% Profit Tax)')),
                    DropdownMenuItem(value: 'Category B', child: Text('Category B (2% - 9% Turnover Tax)')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => taxCat = v);
                  },
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: entityType,
                  decoration: const InputDecoration(labelText: 'Business Entity Type', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 'Sole Proprietorship', child: Text('Sole Proprietorship')),
                    DropdownMenuItem(value: 'PLC', child: Text('Private Limited Company (PLC)')),
                    DropdownMenuItem(value: 'Share Company', child: Text('Share Company (S.C.)')),
                    DropdownMenuItem(value: 'Partnership', child: Text('Partnership')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => entityType = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: addrCtrl,
                  decoration: const InputDecoration(labelText: 'Address / City', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: phoneCtrl,
                  decoration: const InputDecoration(labelText: 'Telephone', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: fyCtrl,
                  decoration: const InputDecoration(labelText: 'Fiscal Year Start (YYYY-MM-DD)', border: OutlineInputBorder()),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                await dbHelper.saveCompanyProfile({
                  'name': nameCtrl.text.trim(),
                  'tin': tinCtrl.text.trim(),
                  'vat_number': vatNoCtrl.text.trim(),
                  'tax_category': taxCat,
                  'entity_type': entityType,
                  'address': addrCtrl.text.trim(),
                  'phone': phoneCtrl.text.trim(),
                  'fiscal_year_start': fyCtrl.text.trim(),
                });
                if (ctx.mounted) Navigator.pop(ctx);
                await _refreshDashboardStats();
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Company Profile & Tax Category Saved!')),
                );
              },
              child: const Text('Save Company'),
            ),
          ],
        ),
      ),
    );
  }

  void _showChangePasswordDialog() {
    final newPinCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change Security Password'),
        content: TextField(
          controller: newPinCtrl,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'New Password', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (newPinCtrl.text.trim().isEmpty) return;
              await dbHelper.setAppSetting('app_password', newPinCtrl.text.trim());
              if (ctx.mounted) Navigator.pop(ctx);
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Password Updated Successfully!')),
              );
            },
            child: const Text('Update Password'),
          ),
        ],
      ),
    );
  }

  Future<void> _backupDatabaseFile() async {
    try {
      final db = await dbHelper.database;
      final srcFile = File(db.path);
      final docsDir = await getApplicationDocumentsDirectory();
      final backupPath = p.join(docsDir.path, 'Accounting_Backup_${DateTime.now().millisecondsSinceEpoch}.db');
      await srcFile.copy(backupPath);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Database backed up to: $backupPath')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Backup notice: $e')),
      );
    }
  }

  void _showTaxRatesInfoDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ethiopian Tax & Audit Reference'),
        content: const SingleChildScrollView(
          child: Text(
            '• VAT: 15% Standard Rate, 0% Zero-Rated, and Exempt Supplies.\n'
            '• Withholding Tax (WHT): 3% for Licensed & TIN Suppliers; 30% for Unlicensed / No-TIN Suppliers.\n'
            '• Business Income Tax: Category A = 30% of Net Profit; Category B = 2% to 9% of Total Revenues.\n'
            '• Employment Income Tax: Progressive Brackets (0% up to 2,000 ETB; 15% to 35% above).\n'
            '• Pension Contribution: 7% Employee + 11% Employer (Total 18%).',
          ),
        ),
        actions: [
          ElevatedButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }
}

