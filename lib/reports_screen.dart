import 'package:flutter/material.dart';
import 'database_helper.dart';

/// Additive reporting workspace. Existing ReportsScreen remains available.
/// The screen provides common reporting-period selection and a journal-data
/// preview; report-specific financial statement calculations/export are wired
/// in subsequent report modules.
class ReportCenterScreen extends StatefulWidget {
  const ReportCenterScreen({super.key});

  @override
  State<ReportCenterScreen> createState() => _ReportCenterScreenState();
}

class _ReportCenterScreenState extends State<ReportCenterScreen> {
  static const _green = Color(0xFF006B3F);
  static const _reports = <String>[
    'General Ledger',
    'Trial Balance',
    'Statement of Financial Position',
    'Comprehensive Income Statement',
    'Cash Flow Statement',
    'Statement of Retained Earnings',
    'VAT Declaration Report',
    'VAT Audit Report',
    'WHT Audit Report',
    'General Audit Report',
    'Bank Reconciliation Report',
    'Payroll Registration Sheet',
  ];

  String _report = _reports.first;
  String _period = 'Monthly';
  DateTime _start = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _end = DateTime.now();
  bool _loading = false;
  List<Map<String, dynamic>> _rows = [];
  String? _error;

  String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _pickDate(bool isStart) async {
    final initial = isStart ? _start : _end;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1990),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _start = picked;
      } else {
        _end = picked;
      }
      _period = 'Custom';
    });
  }

  void _applyPeriod(String value) {
    final now = DateTime.now();
    setState(() {
      _period = value;
      switch (value) {
        case 'Monthly':
          _start = DateTime(now.year, now.month, 1);
          _end = DateTime(now.year, now.month + 1, 0);
          break;
        case 'Quarterly':
          final quarterStartMonth = ((now.month - 1) ~/ 3) * 3 + 1;
          _start = DateTime(now.year, quarterStartMonth, 1);
          _end = DateTime(now.year, quarterStartMonth + 3, 0);
          break;
        case 'Annual':
          _start = DateTime(now.year, 1, 1);
          _end = DateTime(now.year, 12, 31);
          break;
        case 'Multi-Year':
          _start = DateTime(now.year - 4, 1, 1);
          _end = DateTime(now.year, 12, 31);
          break;
        case 'Custom':
          break;
      }
    });
  }

  Future<void> _generatePreview() async {
    if (_start.isAfter(_end)) {
      setState(() => _error = 'Start date must be on or before end date.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _rows = [];
    });
    try {
      final rows = await DatabaseHelper.instance.getJournalReportRows(
        startDate: _date(_start),
        endDate: _date(_end),
      );
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Unable to load report data: $e';
        _loading = false;
      });
    }
  }

  double get _debit => _rows.fold<double>(
      0, (sum, row) => sum + ((row['debit'] as num?)?.toDouble() ?? 0));
  double get _credit => _rows.fold<double>(
      0, (sum, row) => sum + ((row['credit'] as num?)?.toDouble() ?? 0));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Advanced Report Center')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Report Selection',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _report,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Select Report', border: OutlineInputBorder()),
                    items: _reports.map((r) => DropdownMenuItem(
                      value: r, child: Text(r, overflow: TextOverflow.ellipsis))).toList(),
                    onChanged: (v) => setState(() => _report = v ?? _report),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _period,
                    decoration: const InputDecoration(
                      labelText: 'Reporting Period', border: OutlineInputBorder()),
                    items: const ['Monthly', 'Quarterly', 'Annual', 'Multi-Year', 'Custom']
                        .map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                    onChanged: (v) { if (v != null) _applyPeriod(v); },
                  ),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: OutlinedButton.icon(
                      onPressed: () => _pickDate(true),
                      icon: const Icon(Icons.calendar_today),
                      label: Text('From\n${_date(_start)}', textAlign: TextAlign.center),
                    )),
                    const SizedBox(width: 8),
                    Expanded(child: OutlinedButton.icon(
                      onPressed: () => _pickDate(false),
                      icon: const Icon(Icons.event),
                      label: Text('To\n${_date(_end)}', textAlign: TextAlign.center),
                    )),
                  ]),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: _green),
                    onPressed: _loading ? null : _generatePreview,
                    icon: const Icon(Icons.analytics_outlined),
                    label: const Text('Load Report Data'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (_error != null)
            Card(color: Colors.red.shade50,
              child: Padding(padding: const EdgeInsets.all(12), child: Text(_error!))),
          if (_loading) const Center(child: Padding(
            padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
          if (!_loading && _rows.isNotEmpty) ...[
            Card(child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_report, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                Text('${_date(_start)} to ${_date(_end)} 鈥� ${_rows.length} journal lines'),
                const Divider(),
                _totalRow('Total Debit', _debit),
                _totalRow('Total Credit', _credit),
                _totalRow('Difference', _debit - _credit,
                    emphasize: true),
              ]),
            )),
            const Text('Journal Data Preview',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ..._rows.map((row) => Card(
              child: ListTile(
                title: Text('${row['account_code'] ?? row['account_id'] ?? ''}  ${row['account_name'] ?? ''}'),
                subtitle: Text('${row['date'] ?? ''} 鈥� ${row['reference_no'] ?? row['reference'] ?? ''}\n${row['description'] ?? ''}'),
                isThreeLine: true,
                trailing: Text('Dr ${((row['debit'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)}\nCr ${((row['credit'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)}',
                    textAlign: TextAlign.end),
              ),
            )),
          ] else if (!_loading && _error == null) ...[
            const Card(child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Choose a report and period, then select Load Report Data. The preview currently reads posted General Ledger journal entries.'),
            )),
          ],
          const SizedBox(height: 8),
          const Text(
            'Note: This workspace is an additive reporting entry point. Report-specific IFRS calculations, VAT/WHT audit schedules, payroll outputs, and PDF/Excel export must be connected to their source modules before being treated as finalized reports.',
            style: TextStyle(fontSize: 12, color: Colors.black54),
          ),
        ],
      ),
    );
  }

  Widget _totalRow(String label, double value, {bool emphasize = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: TextStyle(fontWeight: emphasize ? FontWeight.bold : FontWeight.normal)),
      Text('ETB ${value.toStringAsFixed(2)}',
          style: TextStyle(fontWeight: emphasize ? FontWeight.bold : FontWeight.normal)),
    ]),
  );
}
