import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'database_helper.dart';

class ActivationScreen extends StatefulWidget {
  final Widget nextScreen;
  const ActivationScreen({Key? key, required this.nextScreen}) : super(key: key);

  @override
  State<ActivationScreen> createState() => _ActivationScreenState();
}

class _ActivationScreenState extends State<ActivationScreen> {
  final TextEditingController _keyController = TextEditingController();
  int _requestCode = 0;
  String _errorMessage = '';
  bool _isLoading = true;

  // ሚስጥራዊ ቀመር: (RequestCode * 7) + 202612
  int _calculateExpectedKey(int reqCode) {
    return (reqCode * 7) + 202612;
  }

  @override
  void initState() {
    super.initState();
    _checkActivationStatus();
  }

  Future<void> _checkActivationStatus() async {
    final db = await DatabaseHelper.instance.database;

    await db.execute('''
      CREATE TABLE IF NOT EXISTS license_info (
        id INTEGER PRIMARY KEY,
        request_code INTEGER,
        is_activated INTEGER
      )
    ''');

    final List<Map<String, dynamic>> maps =
        await db.query('license_info', where: 'id = 1');

    if (maps.isNotEmpty) {
      if (maps.first['is_activated'] == 1) {
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => widget.nextScreen),
          );
        }
        return;
      } else {
        _requestCode = maps.first['request_code'];
      }
    } else {
      final random = Random();
      _requestCode = 10000000 + random.nextInt(89999999);
      await db.insert('license_info', {
        'id': 1,
        'request_code': _requestCode,
        'is_activated': 0,
      });
    }

    setState(() {
      _isLoading = false;
    });
  }

  Future<void> _verifyAndActivate() async {
    final input = _keyController.text.trim();
    if (input.isEmpty) {
      setState(() => _errorMessage = 'እባክዎ የማስጀመሪያ ቁልፉን (Activation Key) ያስገቡ!');
      return;
    }

    final int? enteredKey = int.tryParse(input);
    final int expectedKey = _calculateExpectedKey(_requestCode);

    if (enteredKey != null && enteredKey == expectedKey) {
      final db = await DatabaseHelper.instance.database;
      await db.update(
        'license_info',
        {'is_activated': 1},
        where: 'id = 1',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('እንኳን ደስ አለዎት! አፕሊኬሽኑ በተሳካ ሁኔታ ተከፍቷል።'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => widget.nextScreen),
        );
      }
    } else {
      setState(() {
        _errorMessage = 'ያስገቡት የማስጀመሪያ ቁልፍ የተሳሳተ ነው! እባክዎ ትክክለኛውን ቁጥር ያስገቡ።';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: Colors.grey[100],
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Card(
            elevation: 6,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Container(
              width: 420,
              padding: const EdgeInsets.all(28.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.vpn_key_rounded, size: 64, color: Colors.blueAccent),
                  const SizedBox(height: 16),
                  const Text(
                    'የሶፍትዌር ፈቃድ ማስጀመሪያ\n(Software Activation)',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'አፕሊኬሽኑን ለመጠቀም ከታች ያለውን መለያ ቁጥር (Request Code) ለሻጩ በመላክ የማስጀመሪያ ቁልፍ (Activation Key) ይቀበሉ።',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: Colors.black54),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.blueAccent),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('መለያ ቁጥር (Request Code):',
                                style: TextStyle(fontSize: 12, color: Colors.blueGrey)),
                            Text(
                              '$_requestCode',
                              style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.5),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.copy, color: Colors.blueAccent),
                          tooltip: 'ቁጥሩን ኮፒ አድርግ',
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: '$_requestCode'));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('መለያ ቁጥሩ ኮፒ ተደርጓል!')),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _keyController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'የማስጀመሪያ ቁልፍ (Activation Key)',
                      hintText: 'ለምሳሌ: 338240263',
                      prefixIcon: const Icon(Icons.lock_open),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  if (_errorMessage.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      _errorMessage,
                      style: const TextStyle(color: Colors.red, fontSize: 13),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: _verifyAndActivate,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blueAccent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text('አፕሊኬሽኑን ክፈት (Activate)',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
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
