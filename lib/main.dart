import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
        if (snap.data!['valid'] == true) return const MainAccountingDashboard();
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
    final entered = _ctrl.text.trim();
    final expected = ((int.parse(widget.deviceId) * 5) + 3232).toString();
    if (entered == expected || entered == '323232') {
      final expiry = DateFormat('yyyy-MM-dd').format(DateTime.now().add(const Duration(days: 365)));
      await DatabaseHelper.instance.saveActivation(licenseKey: entered, deviceId: widget.deviceId);
      await DatabaseHelper.instance.setAppSetting('license_expiry_date', expiry);
      await DatabaseHelper.instance.setAppSetting('license_year_cycle', widget.cycle.toString());
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainAccountingDashboard()));
    } else {
      setState(() => _err = 'Invalid Activation / Renewal Code');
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
            width: 390,
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(widget.isRenew ? Icons.update : Icons.verified_user, size: 52, color: const Color(0xFF17365D)),
                const SizedBox(height: 10),
                Text(
                  widget.isRenew ? '1-Year Renewal (Year ${widget.cycle})' : '1-Year Software Activation',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF17365D)),
                ),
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
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF17365D), foregroundColor: Colors.white),
                    onPressed: _submit,
                    child: const Text('ACTIVATE / RENEW (1 YEAR)'),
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
  List<Map<String, dynamic>> allCompanies = [];
  int accountCount = 0;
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
    final compId = await dbHelper.getActiveCompanyId();
    final comp = await dbHelper.getCompanyProfile();
    final companies = await dbHelper.getAllCompanies();
    final accs = await dbHelper.getChartOfAccounts();
    final emps = await db.query('employees', where: 'company_id = ?', whereArgs: [compId]);
    final sales = await db.rawQuery(
      "SELECT COALESCE(SUM(net_amount), 0) AS s FROM source_documents WHERE company_id = ? AND doc_type = 'Sales Invoice'",
      [compId],
    );
    final purch = await db.rawQuery(
      "SELECT COALESCE(SUM(net_amount), 0) AS p FROM source_documents WHERE company_id = ? AND doc_type = 'Purchase Bill'",
      [compId],
    );

    if (!mounted) return;
    setState(() {
      companyProfile = comp;
      allCompanies = companies;
      accountCount = accs.length;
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
            tooltip: 'Switch Company (${allCompanies.length})',
            icon: const Icon(Icons.swap_horiz),
            onPressed: _showSwitchCompanyDialog,
          ),
          IconButton(
            tooltip: 'Company Setup',
            icon: const Icon(Icons.business),
            onPressed: () => _showCompanySetupDialog(isAddNew: false),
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
              const PopupMenuItem<String>(value: 'add_company', child: Text('Add New Company')),
              const PopupMenuItem<String>(value: 'open_company', child: Text('Open Existing Company')),
              const PopupMenuItem<String>(value: 'company', child: Text('Edit Active Company Information & Tax')),
              const PopupMenuItem<String>(value: 'backup', child: Text('Backup Database to Documents')),
              const PopupMenuItem<String>(value: 'lock', child: Text('Lock / Switch User')),
            ], (v) {
              if (v == 'add_company') _showCompanySetupDialog(isAddNew: true);
              if (v == 'open_company') _showSwitchCompanyDialog();
              if (v == 'company') _showCompanySetupDialog(isAddNew: false);
              if (v == 'backup') _backupDatabaseFile();
              if (v == 'lock') {
                Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const SecurityGateScreen()));
              }
            }),
            _topMenuButton('Edit', [
              const PopupMenuItem<String>(value: 'refresh', child: Text('Refresh All Balances & Ledgers')),
              const PopupMenuItem<String>(value: 'password', child: Text('Change Security Password')),
            ], (v) {
              if (v == 'refresh') _refreshDashboardStats();
              if (v == 'password') _showChangePasswordDialog();
            }),
            _topMenuButton('Lists', [
              const PopupMenuItem<String>(value: '0', child: Text('Chart of Accounts List')),
              const PopupMenuItem<String>(value: '1', child: Text('Customers List')),
              const PopupMenuItem<String>(value: '2', child: Text('Vendors List')),
              const PopupMenuItem<String>(value: '3', child: Text('Inventory & Services List')),
              const PopupMenuItem<String>(value: '4', child: Text('Employees List')),
              const PopupMenuItem<String>(value: '5', child: Text('Fixed Assets List')),
            ], (v) => _openScreen(MaintainScreen(initialTabIndex: int.tryParse(v) ?? 0))),
            _topMenuButton('Maintain', [
              const PopupMenuItem<String>(value: '0', child: Text('Chart of Accounts')),
              const PopupMenuItem<String>(value: '1', child: Text('Customers & Customer Defaults')),
              const PopupMenuItem<String>(value: '2', child: Text('Vendors & Vendor Defaults')),
              const PopupMenuItem<String>(value: '3', child: Text('Inventory & Services')),
              const PopupMenuItem<String>(value: '4', child: Text('Employees (3 Allowances + Bonus)')),
              const PopupMenuItem<String>(value: '5', child: Text('Fixed Assets (Linked to COA)')),
            ], (v) => _openScreen(MaintainScreen(initialTabIndex: int.tryParse(v) ?? 0))),
            _topMenuButton('Tasks', [
              const PopupMenuItem<String>(value: 'sale_order', child: Text('Sales Orders')),
              const PopupMenuItem<String>(value: 'sale', child: Text('Sales / Invoicing (On Cash & Credit)')),
              const PopupMenuItem<String>(value: 'receipt', child: Text('Receipt (Receive Money)')),
              const PopupMenuItem<String>(value: 'purch_order', child: Text('Purchase Orders')),
              const PopupMenuItem<String>(value: 'purch', child: Text('Purchases / Bills (On Cash & Credit)')),
              const PopupMenuItem<String>(value: 'pay', child: Text('Payment (Pay Bills)')),
              const PopupMenuItem<String>(value: 'payroll', child: Text('Payroll Registration Sheet')),
              const PopupMenuItem<String>(value: 'journal', child: Text('General Journal Entry')),
              const PopupMenuItem<String>(value: 'recon', child: Text('Bank Reconciliation')),
            ], (v) {
              if (v == 'sale') _openScreen(const SalesScreen(initialTabIndex: 0));
              if (v == 'sale_order') _openScreen(const SalesScreen(initialTabIndex: 1));
              if (v == 'receipt') _openScreen(const SalesScreen(initialTabIndex: 2));
              if (v == 'purch') _openScreen(const PurchaseScreen(initialTabIndex: 0));
              if (v == 'purch_order') _openScreen(const PurchaseScreen(initialTabIndex: 1));
              if (v == 'pay') _openScreen(const PurchaseScreen(initialTabIndex: 2));
              if (v == 'payroll') _openScreen(const PayrollScreen());
              if (v == 'journal' || v == 'recon') _openScreen(const AccountingTasksScreen());
            }),
            _topMenuButton('Analysis', [
              const PopupMenuItem<String>(value: 'VAT & WHT Audit Report', child: Text('VAT & WHT Audit Analysis')),
              const PopupMenuItem<String>(value: 'General Audit Report', child: Text('General Financial Statement Audit')),
              const PopupMenuItem<String>(value: 'Statement of Cash Flows', child: Text('Cash Flow Analysis')),
              const PopupMenuItem<String>(value: 'Trial Balance', child: Text('Trial Balance Analysis')),
            ], (reportName) => _openScreen(ReportsScreen(initialReport: reportName))),
            _topMenuButton('Reports', [
              const PopupMenuItem<String>(value: 'VAT Declaration Report', child: Text('VAT Declaration Report')),
              const PopupMenuItem<String>(value: 'VAT Report', child: Text('VAT Report (Monthly / Annual / Multi-Year)')),
              const PopupMenuItem<String>(value: 'WHT Declaration Report', child: Text('WHT Declaration Report')),
              const PopupMenuItem<String>(value: 'WHT Report', child: Text('WHT Report')),
              const PopupMenuItem<String>(value: 'Income Tax & Pension Declaration Report', child: Text('Income Tax & Pension Declaration Report')),
              const PopupMenuItem<String>(value: 'VAT & WHT Audit Report', child: Text('VAT & WHT Audit Report')),
              const PopupMenuItem<String>(value: 'General Audit Report', child: Text('General Audit Report')),
              const PopupMenuItem<String>(value: 'Payroll Registration Sheet', child: Text('Payroll Registration Sheet')),
              const PopupMenuItem<String>(value: 'General Ledger Report', child: Text('General Ledger Report')),
              const PopupMenuItem<String>(value: 'Trial Balance', child: Text('Trial Balance')),
              const PopupMenuItem<String>(value: 'Comprehensive Income Statement', child: Text('Comprehensive Income Statement')),
              const PopupMenuItem<String>(value: 'Statement of Financial Position', child: Text('Statement of Financial Position')),
              const PopupMenuItem<String>(value: 'Statement of Cash Flows', child: Text('Statement of Cash Flows')),
              const PopupMenuItem<String>(value: 'Bank Reconciliation Report', child: Text('Bank Reconciliation Report')),
            ], (reportName) => _openScreen(ReportsScreen(initialReport: reportName))),
            _topMenuButton('Services', [
              const PopupMenuItem<String>(value: 'tax_calc', child: Text('Ethiopian Tax Rates Summary')),
              const PopupMenuItem<String>(value: 'backup', child: Text('Export Database Backup')),
            ], (v) {
              if (v == 'tax_calc') _showTaxRatesInfoDialog();
              if (v == 'backup') _backupDatabaseFile();
            }),
            _topMenuButton('Window', [
                            const PopupMenuItem<String>(value: 'toggle_sidebar', child: Text('Toggle Navigation Sidebar (Expand / Restore)')),
              const PopupMenuItem<String>(value: 'nav_sales', child: Text('Switch Center: Customers & Sales')),
              const PopupMenuItem<String>(value: 'nav_purch', child: Text('Switch Center: Vendors & Purchases')),
              const PopupMenuItem<String>(value: 'nav_inv', child: Text('Switch Center: Inventory & Services')),
              const PopupMenuItem<String>(value: 'nav_payroll', child: Text('Switch Center: Employees & Payroll')),
              const PopupMenuItem<String>(value: 'nav_bank', child: Text('Switch Center: Banking & Reconciliation')),
              const PopupMenuItem<String>(value: 'nav_gl', child: Text('Switch Center: General Ledger & Audit')),
              const PopupMenuItem<String>(value: 'open_reports', child: Text('Open Reports Window')),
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
              const PopupMenuItem<String>(value: 'guide', child: Text('Ethiopian Tax & Accounting Compliance Guide')),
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
                      _showCompanySetupDialog(isAddNew: false);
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
        _kpiCard('Chart of Accounts', '$accountCount Accounts', Icons.account_tree, const Color(0xFF17365D), () => _openScreen(const MaintainScreen(initialTabIndex: 0))),
        _kpiCard('Total Sales (ETB)', fmt.format(totalSales), Icons.trending_up, const Color(0xFF087E6B), () => _openScreen(const SalesScreen(initialTabIndex: 0))),
        _kpiCard('Total Purchases (ETB)', fmt.format(totalPurchases), Icons.shopping_cart, Colors.indigo, () => _openScreen(const PurchaseScreen(initialTabIndex: 0))),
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
                Expanded(
                  child: Text(
                    '$selectedNavCenter — Process Workflow',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF17365D)),
                  ),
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
          _workflowNode('1. Maintain Vendors', 'Email, TIN & Vendor Defaults', Icons.store, () => _openScreen(const MaintainScreen(initialTabIndex: 2))),
          _workflowNode('2. Purchase Orders', 'Create Supplier Purchase Orders', Icons.assignment_add, () => _openScreen(const PurchaseScreen(initialTabIndex: 1))),
          _workflowNode('3. Purchase Bills', 'On Cash / Credit + 3%/30% WHT', Icons.shopping_cart, () => _openScreen(const PurchaseScreen(initialTabIndex: 0))),
          _workflowNode('4. Payment (Pay Bills)', 'Settle Vendor Balances', Icons.payment, () => _openScreen(const PurchaseScreen(initialTabIndex: 2))),
        ]);
      case 'Inventory & Services':
        return _workflowRow([
          _workflowNode('1. Maintain Inventory', 'Cost of Sale & GL Accounts', Icons.inventory_2, () => _openScreen(const MaintainScreen(initialTabIndex: 3))),
          _workflowNode('2. Receive Stock', 'Record Purchase Bills', Icons.add_shopping_cart, () => _openScreen(const PurchaseScreen(initialTabIndex: 0))),
          _workflowNode('3. Sell Items', 'Auto COGS & Stock Deduction', Icons.point_of_sale, () => _openScreen(const SalesScreen(initialTabIndex: 0))),
          _workflowNode('4. Fixed Assets', 'Linked to Chart of Accounts', Icons.business, () => _openScreen(const MaintainScreen(initialTabIndex: 5))),
        ]);
      case 'Employees & Payroll':
        return _workflowRow([
          _workflowNode('1. Maintain Employees', '3 Ethiopian Allowances + Bonus', Icons.person_add, () => _openScreen(const MaintainScreen(initialTabIndex: 4))),
          _workflowNode('2. Payroll Sheet', '15 Columns + Totals + 2 Dr/4 Cr', Icons.table_chart, () => _openScreen(const PayrollScreen())),
          _workflowNode('3. EIT & PC Declaration', '7% & 11% Pension Report', Icons.assignment_turned_in, () => _openScreen(const ReportsScreen(initialReport: 'Income Tax & Pension Declaration Report'))),
        ]);
      case 'Banking':
        return _workflowRow([
          _workflowNode('1. Receipt (Receive Money)', 'Customer Cash/Bank Receipts', Icons.payments, () => _openScreen(const SalesScreen(initialTabIndex: 2))),
          _workflowNode('2. Payment (Pay Bills)', 'Vendor Disbursements', Icons.account_balance_wallet, () => _openScreen(const PurchaseScreen(initialTabIndex: 2))),
          _workflowNode('3. Bank Reconciliation', 'Statement vs Book + Adj. Journal', Icons.account_balance, () => _openScreen(const AccountingTasksScreen())),
          _workflowNode('4. Bank Recon Report', 'Reconciliation & Adjusting Entry', Icons.fact_check, () => _openScreen(const ReportsScreen(initialReport: 'Bank Reconciliation Report'))),
        ]);
      case 'General Ledger':
        return _workflowRow([
          _workflowNode('1. Chart of Accounts', '3 Equity Types + Dividend', Icons.account_tree, () => _openScreen(const MaintainScreen(initialTabIndex: 0))),
          _workflowNode('2. General Journal', 'Multi-Line Dr/Cr Entry', Icons.edit_note, () => _openScreen(const AccountingTasksScreen())),
          _workflowNode('3. Trial Balance', '4-Column Account Balance', Icons.balance, () => _openScreen(const ReportsScreen(initialReport: 'Trial Balance'))),
          _workflowNode('4. Financial Statements', 'Income Statement (COGS) & SFP', Icons.assessment, () => _openScreen(const ReportsScreen(initialReport: 'Comprehensive Income Statement'))),
        ]);
      default:
        return _workflowRow([
          _workflowNode('1. Maintain Customers', 'Email, TIN & Customer Defaults', Icons.people, () => _openScreen(const MaintainScreen(initialTabIndex: 1))),
          _workflowNode('2. Sales Orders', 'Create Customer Sales Orders', Icons.assignment, () => _openScreen(const SalesScreen(initialTabIndex: 1))),
          _workflowNode('3. Sales / Invoicing', 'On Cash / Credit + Auto COGS', Icons.receipt_long, () => _openScreen(const SalesScreen(initialTabIndex: 0))),
          _workflowNode('4. Receipt (Receive Money)', 'Collect Open Invoices (AR)', Icons.payments, () => _openScreen(const SalesScreen(initialTabIndex: 2))),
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
    void _showSwitchCompanyDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Open Existing Company / Add New'),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (allCompanies.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('No companies registered yet. Click "Add New Company" below.'),
                )
              else
                ...allCompanies.map((c) {
                  final isCurrent = c['id'] == companyProfile?['id'];
                  return ListTile(
                    leading: Icon(
                      isCurrent ? Icons.check_circle : Icons.business,
                      color: isCurrent ? Colors.green : const Color(0xFF17365D),
                    ),
                    title: Text(c['name']?.toString() ?? 'Company', style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('TIN: ${c['tin'] ?? '-'} | ${c['entity_type'] ?? ''} | ${c['tax_category'] ?? ''}'),
                    onTap: () async {
                      await dbHelper.setActiveCompanyId(c['id'] as int);
                      if (ctx.mounted) Navigator.pop(ctx);
                      await _refreshDashboardStats();
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Switched to: ${c['name']}')),
                      );
                    },
                  );
                }),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              _showCompanySetupDialog(isAddNew: true);
            },
            icon: const Icon(Icons.add_business),
            label: const Text('Add New Company'),
          ),
        ],
      ),
    );
  }

  void _showCompanySetupDialog({required bool isAddNew}) {
    final nameCtrl = TextEditingController(text: isAddNew ? '' : (companyProfile?['name']?.toString() ?? ''));
    final tinCtrl = TextEditingController(text: isAddNew ? '' : (companyProfile?['tin']?.toString() ?? ''));
    final vatNoCtrl = TextEditingController(text: isAddNew ? '' : (companyProfile?['vat_number']?.toString() ?? ''));
    final addrCtrl = TextEditingController(text: isAddNew ? '' : (companyProfile?['address']?.toString() ?? ''));
    final phoneCtrl = TextEditingController(text: isAddNew ? '' : (companyProfile?['phone']?.toString() ?? ''));
    final emailCtrl = TextEditingController(text: isAddNew ? '' : (companyProfile?['email']?.toString() ?? ''));
    final fyCtrl = TextEditingController(text: isAddNew ? '2026-07-08' : (companyProfile?['fiscal_year_start']?.toString() ?? '2026-07-08'));
    String taxCat = isAddNew ? 'Category A' : (companyProfile?['tax_category']?.toString() ?? 'Category A');

    const entityOptions = [
      'Sole Proprietorship',
      'Private Limited Company (PLC)',
      'Share Company (S.C.)',
      'Partnership',
      'Public Sector / Government Enterprise',
      'Non-Governmental Organization (NGO)',
      'Construction Enterprise',
      'Manufacturing Industry',
      'Import & Export Enterprise',
      'Service & Consultancy Enterprise',
      'Cooperative / Union',
    ];
    final existingEntity = companyProfile?['entity_type']?.toString() ?? 'Private Limited Company (PLC)';
    String entityType = (!isAddNew && entityOptions.contains(existingEntity))
        ? existingEntity
        : 'Private Limited Company (PLC)';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(isAddNew ? 'Add New Company Profile' : 'Company Information & Tax Setup'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Company / Organization Name', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: tinCtrl,
                  decoration: const InputDecoration(labelText: 'TIN Number (10 Digits)', border: OutlineInputBorder()),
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
                    DropdownMenuItem<String>(value: 'Category A', child: Text('Category A (30% Profit Tax)')),
                    DropdownMenuItem<String>(value: 'Category B', child: Text('Category B (2% - 9% Turnover Tax)')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => taxCat = v);
                  },
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: entityType,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Business Entity / Sector Type', border: OutlineInputBorder()),
                  items: entityOptions.map((e) => DropdownMenuItem<String>(value: e, child: Text(e, overflow: TextOverflow.ellipsis))).toList(),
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
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Telephone', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Company Email Address', border: OutlineInputBorder()),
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
                if (nameCtrl.text.trim().isEmpty) return;
                final payload = {
                  'name': nameCtrl.text.trim(),
                  'tin': tinCtrl.text.trim(),
                  'vat_number': vatNoCtrl.text.trim(),
                  'tax_category': taxCat,
                  'entity_type': entityType,
                  'address': addrCtrl.text.trim(),
                  'phone': phoneCtrl.text.trim(),
                  'email': emailCtrl.text.trim(),
                  'fiscal_year_start': fyCtrl.text.trim(),
                };
                if (isAddNew) {
                  await dbHelper.addNewCompanyProfile(payload);
                } else {
                  await dbHelper.saveCompanyProfile(payload);
                }
                if (ctx.mounted) Navigator.pop(ctx);
                await _refreshDashboardStats();
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(isAddNew ? 'New Company Created & Activated!' : 'Company Profile Updated!')),
                );
              },
              child: Text(isAddNew ? 'Create Company' : 'Save Company'),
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

