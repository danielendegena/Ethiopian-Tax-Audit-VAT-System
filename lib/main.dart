import 'package:flutter/material.dart';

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
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          elevation: 1,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      home: const MainDashboardScreen(),
    );
  }
}

class _MenuItem {
  final String title;
  final IconData icon;

  const _MenuItem(this.title, this.icon);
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

  final List<_MenuItem> menuItems = const [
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

  void _selectPage(int index) {
    setState(() {
      selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool desktop = constraints.maxWidth >= 850;

        return Scaffold(
          appBar: desktop
              ? null
              : AppBar(
                  title: const Text(
                    'ET Tax & VAT Accounting',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
          drawer: desktop ? null : Drawer(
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

  Widget _buildSidebar() {
    return Container(
      width: 245,
      color: const Color(0xFF17365D),
      child: Column(
        children: [
          Container(
            height: 95,
            alignment: Alignment.center,
            padding: const EdgeInsets.all(12),
            child: const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.account_balance,
                    color: Colors.white, size: 30),
                SizedBox(height: 7),
                Text(
                  'ET TAX & VAT SYSTEM',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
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
                    _selectPage(index);
                    if (Scaffold.of(context).isDrawerOpen) {
                      Navigator.pop(context);
                    }
                  },
                );
              },
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'ET Tax & VAT Accounting System',
              style: TextStyle(
                color: Colors.white70,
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
      height: 58,
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          const Text(
            'ET Tax & VAT Accounting System',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: Color(0xFF17365D),
            ),
          ),
          const Spacer(),
          const Icon(Icons.calendar_month, size: 19),
          const SizedBox(width: 8),
          Text(
            'Accounting & Tax Management',
            style: TextStyle(
              color: Colors.grey.shade700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildDashboard() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Company Overview',
            style: TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.bold,
              color: Color(0xFF17365D),
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Financial, Accounting and Tax Management Dashboard',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 22),

          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final count = width >= 1050
                  ? 4
                  : width >= 600
                      ? 2
                      : 1;

              return GridView.count(
                crossAxisCount: count,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: count == 1 ? 3.5 : 2.0,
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
              );
            },
          ),

          const SizedBox(height: 28),

          const Text(
            'Accounting Activities',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
              color: Color(0xFF17365D),
            ),
          ),

          const SizedBox(height: 14),

          LayoutBuilder(
            builder: (context, constraints) {
              final count =
                  constraints.maxWidth > 850 ? 3 : 2;

              return GridView.count(
                crossAxisCount: count,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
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
                    'Bank Reconciliation',
                    Icons.account_balance_wallet,
                    5,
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
                    'VAT Report',
                    Icons.bar_chart,
                    7,
                  ),
                  _activity(
                    'Tax Audit Report',
                    Icons.fact_check,
                    8,
                  ),
                  _activity(
                    'Report Center',
                    Icons.analytics,
                    9,
                  ),
                ],
              );
            },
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
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Row(
          children: [
            Icon(icon, size: 31, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.grey,
                      fontSize: 12,
                    ),
                  ),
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
    );
  }

  Widget _activity(
    String title,
    IconData icon,
    int pageIndex,
  ) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _selectPage(pageIndex),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(
                icon,
                color: const Color(0xFF087E6B),
                size: 26,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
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
    final item = menuItems[selectedIndex];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 850,
          ),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    item.icon,
                    size: 55,
                    color: const Color(0xFF087E6B),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    item.title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF17365D),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'ET Tax & VAT Accounting System',
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'This workspace is ready for integration '
                    'with the existing accounting modules.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    onPressed: () => _selectPage(0),
                    icon: const Icon(Icons.dashboard),
                    label: const Text('Back to Dashboard'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBar() {
    return Container(
      height: 29,
      color: const Color(0xFF17365D),
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
      ),
      child: const Row(
        children: [
          Icon(
            Icons.circle,
            color: Colors.greenAccent,
            size: 9,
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
            'ET Tax & VAT Accounting System',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}

