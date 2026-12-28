import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'database_helper.dart';
import 'maintain_screen.dart';
import 'sales_screen.dart';
import 'purchases_screen.dart';
import 'payroll_screen.dart';
import 'accounting_tasks_screen.dart';
import 'reports_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DatabaseHelper.instance.database;
  await DatabaseHelper.instance.runAutoMonthEndDepreciation();
  runApp(const EthiopianPeachtreeApp());
}

class EthiopianPeachtreeApp extends StatelessWidget {
  const EthiopianPeachtreeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ethiopian ERP & Tax Accounting',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF17365D),
          primary: const Color(0xFF17365D),
          secondary: const Color(0xFF087E6B),
        ),
        scaffoldBackgroundColor: const Color(0xFFF3F5F8),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF17365D),
          foregroundColor: Colors.white,
          elevation: 2,
        ),
      ),
      home: const StartupGateScreen(),
    );
  }
}

// =============================================================================
// 1. STARTUP GATE: CHECKS 1-YEAR LICENSE EXPIRY -> THEN ROLE-BASED LOGIN
// =============================================================================
class StartupGateScreen extends StatefulWidget {
  const StartupGateScreen({super.key});

  @override
  State<StartupGateScreen> createState() => _StartupGateScreenState();
}

class _StartupGateScreenState extends State<StartupGateScreen> {
  bool isLoading = true;
  bool isLicenseValid = false;

  @override
  void initState() {
    super.initState();
    _checkLicenseStatus();
  }

  Future<void> _checkLicenseStatus() async {
    final db = DatabaseHelper.instance;
    final status = await db.getAppSetting('activation_status');
    final expiryStr = await db.getAppSetting('license_expiry_date');

    bool valid = false;
    if (status == 'active' && expiryStr != null && expiryStr.isNotEmpty) {
      final expiry = DateTime.tryParse(expiryStr);
      if (expiry != null && DateTime.now().isBefore(expiry)) {
        valid = true;
      }
    }
    if (!mounted) return;
    setState(() {
      isLicenseValid = valid;
      isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!isLicenseValid) {
      return ActivationScreen(
        onActivated: () {
          setState(() => isLicenseValid = true);
        },
      );
    }
    return const LoginScreen();
  }
}

// =============================================================================
// 2. ACTIVATION & 1-YEAR RENEWAL SCREEN (323232 + FORMULA: (CODE * 5) + 3232)
// =============================================================================
class ActivationScreen extends StatefulWidget {
  final VoidCallback onActivated;
  const ActivationScreen({super.key, required this.onActivated});

  @override
  State<ActivationScreen> createState() => _ActivationScreenState();
}

class _ActivationScreenState extends State<ActivationScreen> {
  final DatabaseHelper dbHelper = DatabaseHelper.instance;
  final TextEditingController customerCtrl = TextEditingController();
  final TextEditingController keyCtrl = TextEditingController();
  String deviceCode = '------';
  String errorText = '';

  @override
  void initState() {
    super.initState();
    _loadOrGenerateDeviceCode();
  }

  Future<void> _loadOrGenerateDeviceCode() async {
    String? savedCode = await dbHelper.getAppSetting('device_request_code');
    if (savedCode == null || savedCode.length != 6) {
      final rng = Random.secure();
      savedCode = (100000 + rng.nextInt(900000)).toString();
      await dbHelper.setAppSetting('device_request_code', savedCode);
    }
    final existingName = await dbHelper.getAppSetting('customer_name');
    if (existingName != null && existingName.isNotEmpty) {
      customerCtrl.text = existingName;
    }
    if (!mounted) return;
    setState(() => deviceCode = savedCode!);
  }

  Future<void> _regenerateNewRequestCode() async {
    final rng = Random.secure();
    final newCode = (100000 + rng.nextInt(900000)).toString();
    await dbHelper.setAppSetting('device_request_code', newCode);
    if (!mounted) return;
    setState(() {
      deviceCode = newCode;
      keyCtrl.clear();
      errorText = '';
    });
  }

  String _computeExpectedKey(String codeStr) {
    final codeNum = int.tryParse(codeStr) ?? 0;
    final expected = (codeNum * 5) + 3232;
    return expected.toString();
  }

