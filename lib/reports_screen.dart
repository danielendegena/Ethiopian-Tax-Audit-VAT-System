// ============================================================
// AF TRAINING - ACCOUNTING & TAX REPORTING SYSTEM
// File: lib/report_screen.dart
// PART 1 OF 2
// ============================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'database_helper.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final DatabaseHelper dbHelper = DatabaseHelper.instance;

  DateTime startDate =
      DateTime(DateTime.now().year, 1, 1);

  DateTime endDate = DateTime.now();

  bool loading = false;

  List<Map<String, dynamic>> reportRows = [];

  String selectedReport = '';

  // Replace with the registered company name
  // when the company profile connection is available.
  String companyName = 'Company Name';

  final List<String> reportNames = [
    'General Ledger',
    'Trial Balance',
    'Statement of Financial Position',
    'Comprehensive Income Statement',
    'Cash Flow Statement',
    'Statement of Retained Earnings',
    'Financial Reports Export (PDF/Excel)',
    'VAT Declaration',
    'VAT Audit Report',
    'WHT Audit Report',
    'General Audit Report',
    'Payroll Registration Sheet',
  ];

  final List<IconData> reportIcons = [
    Icons.menu_book,
    Icons.balance,
    Icons.account_balance,
    Icons.trending_up,
    Icons.payments,
    Icons.savings,
    Icons.file_download,
    Icons.receipt_long,
    Icons.fact_check,
    Icons.request_quote,
    Icons.assignment,
    Icons.people,
  ];

  // ------------------------------------------------------------
  // DATE AND AMOUNT HELPERS
  // ------------------------------------------------------------

  String dateText(DateTime date) {
    return '${date.year}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  double amount(dynamic value) {
    return double.tryParse(
          value?.toString() ?? '0',
        ) ??
        0;
  }

  String money(dynamic value) {
    return amount(value).toStringAsFixed(2);
  }

  String accountCode(Map<String, dynamic> row) {
    return (row['account_code'] ??
            row['account_id'] ??
            '')
        .toString();
  }

  String accountName(Map<String, dynamic> row) {
    return (row['account_name'] ??
            row['name'] ??
            accountCode(row))
        .toString();
  }

  String accountType(Map<String, dynamic> row) {
    return (row['type'] ?? row['category'] ?? '')
        .toString()
        .toLowerCase();
  }

  bool containsType(
    Map<String, dynamic> account,
    List<String> words,
  ) {
    final value = accountType(account) +
        ' ' +
        accountName(account).toLowerCase();

    return words.any((word) => value.contains(word));
  }

  // ------------------------------------------------------------
  // CALENDAR DATE PICKERS
  // ------------------------------------------------------------

  Future<void> selectStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: startDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Select Report Start Date',
    );

    if (picked != null && mounted) {
      setState(() {
        startDate = picked;

        if (endDate.isBefore(startDate)) {
          endDate = startDate;
        }
      });
    }
  }

  Future<void> selectEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: endDate.isBefore(startDate)
          ? startDate
          : endDate,
      firstDate: startDate,
      lastDate: DateTime(2100),
      helpText: 'Select Report End Date',
    );

    if (picked != null && mounted) {
      setState(() {
        endDate = picked;
      });
    }
  }

  void selectDailyPeriod() {
    final today = DateTime.now();

    setState(() {
      startDate = DateTime(
        today.year,
        today.month,
        today.day,
      );

      endDate = today;
    });
  }

  void selectMonthlyPeriod() {
    final today = DateTime.now();

    setState(() {
      startDate = DateTime(
        today.year,
        today.month,
        1,
      );

      endDate = DateTime(
        today.year,
        today.month + 1,
        0,
      );
    });
  }

  void selectAnnualPeriod() {
    final today = DateTime.now();

    setState(() {
      startDate = DateTime(today.year, 1, 1);
      endDate = DateTime(today.year, 12, 31);
    });
  }

  // ------------------------------------------------------------
  // OPEN REPORT
  // ------------------------------------------------------------

  Future<void> openReport(String name) async {
    setState(() {
      selectedReport = name;
      loading = true;
      reportRows = [];
    });

    try {
      final db = await dbHelper.database;

      final journals = await db.query(
        'journal_entries',
        where: 'date >= ? AND date <= ?',
        whereArgs: [
          dateText(startDate),
          dateText(endDate),
        ],
        orderBy: 'date ASC, id ASC',
      );

      final accounts = await db.query('accounts');

      final documents = await db.query(
        'source_documents',
        where: 'document_date >= ? AND document_date <= ?',
        whereArgs: [
          dateText(startDate),
          dateText(endDate),
        ],
        orderBy: 'document_date ASC',
      );

      List<Map<String, dynamic>> result = [];

      if (name == 'General Ledger') {
        result = buildGeneralLedger(
          journals,
          accounts,
        );
      } else if (name == 'Trial Balance') {
        result = buildTrialBalance(
          journals,
          accounts,
        );
      } else if (name == 'Statement of Financial Position') {
        result = buildFinancialPosition(
          journals,
          accounts,
        );
      } else if (name == 'Comprehensive Income Statement') {
        result = buildIncomeStatement(
          journals,
          accounts,
        );
      } else if (name == 'Cash Flow Statement') {
        result = buildCashFlow(journals);
      } else if (name == 'Statement of Retained Earnings') {
        result = buildRetainedEarnings(
          journals,
          accounts,
        );
      } else if (name == 'VAT Declaration') {
        result = buildTaxReport(documents, 'vat');
      } else if (name == 'VAT Audit Report') {
        result = buildTaxReport(documents, 'vat');
      } else if (name == 'WHT Audit Report') {
        result = buildTaxReport(documents, 'wht');
      } else if (name == 'General Audit Report') {
        result = buildGeneralAudit(
          journals,
          documents,
        );
      } else if (name == 'Payroll Registration Sheet') {
        result = await buildPayrollReport(db);
      } else if (name == 'Financial Reports Export (PDF/Excel)') {
        result = buildTrialBalance(
          journals,
          accounts,
        );
      }

      if (mounted) {
        setState(() {
          reportRows = result;
          loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          loading = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Report Error: $e'),
          ),
        );
      }
    }
  }

  // ------------------------------------------------------------
  // GENERAL LEDGER
  // ------------------------------------------------------------

  List<Map<String, dynamic>> buildGeneralLedger(
    List<Map<String, dynamic>> journals,
    List<Map<String, dynamic>> accounts,
  ) {
    final names = <String, String>{};

    for (final account in accounts) {
      names[account['code']?.toString() ?? ''] =
          accountName(account);
    }

    double balance = 0;

    return journals.map((row) {
      final debit = amount(row['debit']);
      final credit = amount(row['credit']);

      balance += debit - credit;

      final code = accountCode(row);

      return {
        'Date': row['date'] ?? '',
        'Account Code': code,
        'Account Name': names[code] ?? code,
        'Reference': row['reference_no'] ??
            row['reference'] ??
            '',
        'Description': row['description'] ?? '',
        'Debit': money(debit),
        'Credit': money(credit),
        'Balance': money(balance),
      };
    }).toList();
  }

  // ------------------------------------------------------------
  // TRIAL BALANCE
  // ------------------------------------------------------------

  List<Map<String, dynamic>> buildTrialBalance(
    List<Map<String, dynamic>> journals,
    List<Map<String, dynamic>> accounts,
  ) {
    final totals = <String, Map<String, double>>{};

    for (final row in journals) {
      final code = accountCode(row);

      if (code.isEmpty) continue;

      totals.putIfAbsent(
        code,
        () => {
          'debit': 0,
          'credit': 0,
        },
      );

      totals[code]!['debit'] =
          totals[code]!['debit']! +
              amount(row['debit']);

      totals[code]!['credit'] =
          totals[code]!['credit']! +
              amount(row['credit']);
    }

    return accounts.map((account) {
      final code = (account['code'] ?? '').toString();

      final total = totals[code] ??
          {
            'debit': 0.0,
            'credit': 0.0,
          };

      final debit = total['debit']!;
      final credit = total['credit']!;

      return {
        'Account Code': code,
        'Account Name': accountName(account),
        'Debit': money(
          debit > credit ? debit - credit : 0,
        ),
        'Credit': money(
          credit > debit ? credit - debit : 0,
        ),
      };
    }).where((row) {
      return amount(row['Debit']) != 0 ||
          amount(row['Credit']) != 0;
    }).toList();
  }

  // ------------------------------------------------------------
  // STATEMENT OF FINANCIAL POSITION
  // ------------------------------------------------------------

  List<Map<String, dynamic>> buildFinancialPosition(
    List<Map<String, dynamic>> journals,
    List<Map<String, dynamic>> accounts,
  ) {
    final result = <Map<String, dynamic>>[];

    double assets = 0;
    double liabilities = 0;
    double equity = 0;

    for (final account in accounts) {
      final code = (account['code'] ?? '').toString();

      double debit = 0;
      double credit = 0;

      for (final row in journals) {
        if (accountCode(row) == code) {
          debit += amount(row['debit']);
          credit += amount(row['credit']);
        }
      }

      final name = accountName(account);

      if (containsType(account, ['asset'])) {
        final balance = debit - credit;
        assets += balance;

        result.add({
          'Section': 'ASSETS',
          'Account': name,
          'Balance': money(balance),
        });
      } else if (containsType(account, ['liability'])) {
        final balance = credit - debit;
        liabilities += balance;

        result.add({
          'Section': 'LIABILITIES',
          'Account': name,
          'Balance': money(balance),
        });
      } else if (containsType(account, ['equity', 'capital'])) {
        final balance = credit - debit;
        equity += balance;

        result.add({
          'Section': 'EQUITY',
          'Account': name,
          'Balance': money(balance),
        });
      }
    }

    result.add({
      'Section': 'TOTAL',
      'Account': 'Total Assets',
      'Balance': money(assets),
    });

    result.add({
      'Section': 'TOTAL',
      'Account': 'Total Liabilities',
      'Balance': money(liabilities),
    });

    result.add({
      'Section': 'TOTAL',
      'Account': 'Total Equity',
      'Balance': money(equity),
    });

    result.add({
      'Section': 'TOTAL',
      'Account': 'Liabilities + Equity',
      'Balance': money(liabilities + equity),
    });

    return result;
  }

  // ------------------------------------------------------------
  // COMPREHENSIVE INCOME STATEMENT
  // ------------------------------------------------------------

  List<Map<String, dynamic>> buildIncomeStatement(
    List<Map<String, dynamic>> journals,
    List<Map<String, dynamic>> accounts,
  ) {
    final result = <Map<String, dynamic>>[];

    double revenue = 0;
    double expenses = 0;

    for (final account in accounts) {
      final code = (account['code'] ?? '').toString();

      double debit = 0;
      double credit = 0;

      if (containsType(account, ['revenue', 'income'])) {
        for (final row in journals) {
          if (accountCode(row) == code) {
            debit += amount(row['debit']);
            credit += amount(row['credit']);
          }
        }

        final balance = credit - debit;
        revenue += balance;

        result.add({
          'Section': 'REVENUE',
          'Account': accountName(account),
          'Amount': money(balance),
        });
      }

      if (containsType(account, ['expense', 'cost'])) {
        debit = 0;
        credit = 0;

        for (final row in journals) {
          if (accountCode(row) == code) {
            debit += amount(row['debit']);
            credit += amount(row['credit']);
          }
        }

        final balance = debit - credit;
        expenses += balance;

        result.add({
          'Section': 'EXPENSES',
          'Account': accountName(account),
          'Amount': money(balance),
        });
      }
    }

    result.add({
      'Section': 'TOTAL',
      'Account': 'Total Revenue',
      'Amount': money(revenue),
    });

    result.add({
      'Section': 'TOTAL',
      'Account': 'Total Expenses',
      'Amount': money(expenses),
    });

    result.add({
      'Section': 'TOTAL',
      'Account': 'Net Profit / Loss',
      'Amount': money(revenue - expenses),
    });

    return result;
  }

  // ------------------------------------------------------------
  // STATEMENT OF RETAINED EARNINGS
  // ------------------------------------------------------------

  List<Map<String, dynamic>> buildRetainedEarnings(
    List<Map<String, dynamic>> journals,
    List<Map<String, dynamic>> accounts,
  ) {
    double profit = 0;
    double retained = 0;

    for (final account in accounts) {
      final code = (account['code'] ?? '').toString();

      double debit = 0;
      double credit = 0;

      for (final row in journals) {
        if (accountCode(row) == code) {
          debit += amount(row['debit']);
          credit += amount(row['credit']);
        }
      }

      if (containsType(account, ['revenue', 'income'])) {
        profit += credit - debit;
      }

      if (containsType(account, ['expense', 'cost'])) {
        profit -= debit - credit;
      }

      if (containsType(account, ['retained earnings'])) {
        retained += credit - debit;
      }
    }

    return [
      {
        'Description': 'Opening Retained Earnings',
        'Amount': '0.00',
      },
      {
        'Description': 'Current Period Net Profit / Loss',
        'Amount': money(profit),
      },
      {
        'Description': 'Existing Retained Earnings Balance',
        'Amount': money(retained),
      },
      {
        'Description': 'Closing Retained Earnings',
        'Amount': money(retained + profit),
      },
    ];
  }

  // ============================================================
  // END OF PART 1
  // PART 2 CONTINUES BELOW THIS LINE
  // ============================================================
    // ============================================================
  // CASH FLOW STATEMENT
  // ============================================================

  List<Map<String, dynamic>> buildCashFlow(
    List<Map<String, dynamic>> journals,
  ) {
    double cashIn = 0;
    double cashOut = 0;

    for (final row in journals) {
      final description =
          (row['description'] ?? '').toString().toLowerCase();

      final code = accountCode(row);

      if (code.startsWith('1') ||
          description.contains('cash') ||
          description.contains('bank')) {
        cashIn += amount(row['debit']);
        cashOut += amount(row['credit']);
      }
    }

    return [
      {
        'Description': 'Cash Inflows',
        'Amount': money(cashIn),
      },
      {
        'Description': 'Cash Outflows',
        'Amount': money(cashOut),
      },
      {
        'Description': 'Net Cash Movement',
        'Amount': money(cashIn - cashOut),
      },
    ];
  }

  // ============================================================
  // VAT AND WHT REPORT
  // ============================================================

  List<Map<String, dynamic>> buildTaxReport(
    List<Map<String, dynamic>> documents,
    String type,
  ) {
    final result = <Map<String, dynamic>>[];

    for (final doc in documents) {
      final source =
          (doc['source_type'] ?? '').toString().toLowerCase();

      final description =
          (doc['description'] ?? '').toString().toLowerCase();

      final matches = type == 'vat'
          ? source.contains('sale') ||
              source.contains('purchase') ||
              source.contains('vat') ||
              description.contains('vat')
          : source.contains('wht') ||
              source.contains('withholding') ||
              description.contains('withholding');

      if (!matches) continue;

      result.add({
        'Date': doc['document_date'] ?? '',
        'Reference': doc['reference_no'] ?? '',
        'Party': doc['party_name'] ?? '',
        'Description': doc['description'] ?? '',
        'Taxable Amount': money(doc['total_amount']),
        'VAT Amount': money(doc['vat_amount']),
        'Status': doc['status'] ?? '',
      });
    }

    return result;
  }

  // ============================================================
  // GENERAL AUDIT REPORT
  // ============================================================

  List<Map<String, dynamic>> buildGeneralAudit(
    List<Map<String, dynamic>> journals,
    List<Map<String, dynamic>> documents,
  ) {
    double totalDebit = 0;
    double totalCredit = 0;

    for (final row in journals) {
      totalDebit += amount(row['debit']);
      totalCredit += amount(row['credit']);
    }

    return [
      {
        'Audit Item': 'Journal Entry Count',
        'Result': journals.length.toString(),
      },
      {
        'Audit Item': 'Source Document Count',
        'Result': documents.length.toString(),
      },
      {
        'Audit Item': 'Total Debit',
        'Result': money(totalDebit),
      },
      {
        'Audit Item': 'Total Credit',
        'Result': money(totalCredit),
      },
      {
        'Audit Item': 'Difference',
        'Result': money(totalDebit - totalCredit),
      },
      {
        'Audit Item': 'Audit Status',
        'Result': (totalDebit - totalCredit).abs() < 0.01
            ? 'Balanced'
            : 'Review Required',
      },
    ];
  }

  // ============================================================
  // PAYROLL REGISTRATION SHEET
  // ============================================================

  Future<List<Map<String, dynamic>>> buildPayrollReport(
    dynamic db,
  ) async {
    final employees = await db.query(
      'parties',
      where: 'LOWER(type) LIKE ?',
      whereArgs: ['%employee%'],
      orderBy: 'name ASC',
    );

    return employees.map<Map<String, dynamic>>((employee) {
      return {
        'Employee Name': employee['name'] ?? '',
        'TIN': employee['tin'] ?? '',
        'Phone': employee['phone'] ?? '',
        'Address': employee['address'] ?? '',
      };
    }).toList();
  }

  // ============================================================
  // EXCEL COMPATIBLE CSV EXPORT
  // ============================================================

  Future<void> exportExcelCompatibleCSV() async {
    if (reportRows.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No report data to export.'),
        ),
      );
      return;
    }

    final columns = reportRows.first.keys.toList();

    String escapeCSV(dynamic value) {
      final text = value?.toString() ?? '';
      return '"${text.replaceAll('"', '""')}"';
    }

    final lines = <String>[
      columns.map(escapeCSV).join(','),
      ...reportRows.map(
        (row) => columns.map(
          (key) => escapeCSV(row[key]),
        ).join(','),
      ),
    ];

    final csv = lines.join('\n');

    await Clipboard.setData(
      ClipboardData(text: csv),
    );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'CSV copied! Paste into Excel or Google Sheets.',
          ),
        ),
      );
    }
  }

  // ============================================================
  // REPORT HEADER
  // ============================================================

  Widget buildReportHeader() {
    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              companyName.toUpperCase(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              selectedReport.toUpperCase(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              '${dateText(startDate)}  TO  ${dateText(endDate)}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),

            const SizedBox(height: 4),

            Text(
              'Month: ${startDate.month} / Year: ${startDate.year}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade700,
              ),
            ),

            const Divider(),

            const Text(
              'AF Training Accounting & Tax Reporting System',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // REPORT PERIOD SELECTOR
  // ============================================================

  Widget buildDateSelector() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            const Text(
              'REPORT PERIOD',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),

            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: selectStartDate,
                    icon: const Icon(Icons.calendar_month),
                    label: Text(
                      'From\n${dateText(startDate)}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),

                const SizedBox(width: 8),

                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: selectEndDate,
                    icon: const Icon(Icons.calendar_month),
                    label: Text(
                      'To\n${dateText(endDate)}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: selectDailyPeriod,
                  child: const Text('Daily'),
                ),

                OutlinedButton(
                  onPressed: selectMonthlyPeriod,
                  child: const Text('Monthly'),
                ),

                OutlinedButton(
                  onPressed: selectAnnualPeriod,
                  child: const Text('Annual'),
                ),
              ],
            ),

            const SizedBox(height: 8),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  if (selectedReport.isNotEmpty) {
                    openReport(selectedReport);
                  }
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Update Report'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // REPORT MENU
  // ============================================================

  Widget buildReportMenu() {
    return ListView.builder(
      itemCount: reportNames.length,
      itemBuilder: (context, index) {
        return Card(
          margin: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 5,
          ),
          child: ListTile(
            leading: Icon(
              reportIcons[index],
              color: Colors.blue,
              size: 28,
            ),
            title: Text(
              reportNames[index],
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
            trailing: const Icon(
              Icons.arrow_forward_ios,
              size: 16,
            ),
            onTap: () => openReport(reportNames[index]),
          ),
        );
      },
    );
  }

  // ============================================================
  // REPORT DETAILS
  // ============================================================

  Widget buildReportDetails() {
    if (loading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (reportRows.isEmpty) {
      return const Center(
        child: Text(
          'No records found for this report.',
          style: TextStyle(fontSize: 15),
        ),
      );
    }

    final columns = reportRows.first.keys.toList();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SingleChildScrollView(
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(
            Colors.blue.shade100,
          ),
          columns: columns.map((column) {
            return DataColumn(
              label: Text(
                column,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
            );
          }).toList(),
          rows: reportRows.map((row) {
            return DataRow(
              cells: columns.map((column) {
                return DataCell(
                  Text(
                    row[column]?.toString() ?? '',
                  ),
                );
              }).toList(),
            );
          }).toList(),
        ),
      ),
    );
  }

  // ============================================================
  // MAIN SCREEN
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final showingReport = selectedReport.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          showingReport
              ? selectedReport
              : 'AF Training Reports',
        ),
        backgroundColor: Colors.blue.shade900,
        foregroundColor: Colors.white,
        actions: [
          if (showingReport)
            IconButton(
              icon: const Icon(Icons.file_download),
              tooltip: 'Export Excel-compatible CSV',
              onPressed: exportExcelCompatibleCSV,
            ),
        ],
      ),

      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: buildDateSelector(),
          ),

          if (showingReport) ...[
            buildReportHeader(),

            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
              ),
              child: Row(
                children: [
                  const Spacer(),

                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        selectedReport = '';
                        reportRows = [];
                      });
                    },
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Reports'),
                  ),
                ],
              ),
            ),
          ],

          Expanded(
            child: showingReport
                ? buildReportDetails()
                : buildReportMenu(),
          ),
        ],
      ),
    );
  }
}
