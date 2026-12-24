
import 'package:flutter/material.dart';
import 'database_helper.dart';

/// ET_Tax_VAT_Accounting_System - Accounting Tasks Screen
/// Uses the existing accounts and journal_entries tables.
class AccountingTasksScreen extends StatefulWidget {
  const AccountingTasksScreen({super.key});

  @override
  State<AccountingTasksScreen> createState() =>
      _AccountingTasksScreenState();
}

class _AccountingTasksScreenState
    extends State<AccountingTasksScreen> {
  bool _loading = true;

  List<Map<String, dynamic>> _accounts = [];
  List<Map<String, dynamic>> _recentEntries = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final db = await DatabaseHelper.instance.database;

      final accounts = await db.rawQuery('''
        SELECT
          id,
          COALESCE(account_id, code, CAST(id AS TEXT)) AS account_key,
          COALESCE(NULLIF(account_name, ''), NULLIF(name, ''), '') AS display_name,
          type,
          category,
          balance
        FROM accounts
        ORDER BY COALESCE(account_id, code) ASC
      ''');

      final entries = await db.rawQuery('''
        SELECT
          j.id,
          j.date,
          j.reference,
          j.reference_no,
          j.account_id,
          j.account_code,
          j.description,
          j.debit,
          j.credit,
          j.source_type,
          COALESCE(
            NULLIF(a.account_name, ''),
            NULLIF(a.name, ''),
            ''
          ) AS account_name
        FROM journal_entries j
        LEFT JOIN accounts a
          ON COALESCE(a.account_id, a.code) =
             COALESCE(j.account_id, j.account_code)
        ORDER BY j.date DESC, j.id DESC
        LIMIT 10
      ''');

      if (!mounted) return;

      setState(() {
        _accounts = accounts;
        _recentEntries = entries;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _loading = false);
      _message('Could not load accounting data: $e');
    }
  }

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  String _accountLabel(Map<String, dynamic> account) {
    final code = (account['account_key'] ?? '').toString();
    final name = (account['display_name'] ?? '').toString();

    return '$code - $name';
  }

  Future<void> _newJournalEntry() async {
    if (_accounts.length < 2) {
      _message(
        'At least two accounts are required. Add accounts first.',
      );
      return;
    }

    final formKey = GlobalKey<FormState>();

    final date = TextEditingController(
      text: DateTime.now().toIso8601String().substring(0, 10),
    );

    final reference = TextEditingController();
    final description = TextEditingController();
    final amount = TextEditingController();

    String? debitId =
        _accounts.first['account_key']?.toString();

    String? creditId =
        _accounts[1]['account_key']?.toString();

    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('New General Journal Entry'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: date,
                      decoration: const InputDecoration(
                        labelText: 'Date (YYYY-MM-DD)',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty
                              ? 'Enter date'
                              : null,
                    ),

                    const SizedBox(height: 10),

                    TextFormField(
                      controller: reference,
                      decoration: const InputDecoration(
                        labelText: 'Reference No. (optional)',
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 10),

                    TextFormField(
                      controller: description,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty
                              ? 'Enter description'
                              : null,
                    ),

                    const SizedBox(height: 10),

                    DropdownButtonFormField<String>(
                      value: debitId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Debit Account',
                        border: OutlineInputBorder(),
                      ),
                      items: _accounts.map((a) {
                        final id =
                            a['account_key'].toString();

                        return DropdownMenuItem<String>(
                          value: id,
                          child: Text(
                            _accountLabel(a),
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (v) {
                        setDialogState(() {
                          debitId = v;
                        });
                      },
                    ),

                    const SizedBox(height: 10),

                    DropdownButtonFormField<String>(
                      value: creditId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Credit Account',
                        border: OutlineInputBorder(),
                      ),
                      items: _accounts.map((a) {
                        final id =
                            a['account_key'].toString();

                        return DropdownMenuItem<String>(
                          value: id,
                          child: Text(
                            _accountLabel(a),
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (v) {
                        setDialogState(() {
                          creditId = v;
                        });
                      },
                    ),

                    const SizedBox(height: 10),

                    TextFormField(
                      controller: amount,
                      keyboardType:
                          const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Amount (ETB)',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) {
                        final n = double.tryParse(
                          (v ?? '').trim(),
                        );

                        return n == null || n <= 0
                            ? 'Enter an amount greater than zero'
                            : null;
                      },
                    ),

                    const SizedBox(height: 8),

                    const Text(
                      'Two equal journal lines will be saved: '
                      'one debit and one credit.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          actions: [
            TextButton(
              onPressed: saving
                  ? null
                  : () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),

            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) {
                        return;
                      }

                      if (debitId == creditId) {
                        _message(
                          'Debit and credit accounts must be different.',
                        );
                        return;
                      }

                      final value = double.parse(
                        amount.text.trim(),
                      );

                      final debitAccount = _accounts.firstWhere(
                        (a) =>
                            a['account_key'].toString() == debitId,
                      );

                      final creditAccount = _accounts.firstWhere(
                        (a) =>
                            a['account_key'].toString() == creditId,
                      );

                      setDialogState(() => saving = true);

                      try {
                        await DatabaseHelper.instance.postJournalLine(
                          date: date.text.trim(),
                          referenceNo: reference.text.trim(),
                          accountId: debitId!,
                          accountCode: debitId,
                          description: description.text.trim(),
                          debit: value,
                          sourceType: 'General Journal',
                        );

                        await DatabaseHelper.instance.postJournalLine(
                          date: date.text.trim(),
                          referenceNo: reference.text.trim(),
                          accountId: creditId!,
                          accountCode: creditId,
                          description: description.text.trim(),
                          credit: value,
                          sourceType: 'General Journal',
                        );

                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext);
                        }

                        await _loadData();

                        _message(
                          'Journal entry saved successfully.',
                        );
                      } catch (e) {
                        setDialogState(() => saving = false);

                        _message(
                          'Could not save journal entry: $e',
                        );
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : const Text('Save Entry'),
            ),
          ],
        ),
      ),
    );

    date.dispose();
    reference.dispose();
    description.dispose();
    amount.dispose();
  }
  
  Future<void> _showTrialBalance() async {
    try {
      final db = await DatabaseHelper.instance.database;

      final rows = await db.rawQuery('''
        SELECT
          COALESCE(j.account_id, j.account_code) AS account_id,
          COALESCE(
            MAX(NULLIF(a.account_name, '')),
            MAX(NULLIF(a.name, '')),
            ''
          ) AS account_name,
          SUM(COALESCE(j.debit, 0)) AS total_debit,
          SUM(COALESCE(j.credit, 0)) AS total_credit
        FROM journal_entries j
        LEFT JOIN accounts a
          ON COALESCE(a.account_id, a.code) =
             COALESCE(j.account_id, j.account_code)
        GROUP BY COALESCE(j.account_id, j.account_code)
        ORDER BY account_id
      ''');

      double drTotal = 0;
      double crTotal = 0;

      for (final r in rows) {
        drTotal +=
            (r['total_debit'] as num?)?.toDouble() ?? 0;

        crTotal +=
            (r['total_credit'] as num?)?.toDouble() ?? 0;
      }

      if (!mounted) return;

      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text(
            'Trial Balance – All Posted Entries',
          ),
          content: SizedBox(
            width: 520,
            child: rows.isEmpty
                ? const Text(
                    'No journal entries have been posted yet.',
                  )
                : SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            columns: const [
                              DataColumn(
                                label: Text('Account'),
                              ),
                              DataColumn(
                                label: Text('Debit'),
                                numeric: true,
                              ),
                              DataColumn(
                                label: Text('Credit'),
                                numeric: true,
                              ),
                            ],
                            rows: rows.map((r) {
                              final code =
                                  (r['account_id'] ?? '').toString();

                              final name =
                                  (r['account_name'] ?? '').toString();

                              final dr =
                                  (r['total_debit'] as num?)
                                          ?.toDouble() ??
                                      0;

                              final cr =
                                  (r['total_credit'] as num?)
                                          ?.toDouble() ??
                                      0;

                              return DataRow(
                                cells: [
                                  DataCell(
                                    SizedBox(
                                      width: 150,
                                      child: Text(
                                        '$code $name',
                                        overflow:
                                            TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    Text(dr.toStringAsFixed(2)),
                                  ),
                                  DataCell(
                                    Text(cr.toStringAsFixed(2)),
                                  ),
                                ],
                              );
                            }).toList(),
                          ),
                        ),

                        const Divider(),

                        Text(
                          'TOTAL  |  Debit: '
                          '${drTotal.toStringAsFixed(2)}  |  '
                          'Credit: ${crTotal.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 8),

                        Text(
                          (drTotal - crTotal).abs() <= 0.01
                              ? 'Debit and credit totals are balanced.'
                              : 'Warning: Trial Balance is not balanced.',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color:
                                (drTotal - crTotal).abs() <= 0.01
                                    ? Colors.green
                                    : Colors.red,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (e) {
      _message('Could not prepare Trial Balance: $e');
    }
  }

  void _showChartOfAccounts() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.78,
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Chart of Accounts',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              Expanded(
                child: _accounts.isEmpty
                    ? const Center(
                        child: Text('No accounts found.'),
                      )
                    : ListView.separated(
                        itemCount: _accounts.length,
                        separatorBuilder: (_, __) =>
                            const Divider(height: 1),
                        itemBuilder: (context, i) {
                          final a = _accounts[i];

                          return ListTile(
                            leading: const Icon(
                              Icons.account_balance_wallet_outlined,
                            ),
                            title: Text(_accountLabel(a)),
                            subtitle: Text(
                              '${a['type'] ?? ''} • '
                              '${a['category'] ?? ''}',
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _taskCard(
    IconData icon,
    String title,
    String subtitle,
    VoidCallback action,
  ) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFE4F1EA),
          child: Icon(
            icon,
            color: const Color(0xFF006B3F),
          ),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: action,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Accounting Tasks'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loadData,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : RefreshIndicator(
              onRefresh: _loadData,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    color: const Color(0xFFEAF4EE),
                    child: const Padding(
                      padding: EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Accounting Work Centre',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF006B3F),
                            ),
                          ),
                          SizedBox(height: 6),
                          Text(
                            'Manage journal entries, review accounts, '
                            'and check debit and credit balances.',
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  _taskCard(
                    Icons.post_add,
                    'General Journal Entry',
                    'Record a balanced debit and credit transaction',
                    _newJournalEntry,
                  ),

                  _taskCard(
                    Icons.account_tree_outlined,
                    'Chart of Accounts',
                    '${_accounts.length} accounts available',
                    _showChartOfAccounts,
                  ),

                  _taskCard(
                    Icons.balance,
                    'Trial Balance',
                    'Review debit and credit totals from posted entries',
                    _showTrialBalance,
                  ),

                  const SizedBox(height: 18),

                  const Text(
                    'Recent Journal Entries',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 8),

                  if (_recentEntries.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'No journal entries recorded yet.',
                        ),
                      ),
                    )
                  else
                    ..._recentEntries.map((e) {
                      final dr =
                          (e['debit'] as num?)?.toDouble() ?? 0;

                      final cr =
                          (e['credit'] as num?)?.toDouble() ?? 0;

                      return Card(
                        child: ListTile(
                          title: Text(
                            '${e['account_id'] ?? ''} • '
                            '${e['account_name'] ?? ''}',
                          ),
                          subtitle: Text(
                            '${e['date'] ?? ''}  |  '
                            '${e['description'] ?? ''}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Text(
                            dr > 0
                                ? 'Dr ${dr.toStringAsFixed(2)}'
                                : 'Cr ${cr.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: dr > 0
                                  ? Colors.blueGrey
                                  : Colors.deepOrange,
                            ),
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
    );
  }
}