  Future<void> _verifyAndActivate() async {
    final entered = keyCtrl.text.trim();
    final expected = _computeExpectedKey(deviceCode);

    if (entered == '323232' || entered == expected) {
      final oneYearFromNow = DateTime.now().add(const Duration(days: 365));
      await dbHelper.saveActivation(
        licenseKey: entered,
        deviceId: deviceCode,
        customerName: customerCtrl.text.trim().isEmpty ? 'Licensed Enterprise' : customerCtrl.text.trim(),
      );
      await dbHelper.setAppSetting('license_expiry_date', oneYearFromNow.toIso8601String());
      await _regenerateNewRequestCode();
      widget.onActivated();
    } else {
      setState(() => errorText = 'Invalid Activation Key. Please enter your 1-Year Key.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF17365D),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Card(
            elevation: 8,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 440),
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.verified_user, size: 56, color: Color(0xFF17365D)),
                  const SizedBox(height: 10),
                  const Text(
                    'Software License Activation',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF17365D)),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Valid for 1 Year (365 Days) from Activation Date',
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE9EEF5),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF17365D)),
                    ),
                    child: Column(
                      children: [
                        const Text('DEVICE REQUEST CODE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        SelectableText(
                          deviceCode,
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 4,
                            color: Color(0xFF17365D),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: customerCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Company / Customer Name',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.business),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: keyCtrl,
                    keyboardType: TextInputType.number,
                    onSubmitted: (_) => _verifyAndActivate(),
                    decoration: InputDecoration(
                      labelText: 'Enter Activation Key',
                      errorText: errorText.isEmpty ? null : errorText,
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.vpn_key),
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF087E6B),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _verifyAndActivate,
                      icon: const Icon(Icons.lock_open),
                      label: const Text('ACTIVATE 1-YEAR LICENSE'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// 3. ROLE-BASED USER LOGIN SCREEN (PEACHTREE SECURITY ROLES)
// =============================================================================
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
    State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController passCtrl = TextEditingController();
  List<Map<String, dynamic>> userList = [];
  String selectedUsername = 'Admin';
  String errorMsg = '';

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    final users = await DatabaseHelper.instance.getAllUsers();
    if (!mounted) return;
    setState(() {
      userList = users;
      if (users.isNotEmpty && !users.any((u) => u['username'].toString() == selectedUsername)) {
        selectedUsername = users.first['username'].toString();
      }
    });
  }

  Future<void> _login() async {
    final entered = passCtrl.text.trim();
    if (entered == '323232') {
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const PeachtreeMainWorkspace(currentUser: 'Admin', currentRole: 'Admin')),
      );
      return;
    }

    final matched = userList.where((u) => u['username'].toString() == selectedUsername).toList();
    if (matched.isNotEmpty && matched.first['password'].toString() == entered) {
      final role = matched.first['role']?.toString() ?? 'Admin';
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => PeachtreeMainWorkspace(currentUser: selectedUsername, currentRole: role)),
      );
      return;
    }

    final fallbackPass = await DatabaseHelper.instance.getAppSetting('app_password') ?? '1234';
    if (selectedUsername == 'Admin' && entered == fallbackPass) {
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const PeachtreeMainWorkspace(currentUser: 'Admin', currentRole: 'Admin')),
      );
    } else {
      setState(() => errorMsg = 'Incorrect password for $selectedUsername.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF17365D),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Card(
            elevation: 8,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 420),
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.account_balance, size: 54, color: Color(0xFF17365D)),
                  const SizedBox(height: 10),
                  const Text(
                    'Ethiopian ERP & Tax Accounting',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: Color(0xFF17365D)),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'IFRS • IPSAS • Role-Based Security',
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                  const SizedBox(height: 18),
                  DropdownButtonFormField<String>(
                    value: userList.any((u) => u['username'].toString() == selectedUsername) ? selectedUsername : null,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Select User Account / Role',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.person),
                    ),
                    items: userList.map((u) {
                      final uname = u['username'].toString();
                      final role = u['role']?.toString() ?? 'Admin';
                      return DropdownMenuItem<String>(
                        value: uname,
                        child: Text('$uname ($role)'),
                      );
                    }).toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => selectedUsername = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: passCtrl,
                    obscureText: true,
                    onSubmitted: (_) => _login(),
                    decoration: InputDecoration(
                      labelText: 'Enter Password (Default Admin: 1234)',
                      errorText: errorMsg.isEmpty ? null : errorMsg,
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.lock),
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
                      onPressed: _login,
                      icon: const Icon(Icons.login),
                      label: const Text('OPEN COMPANY'),
                    ),
                  ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
// =============================================================================
// 4. PEACHTREE MAIN WORKSPACE (ROLE-BASED ACCESS + MULTI-COMPANY + FLOWCHARTS)
// =============================================================================
class PeachtreeMainWorkspace extends StatefulWidget {
  final String currentUser;
  final String currentRole;
  const PeachtreeMainWorkspace({
    super.key,
    this.currentUser = 'Admin',
    this.currentRole = 'Admin',
  });

  @override
  State<PeachtreeMainWorkspace> createState() => _PeachtreeMainWorkspaceState();
}

class _PeachtreeMainWorkspaceState extends State<PeachtreeMainWorkspace> {
  final DatabaseHelper dbHelper = DatabaseHelper.instance;
  final NumberFormat fmt = NumberFormat('#,##0.00');

  int selectedCenterIndex = 0;
  Map<String, dynamic>? company;
  List<Map<String, dynamic>> allCompanies = [];
  double totalCash = 0.0;
  double totalAR = 0.0;
  double totalAP = 0.0;
  double netVatPayable = 0.0;

  final List<String> navigationCenters = const [
    'Business Status',
    'Customers & Sales',
    'Vendors & Purchases',
    'Inventory & Services',
    'Employees & Payroll',
    'Banking & General Ledger',
    'Reports & Forms',
  ];

