import 'package:flutter/material.dart';

import 'sales_screen.dart';
import 'purchases_screen.dart';
import 'maintain_screen.dart';
import 'payroll_screen.dart';
import 'accounting_tasks_screen.dart';
import 'reports_screen.dart';
import 'report_center_screen.dart';
import 'activation_screen.dart';
import 'database_helper.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AccountingApplication());
}

class AccountingApplication extends StatelessWidget {
  const AccountingApplication({super.key});

  static const Color primary = Color(0xFF17365D);
  static const Color accent = Color(0xFF087E6B);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'AF Training',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primary,
          primary: primary,
          secondary: accent,
        ),
        scaffoldBackgroundColor:
            const Color(0xFFF3F5F8),
        appBarTheme: const AppBarTheme(
          backgroundColor: primary,
          foregroundColor: Colors.white,
        ),
      ),
      home: const StartupGateScreen(),
    );
  }
}

// ==========================================
// STARTUP ACTIVATION GATE
// ==========================================

class StartupGateScreen extends StatefulWidget {
  const StartupGateScreen({super.key});

  @override
  State<StartupGateScreen> createState() =>
      _StartupGateScreenState();
}

class _StartupGateScreenState
    extends State<StartupGateScreen> {

  final DatabaseHelper dbHelper =
      DatabaseHelper.instance;

  bool? activated;

  @override
  void initState() {
    super.initState();
    checkActivation();
  }

  Future<void> checkActivation() async {
    try {
      final result = await dbHelper.isActivated();

      if (!mounted) return;

      setState(() {
        activated = result;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        activated = false;
      });
    }
  }

  void onActivationCompleted() {
    if (!mounted) return;

    setState(() {
      activated = true;
    });
  }

  @override
  Widget build(BuildContext context) {

    if (activated == null) {
      return const Scaffold(
        backgroundColor: Color(0xFFF3F5F8),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 18),
              Text(
                'Checking AF Training License...',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (activated == true) {
      return const MainDashboardScreen();
    }

    return ActivationScreen(
      onActivated: onActivationCompleted,
    );
  }
}

// ==========================================
// DASHBOARD MENU MODEL
// ==========================================

class _MenuItem {
  final String title;
  final IconData icon;

  const _MenuItem(this.title, this.icon);
}

// ==========================================
// MAIN DASHBOARD
// ==========================================

class MainDashboardScreen extends StatefulWidget {
  const MainDashboardScreen({super.key});

  @override
  State<MainDashboardScreen> createState() =>
      _MainDashboardScreenState();
}

class _MainDashboardScreenState
    extends State<MainDashboardScreen> {

  int selectedIndex = 0;

  static const Color primary = Color(0xFF17365D);
  static const Color accent = Color(0xFF087E6B);

  final List<_MenuItem> menuItems = const [
    _MenuItem('Dashboard', Icons.dashboard),
    _MenuItem('Sales Management', Icons.point_of_sale),
    _MenuItem('Purchases Management', Icons.shopping_cart),
    _MenuItem('Maintain', Icons.settings),
    _MenuItem('Payroll Management', Icons.people),
    _MenuItem('Accounting Tasks', Icons.calculate),
    _MenuItem('Financial Reports', Icons.assessment),
    _MenuItem('VAT & Tax Reports', Icons.receipt_long),
    _MenuItem('Audit Reports', Icons.fact_check),
    _MenuItem('Report Center', Icons.analytics),
  ];
    void _selectPage(int index) {
    if (index < 0 || index >= menuItems.length) return;

    setState(() {
      selectedIndex = index;
    });

    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    }
  }

  Widget _buildSidebar() {
    return Container(
      width: 255,
      color: primary,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 28,
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.account_balance,
                  color: Colors.white,
                  size: 42,
                ),
                SizedBox(height: 12),
                Text(
                  'AF TRAINING',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Accounting & Tax System',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: Colors.white24),
          Expanded(
            child: ListView.builder(
              itemCount: menuItems.length,
              itemBuilder: (context, index) {
                final item = menuItems[index];
                final selected = selectedIndex == index;

                return Container(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? accent
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: ListTile(
                    leading: Icon(
                      item.icon,
                      color: Colors.white,
                    ),
                    title: Text(
                      item.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                      ),
                    ),
                    selected: selected,
                    onTap: () => _selectPage(index),
                  ),
                );
              },
            ),
          ),
          const Divider(color: Colors.white24),
          const Padding(
            padding: EdgeInsets.all(14),
            child: Text(
              'AF Training Academy',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    return Container(
      height: 58,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      color: Colors.white,
      child: Row(
        children: [
          Expanded(
            child: Text(
              menuItems[selectedIndex].title,
              style: const TextStyle(
                color: primary,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const Icon(
            Icons.account_circle,
            color: primary,
            size: 28,
          ),
          const SizedBox(width: 8),
          const Text(
            'Administrator',
            style: TextStyle(fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildDashboard() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Welcome to AF Training',
            style: TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.bold,
              color: primary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Accounting, Tax Audit, VAT and Payroll Management',
            style: TextStyle(
              color: Colors.grey,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 22),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _summary(
                'Total Sales',
                'ETB 0.00',
                Icons.trending_up,
                Colors.green,
              ),
              _summary(
                'Total Purchases',
                'ETB 0.00',
                Icons.shopping_cart,
                Colors.blue,
              ),
              _summary(
                'VAT Payable',
                'ETB 0.00',
                Icons.receipt_long,
                Colors.orange,
              ),
              _summary(
                'Net Profit',
                'ETB 0.00',
                Icons.account_balance_wallet,
                Colors.purple,
              ),
            ],
          ),
          const SizedBox(height: 28),
          const Text(
            'Accounting Activities',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount:
                MediaQuery.of(context).size.width > 850
                    ? 3
                    : 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 2.2,
            children: [
              _activity(
                'General Ledger',
                Icons.menu_book,
                5,
              ),
              _activity(
                'Accounts Payable',
                Icons.payments,
                2,
              ),
              _activity(
                'Accounts Receivable',
                Icons.account_balance,
                1,
              ),
              _activity(
                'Financial Statements',
                Icons.assessment,
                6,
              ),
              _activity(
                'VAT Declaration',
                Icons.receipt_long,
                7,
              ),
              _activity(
                'Tax Audit Report',
                Icons.fact_check,
                8,
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Text(
            'Other Modules',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount:
                MediaQuery.of(context).size.width > 850
                    ? 3
                    : 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 2.2,
            children: [
              _activity(
                'Payroll Management',
                Icons.people,
                4,
              ),
              _activity(
                'Accounting Tasks',
                Icons.calculate,
                5,
              ),
              _activity(
                'Report Center',
                Icons.analytics,
                9,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summary(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return SizedBox(
      width: 220,
      child: Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(icon, color: color, size: 30),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      value,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _activity(
    String title,
    IconData icon,
    int index,
  ) {
    return Card(
      elevation: 2,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => _selectPage(index),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(icon, color: accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios,
                size: 12,
              ),
            ],
          ),
        ),
      ),
    );
  }
    Widget _buildWorkspace() {
    Widget page;

    switch (selectedIndex) {
      case 1:
        page = const SalesScreen();
        break;

      case 2:
        page = const PurchasesScreen();
        break;

      case 3:
        page = const MaintainScreen();
        break;

      case 4:
        page = const PayrollScreen();
        break;

      case 5:
        page = const AccountingTasksScreen();
        break;

      case 6:
      case 7:
      case 8:
        page = const ReportsScreen();
        break;

      case 9:
        page = const ReportCenterScreen();
        break;

      default:
        page = const Center(
          child: Text('Module not available'),
        );
    }

    return page;
  }

  Widget _buildStatusBar() {
    return Container(
      height: 28,
      color: primary,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: const Row(
        children: [
          Icon(
            Icons.circle,
            color: Colors.greenAccent,
            size: 8,
          ),
          SizedBox(width: 7),
          Text(
            'System Ready',
            style: TextStyle(
              color: Colors.white,
              fontSize: 10,
            ),
          ),
          Spacer(),
          Text(
            'AF Training Accounting System',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 850;

        return Scaffold(
          appBar: desktop
              ? null
              : AppBar(
                  title: const Text(
                    'AF Training Accounting',
                  ),
                ),
          drawer: desktop
              ? null
              : Drawer(
                  child: SafeArea(
                    child: _buildSidebar(),
                  ),
                ),
          body: Row(
            children: [
              if (desktop) _buildSidebar(),
              Expanded(
                child: Column(
                  children: [
                    if (desktop) _buildTopBar(),
                    Expanded(
                      child: selectedIndex == 0
                          ? _buildDashboard()
                          : _buildWorkspace(),
                    ),
                    _buildStatusBar(),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
