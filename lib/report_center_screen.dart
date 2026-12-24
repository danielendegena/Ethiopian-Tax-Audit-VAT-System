
import 'package:flutter/material.dart';
import 'reports_screen.dart';

class ReportCenterScreen extends StatelessWidget {
  const ReportCenterScreen({super.key});

  static const Color primaryColor = Color(0xFF174A83);

  static const List<Map<String, dynamic>> reports = [
    {
      'title': 'General Ledger',
      'subtitle': 'Detailed account transactions',
      'icon': Icons.menu_book,
    },
    {
      'title': 'Trial Balance',
      'subtitle': 'Debit and credit balances',
      'icon': Icons.balance,
    },
    {
      'title': 'Statement of Financial Position',
      'subtitle': 'Assets, liabilities and equity',
      'icon': Icons.account_balance,
    },
    {
      'title': 'Comprehensive Income Statement',
      'subtitle': 'Income and expenses',
      'icon': Icons.trending_up,
    },
    {
      'title': 'Cash Flow Statement',
      'subtitle': 'Operating, investing and financing',
      'icon': Icons.waterfall_chart,
    },
    {
      'title': 'Statement of Retained Earnings',
      'subtitle': 'Changes in retained earnings',
      'icon': Icons.savings,
    },
    {
      'title': 'VAT Report',
      'subtitle': 'Output VAT and input VAT',
      'icon': Icons.receipt_long,
    },
    {
      'title': 'VAT Declaration',
      'subtitle': 'Monthly VAT declaration',
      'icon': Icons.description,
    },
    {
      'title': 'Payroll Report',
      'subtitle': 'Employee payroll summary',
      'icon': Icons.people,
    },
    {
      'title': 'Tax Audit Report',
      'subtitle': 'Tax audit findings and analysis',
      'icon': Icons.fact_check,
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F5F9),
      appBar: AppBar(
        title: const Text(
          'Report Center',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        elevation: 2,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: primaryColor,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.analytics,
                    color: Colors.white,
                    size: 38,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'AF TRAINING',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Financial Reports & Tax Reporting Center',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),

            const Text(
              'Financial & Tax Reports',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 14),

            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: reports.length,
              gridDelegate:
                  const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.15,
              ),
              itemBuilder: (context, index) {
                final report = reports[index];

                return _buildReportCard(
                  context,
                  report,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildReportCard(
    BuildContext context,
    Map<String, dynamic> report,
  ) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ReportsScreen( (s
              reportTitle: report['title'] as String,
            ),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Colors.grey.shade200,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 5,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              report['icon'] as IconData,
              size: 34,
              color: primaryColor,
            ),
            const SizedBox(height: 10),
            Text(
              report['title'] as String,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              report['subtitle'] as String,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
