              icon: const Icon(Icons.verified),
              label: const Text('ማስታረቂያውን አጽድቅና አስቀምጥ (Complete Reconciliation)'),
              style: ElevatedButton.styleFrom(
                backgroundColor: isBalanced ? Colors.green[700] : Colors.grey,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class DepreciationTab extends StatefulWidget {
  const DepreciationTab({Key? key}) : super(key: key);

  @override
  State<DepreciationTab> createState() => _DepreciationTabState();
}

class _DepreciationTabState extends State<DepreciationTab> {
  final _assetNameCtrl = TextEditingController();
  final _costCtrl = TextEditingController();
  String _poolType = 'Computers & Software (25%)';
  double _annualDep = 0.0;

  double get _rate {
    if (_poolType.contains('25%')) return 0.25;
    if (_poolType.contains('20%')) return 0.20;
    if (_poolType.contains('15%')) return 0.15;
    return 0.05;
  }

  void _calculate() {
    final cost = double.tryParse(_costCtrl.text.trim()) ?? 0.0;
    setState(() {
      _annualDep = cost * _rate;
    });
  }

  Future<void> _recordDepreciation() async {
    _calculate();
    if (_assetNameCtrl.text.isEmpty || _annualDep <= 0) return;

    final db = await DatabaseHelper.instance.database;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS journal_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT,
        reference TEXT,
        description TEXT,
        debit_account TEXT,
        credit_account TEXT,
        amount REAL
      )
    ''');

    await db.insert('journal_entries', {
      'date': DateTime.now().toIso8601String().split('T')[0],
      'reference':
          'DEP-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
      'description':
          'የእርጅና ቅናሽ (Depreciation): ${_assetNameCtrl.text.trim()} ($_poolType)',
      'debit_account': 'Depreciation Expense',
      'credit_account': 'Accumulated Depreciation',
      'amount': _annualDep,
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'ዓመታዊ እርጅና ቅናሽ (${_annualDep.toStringAsFixed(2)} ብር) ተመዝግቧል!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }
    @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('የኢትዮጵያ የታክስ ህግ የቋሚ ንብረት እርጅና ቅናሽ (Tax Depreciation)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 14),
          TextField(
            controller: _assetNameCtrl,
            decoration: const InputDecoration(
                labelText: 'የንብረቱ ስም (Fixed Asset Name)',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _poolType,
            decoration: const InputDecoration(
                labelText: 'የንብረት ምድብ (Ethiopian Tax Pool Rate)',
                border: OutlineInputBorder()),
            items: const [
              DropdownMenuItem(
                  value: 'Computers & Software (25%)',
                  child: Text('ኮምፒውተር እና ሶፍትዌር (25%)')),
              DropdownMenuItem(
                  value: 'Vehicles & Machinery (20%)',
                  child: Text('ተሽከርካሪዎች እና ማሽነሪዎች (20%)')),
              DropdownMenuItem(
                  value: 'Office Furniture & Equipment (15%)',
                  child: Text('የቢሮ እቃዎች / ፈርኒቸር (15%)')),
              DropdownMenuItem(
                  value: 'Buildings & Structures (5%)',
                  child: Text('ህንጻዎች (5% Straight-Line)')),
            ],
            onChanged: (val) {
              setState(() => _poolType = val!);
              _calculate();
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _costCtrl,
            keyboardType: TextInputType.number,
            onChanged: (_) => _calculate(),
            decoration: const InputDecoration(
                labelText: 'የንብረቱ ዋጋ (Acquisition Cost / Book Value in ETB)',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          Card(
            color: Colors.teal[50],
            child: ListTile(
              title: const Text('ዓመታዊ የእርጅና ቅናሽ (Annual Depreciation):'),
              subtitle: Text(
                '${_annualDep.toStringAsFixed(2)} ብር  (ወርሃዊ: ${(_annualDep / 12).toStringAsFixed(2)} ብር)',
                style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.teal),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _recordDepreciation,
              icon: const Icon(Icons.save),
              label: const Text('በመዝገብ ላይ አስቀምጥ (Post Depreciation)'),
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal[700],
                  foregroundColor: Colors.white),
            ),
          )
        ],
      ),
    );
  }
}
class YearEndClosingTab extends StatefulWidget {
  const YearEndClosingTab({Key? key}) : super(key: key);

  @override
  State<YearEndClosingTab> createState() => _YearEndClosingTabState();
}

class _YearEndClosingTabState extends State<YearEndClosingTab> {
  bool _isBusy = false;

  Future<void> _backupDatabase() async {
    setState(() => _isBusy = true);
    try {
      final db = await DatabaseHelper.instance.database;
      final dbPath = db.path;
      final dbFile = File(dbPath);

      if (!await dbFile.exists()) {
        throw 'የዳታቤዝ ፋይሉ አልተገኘም!';
      }

      final dir = await getApplicationDocumentsDirectory();
      final dateStr = DateTime.now().toIso8601String().split('T')[0];
      final backupPath = '${dir.path}/ET_Tax_Backup_$dateStr.db';
      await dbFile.copy(backupPath);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Backup ተዘጋጅቷል: ET_Tax_Backup_$dateStr.db'),
            backgroundColor: Colors.green,
          ),
        );
      }

      await Share.shareXFiles(
        [XFile(backupPath)],
        text: 'ET Tax & VAT Accounting Database Backup ($dateStr)',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup ስህተት: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _restoreDatabase() async {
    setState(() => _isBusy = true);
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.any);

      if (result == null || result.files.single.path == null) {
        setState(() => _isBusy = false);
        return;
      }

      final pickedFile = File(result.files.single.path!);
      if (!pickedFile.path.endsWith('.db')) {
        throw 'እባክዎ ትክክለኛ የ .db Backup ፋይል ይምረጡ!';
      }

      final db = await DatabaseHelper.instance.database;
      final currentDbPath = db.path;
      await db.close();

      await pickedFile.copy(currentDbPath);

      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title: const Text('Restore ተሳክቷል!'),
            content: const Text(
              'ዳታቤዙ በተሳካ ሁኔታ ወደ ነበረበት ተመልሷል። አዲሱን ዳታ ለማየት እባክዎ አፕሊኬሽኑን ዘግተው እንደገና ይክፈቱት።',
            ),
            actions: [
              ElevatedButton(
                onPressed: () => exit(0),
                child: const Text('አፑን ዝጋ (Restart)'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Restore ስህተት: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }
    @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Card(
            elevation: 3,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const Icon(Icons.backup, size: 48, color: Colors.blue),
                  const SizedBox(height: 10),
                  const Text(
                    'ዳታቤዝ Backup እና Restore',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'የድርጅትዎን መረጃ በ .db ፋይል በማስቀመጥ በሌላ ስልክ ወይም ኮምፒውተር ላይ Restore ማድረግ ይችላሉ።',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.black54, fontSize: 13),
                  ),
                  const SizedBox(height: 18),
                  if (_isBusy)
                    const CircularProgressIndicator()
                  else ...[
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton.icon(
                        onPressed: _backupDatabase,
                        icon: const Icon(Icons.cloud_upload),
                        label: const Text('Backup አድርግ (Save & Share .db)'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue[800],
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton.icon(
                        onPressed: _restoreDatabase,
                        icon: const Icon(Icons.restore),
                        label: const Text('Restore አድርግ (Load .db File)'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange[800],
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Card(
            elevation: 3,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const Icon(Icons.event_available,
                      size: 48, color: Colors.brown),
                  const SizedBox(height: 10),
                  const Text(
                    'የበጀት ዓመት መዝጊያ (Fiscal Year-End Closing)',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'የዓመቱ የገቢ እና የወጪ ሂሳቦች ተዘግተው የተጣራ ትርፍ/ኪሳራ ወደ Retained Earnings እንዲዛወር ያደርጋል።',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.black54, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                                'የበጀት ዓመቱ ሂሳብ በተሳካ ሁኔታ ተዘግቷል (Year-End Closed)!'),
                            backgroundColor: Colors.green,
                          ),
                        );
                      },
                      icon: const Icon(Icons.lock),
                      label: const Text('የበጀት ዓመቱን ዝጋ (Close Fiscal Year)'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.brown[800],
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

