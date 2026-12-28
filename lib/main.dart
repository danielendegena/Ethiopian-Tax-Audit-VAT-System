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
                    'IFRS • IPSAS • Peachtree Role Security',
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
                      const PopupMenuItem(value: 'users', child: Text('User Security & Passwords (Peachtree Roles)')),
                      const PopupMenuDivider(),
                      const PopupMenuItem(value: 'backup', child: Text('Backup Database (.db)')),
                      const PopupMenuItem(value: 'restore', child: Text('Restore Database (.db)')),
                      const PopupMenuDivider(),
                      const PopupMenuItem(value: 'logout', child: Text('Switch User / Logout')),
                    ], _handleFileMenu),
                    _buildTopMenuButton('Maintain', [
                      const PopupMenuItem(value: 'coa', child: Text('Chart of Accounts (Peachtree Types & +3 IDs)')),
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
  
