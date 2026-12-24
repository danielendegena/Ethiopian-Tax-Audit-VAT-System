
import 'package:flutter/material.dart';

// Keep your existing screen imports here.
// Example:
// import 'sales_screen.dart';
// import 'purchases_screen.dart';
// import 'maintain_screen.dart';
// import 'payroll_screen.dart';
// import 'accounting_tasks_screen.dart';
// import 'reports_screen.dart';
// import 'report_center_screen.dart';
// import 'database_helper.dart';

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
      title: 'ET_Tax_VAT_Accounting_System',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primary,
          primary: primary,
          secondary: accent,
        ),
        scaffoldBackgroundColor: const Color(0xFFF3F5F8),
        appBarTheme: const AppBarTheme(
          backgroundColor: primary,
          foregroundColor: Colors.white,
        ),
      ),
      home: const MainDashboardScreen(),
    );
  }
}

class MainDashboardScreen extends StatefulWidget {
  const MainDashboardScreen({super.key});

  @override
  State<MainDashboardScreen> createState() =>
      _MainDashboardScreenState();
}

class _MainDashboardScreenState
    extends State<MainDashboardScreen> {
  int selectedIndex = 0;

  final List<_MenuItem> menuItems = [
    _MenuItem('Dashboard', Icons.dashboard),
    _MenuItem('Sales & Receivables', Icons.point_of_sale),
    _MenuItem('Purchases & Payables', Icons.shopping_cart),
    _MenuItem('Maintain & Master Data', Icons.account_tree),
    _MenuItem('Payroll & Pension', Icons.people),
    _MenuItem('Accounting Tasks', Icons.menu_book),
    _MenuItem('Financial Reports', Icons.assessment),
    _MenuItem('Tax Reports', Icons.receipt_long),
    _MenuItem('Tax Audit Reports', Icons.fact_check),
    _MenuItem('Report Center', Icons.analytics),
    _MenuItem('Company Settings', Icons.settings),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          _buildSidebar(),
          Expanded(
            child: Column(
              children: [
                _buildTopBar(),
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
  }

  Widget _buildSidebar() {
    return Container(
      width: 245,
      color: const Color(0xFF17365D),
      child: Column(
        children: [
          const SizedBox(height: 22),
          const Icon(
            Icons.account_balance,
            size: 42,
            color: Colors.white,
          ),
          const SizedBox(height: 10),
          const Text(
            'ET ACCOUNTING',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const Text(
            'Accounting & Tax Management',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 10,
            ),
          ),
          const Divider(color: Colors.white24, height: 32),
          Expanded(
            child: ListView.builder(
              itemCount: menuItems.length,
              itemBuilder: (context, index) {
                final item = menuItems[index];
                final selected = selectedIndex == index;

                return ListTile(
                  selected: selected,
                  selectedTileColor: const Color(0xFF087E6B),
                  leading: Icon(
                    item.icon,
                    color: Colors.white,
                    size: 21,
                  ),
                  title: Text(
                    item.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                    ),
                  ),
                  onTap: () {
                    setState(() => selectedIndex = index);
                  },
                );
              },
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'ET Tax & VAT System',
              style: TextStyle(
                color: Colors.white60,
                fontSize: 10,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    return Container(
      height: 65,
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: Text(
              menuItems[selectedIndex].title,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: Color(0xFF17365D),
              ),
            ),
          ),
          const Icon(Icons.business, color: Color(0xFF17365D)),
          const SizedBox(width: 8),
          const Text('Company Workspace'),
          const SizedBox(width: 20),
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.notifications_none),
          ),
          const CircleAvatar(
            radius: 17,
            child: Icon(Icons.person, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _buildDashboard() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Company Overview',
            style: TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Financial and Tax Management Dashboard',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 22),
          Wrap(
            spacing: 14,
            runSpacing: 14,
            children: [
              _summary('Total Sales', 'ETB 0.00',
                  Icons.trending_up, Colors.green),
              _summary('Total Purchases', 'ETB 0.00',
                  Icons.shopping_cart, Colors.blue),
              _summary('VAT Payable', 'ETB 0.00',
                  Icons.receipt, Colors.orange),
              _summary('Net Profit', 'ETB 0.00',
                  Icons.account_balance_wallet, Colors.purple),
            ],
          ),
          const SizedBox(height: 28),
          const Text(
            'Accounting Activities',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount:
                MediaQuery.of(context).size.width > 1100 ? 3 : 2,
            childAspectRatio: 2.3,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            children: [
              _activity('General Ledger', Icons.menu_book),
              _activity('Accounts Payable', Icons.payments),
              _activity('Accounts Receivable', Icons.account_balance),
              _activity('Bank Reconciliation', Icons.account_balance_wallet),
              _activity('Financial Statements', Icons.assessment),
              _activity('VAT Declaration', Icons.receipt_long),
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
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Icon(icon, size: 32, color: color),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(color: Colors.grey)),
                    const SizedBox(height: 6),
                    Text(
                      value,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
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

  Widget _activity(String title, IconData icon) {
    return Card(
      child: InkWell(
        onTap: () {},
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(icon, color: const Color(0xFF087E6B), size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
              const Icon(Icons.arrow_forward_ios, size: 13),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWorkspace() {
    return Center(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.construction,
                size: 45,
                color: Color(0xFF087E6B),
              ),
              const SizedBox(height: 14),
              Text(
                menuItems[selectedIndex].title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Workspace integration is the next step.',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBar() {
    return Container(
      height: 28,
      color: const Color(0xFF17365D),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: const Row(
        children: [
          Text(
            'System Ready',
            style: TextStyle(color: Colors.white, fontSize: 10),
          ),
          Spacer(),
          Text(
            'ET Accounting System',
            style: TextStyle(color: Colors.white70, fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class _MenuItem {
  final String title;
  final IconData icon;

  _MenuItem(this.title, this.icon);
}