  bool get _canAccessSales =>
      widget.currentRole == 'Admin' ||
      widget.currentRole == 'Accountant' ||
      widget.currentRole == 'A/R Representative';

  bool get _canAccessPurchases =>
      widget.currentRole == 'Admin' ||
      widget.currentRole == 'Accountant' ||
      widget.currentRole == 'A/P Representative';

  bool get _canAccessPayroll =>
      widget.currentRole == 'Admin' ||
      widget.currentRole == 'Accountant' ||
      widget.currentRole == 'Payroll Officer';

  bool get _canAccessGeneralLedger =>
      widget.currentRole == 'Admin' || widget.currentRole == 'Accountant';

  bool get _canManageSecurity => widget.currentRole == 'Admin';

  @override
  void initState() {
    super.initState();
    _refreshDashboard();
  }

  Future<void> _refreshDashboard() async {
    await dbHelper.runAutoMonthEndDepreciation();
    final comp = await dbHelper.getCompanyProfile();
    final companies = await dbHelper.getAllCompanies();
    final now = DateTime.now();
    final start = DateFormat('yyyy-MM-dd').format(DateTime(now.year, now.month, 1));
    final end = DateFormat('yyyy-MM-dd').format(DateTime(now.year, now.month + 1, 0));

    final tb = await dbHelper.getTrialBalance('2000-01-01', '2099-12-31');
    final vat = await dbHelper.getMorVatDeclarationData(start, end);

    double cashSum = 0.0;
    double arSum = 0.0;
    double apSum = 0.0;

    for (final r in tb) {
      final type = r['type']?.toString() ?? '';
      final open = (r['opening_balance'] as num?)?.toDouble() ?? 0.0;
      final dr = (r['total_debit'] as num?)?.toDouble() ?? 0.0;
      final cr = (r['total_credit'] as num?)?.toDouble() ?? 0.0;
      final name = (r['account_name']?.toString() ?? '').toLowerCase();

      if (type == 'Cash') {
        cashSum += (open + dr - cr);
      } else if (type == 'Accounts Receivable') {
        if (name.contains('allowance')) {
          arSum -= (open + cr - dr);
        } else {
          arSum += (open + dr - cr);
        }
      } else if (type == 'Accounts Payable') {
        apSum += (open + cr - dr);
      }
    }

    if (!mounted) return;
    setState(() {
      company = comp;
      allCompanies = companies;
      totalCash = cashSum;
      totalAR = arSum;
      totalAP = apSum;
      netVatPayable = (vat['net_vat_payable'] as num?)?.toDouble() ?? 0.0;
    });
  }

  Future<void> _openScreen(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    _refreshDashboard();
  }

  void _denyAccessSnack(String moduleName) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Access Denied: Role "${widget.currentRole}" cannot modify $moduleName.'),
        backgroundColor: Colors.red.shade800,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final compName = company?['name']?.toString() ?? 'Setup Company Profile (File -> Company Setup)';
    final compTin = company?['tin']?.toString() ?? 'Not Set';
    final compCat = company?['tax_category']?.toString() ?? 'Category A';

