import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'database_helper.dart';

class ActivationScreen extends StatefulWidget {
  final VoidCallback? onActivated;

  const ActivationScreen({
    super.key,
    this.onActivated,
  });

  @override
  State<ActivationScreen> createState() =>
      _ActivationScreenState();
}

class _ActivationScreenState extends State<ActivationScreen> {
  final DatabaseHelper dbHelper = DatabaseHelper.instance;

  final TextEditingController customerController =
      TextEditingController();

  final TextEditingController numberController =
      TextEditingController();

  final TextEditingController codeController =
      TextEditingController();

  final TextEditingController deviceController =
      TextEditingController();

  bool isLoading = false;
  bool isActivated = false;
  bool obscureCode = true;

  String message = '';

  // Previous AF Training activation formula
  int generateActivationCode(String number) {
    final value = int.parse(number);
    return (value * 7) + 202612;
  }

  Future<void> activateLicense() async {
    if (customerController.text.trim().isEmpty ||
        numberController.text.trim().isEmpty ||
        codeController.text.trim().isEmpty ||
        deviceController.text.trim().isEmpty) {
      setState(() {
        message = 'Please complete all fields.';
      });
      return;
    }

    final number = numberController.text.trim();

    if (number.length != 9 ||
        int.tryParse(number) == null) {
      setState(() {
        message = 'Activation number must contain 9 digits.';
      });
      return;
    }

    setState(() {
      isLoading = true;
      message = '';
    });

    try {
      final expectedCode =
          generateActivationCode(number).toString();

      final enteredCode = codeController.text.trim();

      if (enteredCode != expectedCode) {
        setState(() {
          message = 'Invalid Activation Code.';
          isLoading = false;
        });
        return;
      }

      await dbHelper.saveActivation(
        licenseKey: enteredCode,
        deviceId: deviceController.text.trim(),
        customerName: customerController.text.trim(),
      );

      final valid = await dbHelper.validateLicense(
        licenseKey: enteredCode,
        deviceId: deviceController.text.trim(),
      );

      if (!valid) {
        setState(() {
          message = 'Activation verification failed.';
          isLoading = false;
        });
        return;
      }

      setState(() {
        isActivated = true;
        message = 'AF Training successfully activated!';
        isLoading = false;
      });

      if (widget.onActivated != null) {
        widget.onActivated!();
      }
    } catch (e) {
      setState(() {
        message = 'Activation error: $e';
        isLoading = false;
      });
    }
  }
    @override
  void dispose() {
    customerController.dispose();
    numberController.dispose();
    codeController.dispose();
    deviceController.dispose();
    super.dispose();
  }

  Widget buildField({
    required String label,
    required TextEditingController controller,
    bool numberOnly = false,
    bool obscure = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        controller: controller,
        obscureText: obscure,
        keyboardType: numberOnly
            ? TextInputType.number
            : TextInputType.text,
        inputFormatters: numberOnly
            ? [FilteringTextInputFormatter.digitsOnly]
            : null,
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          prefixIcon: const Icon(Icons.vpn_key),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F5F9),
      appBar: AppBar(
        title: const Text('AF Training Activation'),
        backgroundColor: const Color(0xFF123B65),
        foregroundColor: Colors.white,
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            children: [
              const SizedBox(height: 20),

              const Icon(
                Icons.verified_user,
                size: 85,
                color: Color(0xFF123B65),
              ),

              const SizedBox(height: 15),

              const Text(
                'AF TRAINING',
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF123B65),
                ),
              ),

              const Text(
                'License Activation System',
                style: TextStyle(
                  fontSize: 15,
                  color: Colors.grey,
                ),
              ),

              const SizedBox(height: 30),

              buildField(
                label: 'Customer Name',
                controller: customerController,
              ),

              buildField(
                label: '9-Digit Activation Number',
                controller: numberController,
                numberOnly: true,
              ),

              buildField(
                label: 'Activation Code',
                controller: codeController,
                numberOnly: true,
              ),

              buildField(
                label: 'Device ID',
                controller: deviceController,
              ),

              const SizedBox(height: 10),

              if (message.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 15),
                  child: Text(
                    message,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: isActivated
                          ? Colors.green
                          : Colors.red,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed:
                      isLoading || isActivated
                          ? null
                          : activateLicense,
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        const Color(0xFF123B65),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(12),
                    ),
                  ),
                  child: isLoading
                      ? const CircularProgressIndicator(
                          color: Colors.white,
                        )
                      : const Text(
                          'ACTIVATE NOW',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),

              const SizedBox(height: 25),

              const Text(
                'AF Training Academy',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF123B65),
                ),
              ),

              const Text(
                'Ethiopian Tax, VAT & Accounting System',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