    return Scaffold(
      body: Column(
        children: [
          // 1. TOP PEACHTREE CLASSIC MENU BAR
          Container(
            color: const Color(0xFF17365D),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: SafeArea(
              bottom: false,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildTopMenuButton('File', [
                      const PopupMenuItem(value: 'company', child: Text('Company Setup & Tax Profile')),
                      const PopupMenuItem(value: 'new_company', child: Text('Create New Company (Add Company)')),
                      const PopupMenuItem(value: 'switch_company', child: Text('Switch / Open Company')),
                      const PopupMenuDivider(),
                      const PopupMenuItem(value: 'users', child: Text('User Security & Passwords (Role-Based)')), 
                      const PopupMenuDivider(),
                      const PopupMenuItem(value: 'backup', child: Text('Backup Database (.db)')),
                      const PopupMenuItem(value: 'restore', child: Text('Restore Database (.db)')),
                      const PopupMenuDivider(),
                      const PopupMenuItem(value: 'logout', child: Text('Switch User / Logout')),
                    ], _handleFileMenu),
                    _buildTopMenuButton('Maintain', [
                      const PopupMenuItem(value: 'coa', child: Text('Chart of Accounts (Standard Types & +3 IDs)')),
                      const PopupMenuItem(value: 'cust', child: Text('Customers / Prospects & Defaults')),
                      const PopupMenuItem(value: 'vend', child: Text('Vendors / Suppliers & Defaults')),
                      const PopupMenuItem(value: 'inv', child: Text('Inventory & Services')),
                      const PopupMenuItem(value: 'emp', child: Text('Employees & Ethiopian Allowances')),
                      const PopupMenuItem(value: 'asset', child: Text('Fixed Assets (Annual Rate & Month-End Auto)')),
                    ], _handleMaintainMenu),
                    _buildTopMenuButton('Tasks', [
                      const PopupMenuItem(value: 'inv_sale', child: Text('Sales / Invoicing')),
                      const PopupMenuItem(value: 'sale_order', child: Text('Sales Orders')),
                      const PopupMenuItem(value: 'receipt', child: Text('Receipts (Receive Money)')),
                      const PopupMenuItem(value: 'bill_purch', child: Text('Purchases / Receive Inventory')),
                      const PopupMenuItem(value: 'purch_order', child: Text('Purchase Orders')),
                      const PopupMenuItem(value: 'payment', child: Text('Payments (Pay Bills)')),
                      const PopupMenuItem(value: 'payroll', child: Text('Payroll Registration Sheet')),
                      const PopupMenuItem(value: 'journal', child: Text('General Journal & Adjusting Entry')),
                      const PopupMenuItem(value: 'bank_rec', child: Text('Bank Reconciliation')),
                    ], _handleTasksMenu),
                    _buildTopMenuButton('Reports & Forms', [
                      const PopupMenuItem(value: 'VAT Declaration Report', child: Text('VAT Declaration Report')),
                      const PopupMenuItem(value: 'VAT Report', child: Text('VAT Report (Detailed)')),
                      const PopupMenuItem(value: 'WHT Declaration Report', child: Text('WHT Declaration Report')),
                      const PopupMenuItem(value: 'WHT Report', child: Text('WHT Report (Detailed)')),
                      const PopupMenuItem(value: 'Income Tax & Pension Declaration Report', child: Text('Income Tax & Pension Declaration')),
                      const PopupMenuItem(value: 'VAT Audit Report', child: Text('VAT Audit Report')),
                      const PopupMenuItem(value: 'WHT Audit Report', child: Text('WHT Audit Report')),
                      const PopupMenuItem(value: 'General Audit Report', child: Text('General Audit Report')),
                      const PopupMenuItem(value: 'Payroll Registration Sheet', child: Text('Payroll Registration Sheet')),
                      const PopupMenuItem(value: 'General Ledger Report', child: Text('General Ledger Report')),
                      const PopupMenuItem(value: 'Trial Balance', child: Text('Trial Balance')),
                      const PopupMenuItem(value: 'Comprehensive Income Statement', child: Text('Comprehensive Income Statement')),
                      const PopupMenuItem(value: 'Retained Earnings Statement', child: Text('Retained Earnings Statement')),
                      const PopupMenuItem(value: 'Statement of Financial Position', child: Text('Statement of Financial Position')),
                      const PopupMenuItem(value: 'Statement of Cash Flows', child: Text('Statement of Cash Flows')),
                      const PopupMenuItem(value: 'Bank Reconciliation Report', child: Text('Bank Reconciliation Report')),
                    ], (rep) => _openScreen(ReportsScreen(initialReport: rep))),
                    const SizedBox(width: 16),
                    InkWell(
                      onTap: _showSwitchCompanyDialog,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white12,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          children: [
                                                        const Icon(Icons.apartment, color: Colors.amber, size: 15),
                            const SizedBox(width: 6),
                            Text(
                              '$compName (TIN: $compTin | $compCat)',
                              style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.w600, fontSize: 12),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.arrow_drop_down, color: Colors.amber, size: 18),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.teal.shade700,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'User: ${widget.currentUser} (${widget.currentRole})',
                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 2. MAIN BODY: LEFT NAVIGATION CENTERS + RIGHT INTERACTIVE FLOWCHART
          Expanded(
            child: Row(
              children: [
                Container(
                  width: 225,
                  color: const Color(0xFF223E66),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        color: const Color(0xFF1A3152),
                        width: double.infinity,
                        child: const Text(
                          'NAVIGATION CENTERS',
                          style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1),
                        ),
                      ),
                      Expanded(
                        child: ListView.builder(
                          itemCount: navigationCenters.length,
                          itemBuilder: (context, index) {
                            final isSelected = selectedCenterIndex == index;
                            return ListTile(
                              selected: isSelected,
                              selectedTileColor: const Color(0xFF087E6B),
                              leading: Icon(
                                _centerIcon(index),
                                color: isSelected ? Colors.white : Colors.white70,
                                size: 20,
                              ),
                              title: Text(
                                navigationCenters[index],
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                  fontSize: 13,
                                ),
                              ),
                              onTap: () => setState(() => selectedCenterIndex = index),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),

                // RIGHT WORKFLOW DIAGRAM PANEL
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildTopSummaryCards(),
                        const SizedBox(height: 18),
                        Card(
                          elevation: 2,
                          color: Colors.white,
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: _buildSelectedCenterFlowchart(),
                          ),
                        ),
                      ],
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

  IconData _centerIcon(int index) {
    switch (index) {
      case 0:
        return Icons.dashboard;
      case 1:
        return Icons.point_of_sale;
      case 2:
        return Icons.shopping_bag;
      case 3:
        return Icons.inventory_2;
      case 4:
        return Icons.people_alt;
      case 5:
        return Icons.account_balance;
      case 6:
        return Icons.bar_chart;
      default:
        return Icons.circle;
    }
  }

  Widget _buildTopMenuButton(String title, List<PopupMenuEntry<String>> items, Function(String) onSelect) {
    return PopupMenuButton<String>(
      onSelected: onSelect,
      itemBuilder: (_) => items,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
      ),
    );
  }

  void _handleFileMenu(String val) {
    if (val == 'company') _showCompanySetupDialog(isNewCompany: false);
    if (val == 'new_company') _showCompanySetupDialog(isNewCompany: true);
    if (val == 'switch_company') _showSwitchCompanyDialog();
    if (val == 'users') {
      if (!_canManageSecurity) {
        _denyAccessSnack('User Security & Passwords');
        return;
      }
      _showUserSecurityManagerDialog();
    }
    if (val == 'backup') _backupDatabase();
    if (val == 'restore') _restoreDatabase();
    if (val == 'logout') {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
    }
  }

  void _handleMaintainMenu(String val) {
    if (!_canAccessGeneralLedger && val == 'coa') {
      _denyAccessSnack('Chart of Accounts');
      return;
    }
    final map = {'coa': 0, 'cust': 1, 'vend': 2, 'inv': 3, 'emp': 4, 'asset': 5};
    _openScreen(MaintainScreen(initialTabIndex: map[val] ?? 0));
  }

  void _handleTasksMenu(String val) {
    if (val == 'inv_sale' || val == 'sale_order' || val == 'receipt') {
      if (!_canAccessSales) {
        _denyAccessSnack('Sales & Accounts Receivable');
        return;
      }
      final idx = val == 'inv_sale' ? 0 : (val == 'sale_order' ? 1 : 2);
      _openScreen(SalesScreen(initialTabIndex: idx));
    } else if (val == 'bill_purch' || val == 'purch_order' || val == 'payment') {
      if (!_canAccessPurchases) {
        _denyAccessSnack('Purchases & Accounts Payable');
        return;
      }
      final idx = val == 'bill_purch' ? 0 : (val == 'purch_order' ? 1 : 2);
      _openScreen(PurchaseScreen(initialTabIndex: idx));
    } else if (val == 'payroll') {
      if (!_canAccessPayroll) {
        _denyAccessSnack('Payroll Registration Sheet');
        return;
      }
      _openScreen(const PayrollScreen());
    } else if (val == 'journal') {
      if (!_canAccessGeneralLedger) {
        _denyAccessSnack('General Journal & Adjusting Entry');
        return;
      }
      _openScreen(const AccountingTasksScreen(initialTabIndex: 0));
    } else if (val == 'bank_rec') {
      if (!_canAccessGeneralLedger) {
        _denyAccessSnack('Bank Reconciliation');
        return;
      }
      _openScreen(const AccountingTasksScreen(initialTabIndex: 1));
    }
  }
   // ===========================================================================
  // TOP SUMMARY CARDS & 7 INTERACTIVE PEACHTREE WORKFLOW DIAGRAMS
  // ===========================================================================
  Widget _buildTopSummaryCards() {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _kpiCard('Cash & Bank Balance', totalCash, Icons.account_balance_wallet, const Color(0xFF087E6B)),
        _kpiCard('Accounts Receivable', totalAR, Icons.call_received, const Color(0xFF17365D)),
        _kpiCard('Accounts Payable', totalAP, Icons.call_made, const Color(0xFFB45309)),
        _kpiCard('Net VAT Payable (Month)', netVatPayable, Icons.receipt_long,
            netVatPayable >= 0 ? const Color(0xFFB91C1C) : const Color(0xFF047857)),
      ],
    );
  }

  Widget _kpiCard(String title, double amount, IconData icon, Color accent) {
    return Container(
      width: 230,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border(left: BorderSide(color: accent, width: 5)),
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accent, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.black54)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${fmt.format(amount)} ETB',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: accent),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedCenterFlowchart() {
    switch (selectedCenterIndex) {
      case 0:
        return _flowchartLayout(
          'Business Status & Executive Overview',
          'Quick access to core accounting cycles, Ethiopian tax declarations, and financial statements.',
          [
            _flowNode('Company Setup\n(11 Entities + Auto COA)', Icons.business, const Color(0xFF17365D), () => _showCompanySetupDialog(isNewCompany: false)),
            _flowArrow(),
            _flowNode('Chart of Accounts\n(Standard Types & +3 IDs)', Icons.account_tree, const Color(0xFF087E6B), () => _openScreen(const MaintainScreen(initialTabIndex: 0))),
            _flowArrow(),
            _flowNode('General Journal &\nAdjusting Entry', Icons.edit_note, const Color(0xFF1E40AF), () => _openScreen(const AccountingTasksScreen(initialTabIndex: 0))),
            _flowArrow(),
            _flowNode('16 Financial &\nTax Reports', Icons.bar_chart, const Color(0xFF047857), () => _openScreen(const ReportsScreen())),
          ],
        );
      case 1:
        return _flowchartLayout(
          'Customers & Sales Workflow (Accounts Receivable)',
          'Manage customers, issue VAT/WHT invoices, track orders, and collect payments.',
          [
            _flowNode('1. Customers &\nDefaults', Icons.people, const Color(0xFF17365D), () => _openScreen(const MaintainScreen(initialTabIndex: 1))),
            _flowArrow(),
            _flowNode('2. Sales Orders', Icons.assignment, const Color(0xFF0F766E), () => _openScreen(const SalesScreen(initialTabIndex: 1))),
            _flowArrow(),
            _flowNode('3. Sales Invoices\n(15% VAT & QR)', Icons.receipt_long, const Color(0xFF087E6B), () => _openScreen(const SalesScreen(initialTabIndex: 0))),
            _flowArrow(),
            _flowNode('4. Receive Money\n(Receipt Voucher)', Icons.payments, const Color(0xFF047857), () => _openScreen(const SalesScreen(initialTabIndex: 2))),
          ],
        );
      case 2:
        return _flowchartLayout(
          'Vendors & Purchases Workflow (Accounts Payable)',
          'Manage suppliers, track 3% / 30% WHT, record bills, and disburse payments.',
          [
            _flowNode('1. Vendors &\nDefaults', Icons.store, const Color(0xFF17365D), () => _openScreen(const MaintainScreen(initialTabIndex: 2))),
            _flowArrow(),
            _flowNode('2. Purchase Orders', Icons.assignment_add, const Color(0xFFB45309), () => _openScreen(const PurchaseScreen(initialTabIndex: 1))),
            _flowArrow(),
            _flowNode('3. Purchase Bills\n(Input VAT & WHT)', Icons.shopping_cart, const Color(0xFF9A3412), () => _openScreen(const PurchaseScreen(initialTabIndex: 0))),
            _flowArrow(),
            _flowNode('4. Pay Bills\n(Payment Voucher)', Icons.account_balance_wallet, const Color(0xFF7C2D12), () => _openScreen(const PurchaseScreen(initialTabIndex: 2))),
          ],
        );
      case 3:
        return _flowchartLayout(
          'Inventory & Fixed Assets Management',
          'Track perpetual stock, automatic COGS, and annual/month-end fixed asset depreciation.',
          [
            _flowNode('1. Inventory Items\n& Cost of Sale', Icons.inventory_2, const Color(0xFF087E6B), () => _openScreen(const MaintainScreen(initialTabIndex: 3))),
            _flowArrow(),
            _flowNode('2. Receive Stock\n(Purchases)', Icons.add_shopping_cart, const Color(0xFF17365D), () => _openScreen(const PurchaseScreen(initialTabIndex: 0))),
            _flowArrow(),
            _flowNode('3. Fixed Assets\n(Annual Rate %)', Icons.business_center, const Color(0xFF1E40AF), () => _openScreen(const MaintainScreen(initialTabIndex: 5))),
            _flowArrow(),
            _flowNode('4. Trial Balance &\nAsset Valuation', Icons.balance, const Color(0xFF047857), () => _openScreen(const ReportsScreen(initialReport: 'Trial Balance'))),
          ],
        );
      case 4:
        return _flowchartLayout(
          'Employees & Ethiopian Payroll Cycle',
          'Compute progressive EIT (0%-35%), 7% & 11% pension, allowances, and 2 Dr / 4 Cr GL posting.',
          [
            _flowNode('1. Employees &\nAllowances', Icons.badge, const Color(0xFF17365D), () => _openScreen(const MaintainScreen(initialTabIndex: 4))),
            _flowArrow(),
            _flowNode('2. Payroll Sheet\n(15 Columns)', Icons.table_chart, const Color(0xFF087E6B), () => _openScreen(const PayrollScreen())),
            _flowArrow(),
            _flowNode('3. Income Tax &\nPension Form', Icons.account_balance, const Color(0xFFB91C1C), () => _openScreen(const ReportsScreen(initialReport: 'Income Tax & Pension Declaration Report'))),
            _flowArrow(),
            _flowNode('4. Payroll Report\nPrint / PDF', Icons.print, const Color(0xFF047857), () => _openScreen(const ReportsScreen(initialReport: 'Payroll Registration Sheet'))),
          ],
        );
      case 5:
        return _flowchartLayout(
          'Banking & General Ledger Cycle',
          'Record 5-column adjusting entries, reconcile bank statements, and inspect full ledger accounts.',
          [
           _flowNode('1. Chart of Accounts\n(18 Account Types)', Icons.account_tree, const Color(0xFF17365D), () => _openScreen(const MaintainScreen(initialTabIndex: 0))),
            _flowArrow(),
            _flowNode('2. General & Adjusting\nJournal (5-Col)', Icons.edit_note, const Color(0xFF1E40AF), () => _openScreen(const AccountingTasksScreen(initialTabIndex: 0))),
            _flowArrow(),
            _flowNode('3. Bank\nReconciliation', Icons.account_balance, const Color(0xFF087E6B), () => _openScreen(const AccountingTasksScreen(initialTabIndex: 1))),
            _flowArrow(),
            _flowNode('4. General Ledger\n(8-Col Report)', Icons.menu_book, const Color(0xFF047857), () => _openScreen(const ReportsScreen(initialReport: 'General Ledger Report'))),
          ],
        );
      default:
        return _flowchartLayout(
          'IFRS Financial Statements, Tax Declarations & Audit Reports',
          'All 16 financial, tax, and audit reports with unified Screen-to-PDF printing and export.',
          [
            _flowNode('VAT & WHT\nDeclarations', Icons.receipt, const Color(0xFFB91C1C), () => _openScreen(const ReportsScreen(initialReport: 'VAT Declaration Report'))),
            _flowArrow(),
            _flowNode('Trial Balance &\nIncome Statement', Icons.analytics, const Color(0xFF17365D), () => _openScreen(const ReportsScreen(initialReport: 'Comprehensive Income Statement'))),
            _flowArrow(),
            _flowNode('Financial Position &\nCash Flows', Icons.account_balance, const Color(0xFF087E6B), () => _openScreen(const ReportsScreen(initialReport: 'Statement of Financial Position'))),
            _flowArrow(),
            _flowNode('VAT, WHT & General\nAudit Reports', Icons.verified, const Color(0xFF047857), () => _openScreen(const ReportsScreen(initialReport: 'General Audit Report'))),
          ],
        );
    }
  }

  Widget _flowchartLayout(String title, String subtitle, List<Widget> flowItems) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF17365D))),
        const SizedBox(height: 4),
        Text(subtitle, style: const TextStyle(fontSize: 13, color: Colors.black54)),
        const Divider(height: 24),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: flowItems),
        ),
      ],
    );
  }

  Widget _flowNode(String label, IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 170,
        height: 115,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color, width: 1.5),
        ),
                child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 30),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: color),
            ),
          ],
        ),
      ),
    );
  }

  Widget _flowArrow() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 8),
      child: Icon(Icons.arrow_forward_rounded, color: Colors.black45, size: 28),
    );
  }

  // ===========================================================================
  // PEACHTREE USER SECURITY & ROLE-BASED PASSWORDS MANAGER
  // ===========================================================================
  Future<void> _showUserSecurityManagerDialog() async {
    final userCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final fullCtrl = TextEditingController();
    String selectedRole = 'Accountant';

    const roles = [
      'Admin',
      'Accountant',
      'A/R Representative',
      'A/P Representative',
      'Payroll Officer',
      'Auditor (View Only)',
    ];

    List<Map<String, dynamic>> users = await dbHelper.getAllUsers();
    if (!mounted) return;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('User Security & Role-Based Passwords'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: userCtrl,
                    decoration: const InputDecoration(labelText: 'Username (e.g., Accountant1, Cashier)', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: fullCtrl,
                    decoration: const InputDecoration(labelText: 'Full Name', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: selectedRole,
                    decoration: const InputDecoration(labelText: 'User Access Role', border: OutlineInputBorder()),
                    items: roles.map((r) => DropdownMenuItem<String>(value: r, child: Text(r))).toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => selectedRole = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: passCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'User Password', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: () async {
                      if (userCtrl.text.trim().isEmpty || passCtrl.text.trim().isEmpty) return;
                      await dbHelper.saveUserAccount(
                        username: userCtrl.text.trim(),
                        password: passCtrl.text.trim(),
                        role: selectedRole,
                        fullName: fullCtrl.text.trim(),
                      );
                      users = await dbHelper.getAllUsers();
                      userCtrl.clear();
                      passCtrl.clear();
                      fullCtrl.clear();
                      setDialogState(() {});
                    },
                    icon: const Icon(Icons.person_add),
                    label: const Text('Save / Update User Role'),
                  ),
                  const Divider(height: 20),
                  ...users.map((u) => ListTile(
                        dense: true,
                        leading: const Icon(Icons.verified_user, color: Color(0xFF17365D)),
                        title: Text('${u['username']} (${u['role']})', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('Full Name: ${u['full_name'] ?? '-'}'),
                        trailing: u['username'] == 'Admin'
                            ? const Text('Primary Admin', style: TextStyle(fontSize: 11, color: Colors.teal))
                            : IconButton(
                                icon: const Icon(Icons.delete_outline, color: Colors.red),
                                onPressed: () async {
                                  await dbHelper.deleteUserAccount(u['id'] as int);
                                  users = await dbHelper.getAllUsers();
                                  setDialogState(() {});
                                },
                              ),
                      )),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // MULTI-COMPANY SWITCHER & COMPANY SETUP (11 BUSINESS ENTITIES + AUTO COA)
  // ===========================================================================
  Future<void> _showSwitchCompanyDialog() async {
    final companies = await dbHelper.getAllCompanies();
    final activeId = await dbHelper.getActiveCompanyId();
    if (!mounted) return;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Switch / Open Company'),
        content: SizedBox(
          width: 440,
          child: companies.isEmpty
              ? const Text('No companies created yet. Tap "Create New Company" below.')
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: companies.length,
                  itemBuilder: (context, idx) {
                    final c = companies[idx];
                    final isCurrent = c['id'] == activeId;
                    return ListTile(
                      leading: Icon(
                        isCurrent ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                        color: const Color(0xFF17365D),
                      ),
                      title: Text(c['name'].toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('TIN: ${c['tin']} | ${c['entity_type']}'),
                      onTap: () async {
                        await dbHelper.setActiveCompanyId(c['id'] as int);
                        if (ctx.mounted) Navigator.pop(ctx);
                        _refreshDashboard();
                      },
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _showCompanySetupDialog(isNewCompany: true);
            },
            child: const Text('+ Create New Company'),
          ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  void _showCompanySetupDialog({required bool isNewCompany}) {
    final existing = isNewCompany ? null : company;
    final nameCtrl = TextEditingController(text: existing?['name']?.toString() ?? '');
    final tinCtrl = TextEditingController(text: existing?['tin']?.toString() ?? '');
    final vatCtrl = TextEditingController(text: existing?['vat_number']?.toString() ?? '');
    final addrCtrl = TextEditingController(text: existing?['address']?.toString() ?? '');
    final phoneCtrl = TextEditingController(text: existing?['phone']?.toString() ?? '');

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

    final rawEntity = existing?['entity_type']?.toString() ?? 'Private Limited Company (PLC)';
    String selectedEntity = entityOptions.contains(rawEntity) ? rawEntity : 'Private Limited Company (PLC)';
    String selectedTaxCat = existing?['tax_category']?.toString() ?? 'Category A';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(isNewCompany ? 'Create New Company Profile' : 'Company Setup & Ethiopian Tax Profile'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Legal Company / Organization Name', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: tinCtrl,
                  decoration: const InputDecoration(labelText: 'TIN Number (10 Digits)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: vatCtrl,
                  decoration: const InputDecoration(labelText: 'VAT Registration Number', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: selectedEntity,
                  isExpanded: true,
                  decoration: const InputDecoration(
                                        labelText: 'Business Entity Type (Auto-Loads +3 Spaced COA)',
                    border: OutlineInputBorder(),
                  ),
                  items: entityOptions
                      .map((e) => DropdownMenuItem<String>(value: e, child: Text(e, overflow: TextOverflow.ellipsis)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedEntity = v);
                  },
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: selectedTaxCat,
                  decoration: const InputDecoration(labelText: 'Taxpayer Category', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem<String>(value: 'Category A', child: Text('Category A (30% Profit Tax)')),
                    DropdownMenuItem<String>(value: 'Category B', child: Text('Category B (2% - 9% Turnover Tax)')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedTaxCat = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: addrCtrl,
                  decoration: const InputDecoration(labelText: 'City / Sub-City / Woreda', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: phoneCtrl,
                  decoration: const InputDecoration(labelText: 'Official Phone Number', border: OutlineInputBorder()),
                ),
              ],
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('Please enter Legal Company / Organization Name first.')),
                  );
                  return;
                }
                try {
                  final payload = {
                    'name': nameCtrl.text.trim(),
                    'tin': tinCtrl.text.trim(),
                    'vat_number': vatCtrl.text.trim(),
                    'entity_type': selectedEntity,
                    'tax_category': selectedTaxCat,
                    'address': addrCtrl.text.trim(),
                    'phone': phoneCtrl.text.trim(),
                    'fiscal_year': 'Hamle 1 - Sene 30',
                  };
                  if (isNewCompany) {
                    await dbHelper.addNewCompanyProfile(payload);
                  } else {
                    await dbHelper.saveCompanyProfile(payload);
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                  await _refreshDashboard();
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Company Saved & Full +3 Spaced Chart of Accounts Loaded for $selectedEntity!'),
                    ),
                  );
                } catch (e) {
                  if (!ctx.mounted) return;
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text('Error saving company: $e'), backgroundColor: Colors.red.shade800),
                  );
                }
              },
              child: const Text('Save Company'),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // DATABASE BACKUP & RESTORE
  // ===========================================================================
  Future<void> _backupDatabase() async {
    try {
      final db = await dbHelper.database;
      final dbPath = db.path;
      final backupPath = '${dbPath}_backup_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.db';
      await File(dbPath).copy(backupPath);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Database backed up to: $backupPath')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Backup failed: $e')));
    }
  }

  Future<void> _restoreDatabase() async {
    final pathCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore Database (.db)'),
        content: TextField(
          controller: pathCtrl,
          decoration: const InputDecoration(
            labelText: 'Enter Full Backup File Path (.db)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final src = File(pathCtrl.text.trim());
              if (!await src.exists()) return;
              final db = await dbHelper.database;
              final destPath = db.path;
              await db.close();
              await src.copy(destPath);
              if (ctx.mounted) Navigator.pop(ctx);
              _refreshDashboard();
            },
            child: const Text('Restore'),
          ),
        ],
      ),
    );
  }
}

