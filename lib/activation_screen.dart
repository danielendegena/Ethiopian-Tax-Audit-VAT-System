import 'package:flutter/material.dart';
import 'database_helper.dart';

class ActivationScreen extends StatefulWidget {
  final VoidCallback onActivated;

  const ActivationScreen({
    super.key,
    required this.onActivated,
  });

  @override
  State<ActivationScreen> createState() =>
      _ActivationScreenState();
}

class _ActivationScreenState extends State<ActivationScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _customerController =
      TextEditingController();

  final TextEditingController _licenseController =
      TextEditingController();

  final TextEditingController _deviceController =
      TextEditingController();

  bool _isLoading = false;
  bool _isChecking = true;
  bool _obscureLicense = true;

  String _statusMessage = 'Checking activation status...';

  @override
  void initState() {
    super.initState();
    _checkExistingActivation();
  }

  @override
  void dispose() {
    _customerController.dispose();
    _licenseController.dispose();
    _deviceController.dispose();
    super.dispose();
  }

  // CHECK EXISTING ACTIVATION
  Future<void> _checkExistingActivation() async {
    try {
      final activation =
          await DatabaseHelper.instance.getActivation();

      if (activation != null) {
        final valid =
            await DatabaseHelper.instance.validateLicense(
          licenseKey:
              activation['license_key'].toString(),
          deviceId:
              activation['device_id'].toString(),
        );

        if (!mounted) return;

        if (valid) {
          widget.onActivated();
          return;
        }
      }

      if (!mounted) return;

      setState(() {
        _isChecking = false;
        _statusMessage =
            'Your application requires activation.';
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isChecking = false;
        _statusMessage =
            'Unable to check activation. Please try again.';
      });
    }
  }

  // ACTIVATE APPLICATION
  Future<void> _activateApplication() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    try {
      await DatabaseHelper.instance.saveActivation(
        licenseKey: _licenseController.text.trim(),
        deviceId: _deviceController.text.trim(),
        customerName: _customerController.text.trim(),
      );

      final isValid =
          await DatabaseHelper.instance.isActivated();

      if (!mounted) return;

      if (isValid) {
        _showMessage(
          'AF Training activated successfully.',
          Colors.green,
        );

        await Future.delayed(
          const Duration(milliseconds: 700),
        );

        if (!mounted) return;

        widget.onActivated();
      } else {
        await DatabaseHelper.instance.deactivateLicense();

        _showMessage(
          'License validation failed.',
          Colors.red,
        );
      }
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        'Activation failed. Please try again.',
        Colors.red,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _showMessage(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
      ),
    );
  }
  
  // TEXT FIELD DECORATION
  InputDecoration _inputDecoration(
    String label,
    IconData icon,
  ) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      filled: true,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 16,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F5F9),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 450,
              ),
              child: Card(
                elevation: 5,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: _isChecking
                      ? const Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(),
                            SizedBox(height: 20),
                            Text('Checking AF Training License...'),
                          ],
                        )
                      : Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.stretch,
                            children: [
                              const Icon(
                                Icons.verified_user,
                                size: 65,
                                color: Color(0xFF174A83),
                              ),

                              const SizedBox(height: 12),

                              const Text(
                                'AF TRAINING',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 25,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF174A83),
                                ),
                              ),

                              const SizedBox(height: 6),

                              const Text(
                                'Accounting & Finance System',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey,
                                ),
                              ),

                              const SizedBox(height: 25),

                              const Text(
                                'APPLICATION ACTIVATION',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),

                              const SizedBox(height: 10),

                              Text(
                                _statusMessage,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.blueGrey,
                                ),
                              ),

                              const SizedBox(height: 24),

                              TextFormField(
                                controller: _customerController,
                                decoration: _inputDecoration(
                                  'Customer / Company Name',
                                  Icons.business,
                                ),
                                validator: (value) {
                                  if (value == null ||
                                      value.trim().isEmpty) {
                                    return 'Enter customer name';
                                  }
                                  return null;
                                },
                              ),

                              const SizedBox(height: 16),

                              TextFormField(
                                controller: _licenseController,
                                obscureText: _obscureLicense,
                                decoration: InputDecoration(
                                  labelText: 'License Key',
                                  prefixIcon:
                                      const Icon(Icons.key),
                                  suffixIcon: IconButton(
                                    icon: Icon(
                                      _obscureLicense
                                          ? Icons.visibility
                                          : Icons.visibility_off,
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        _obscureLicense =
                                            !_obscureLicense;
                                      });
                                    },
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius:
                                        BorderRadius.circular(12),
                                  ),
                                ),
                                validator: (value) {
                                  if (value == null ||
                                      value.trim().isEmpty) {
                                    return 'Enter license key';
                                  }
                                  return null;
                                },
                              ),

                              const SizedBox(height: 16),

                              TextFormField(
                                controller: _deviceController,
                                decoration: _inputDecoration(
                                  'Device ID',
                                  Icons.phone_android,
                                ),
                                validator: (value) {
                                  if (value == null ||
                                      value.trim().isEmpty) {
                                    return 'Enter device ID';
                                  }
                                  return null;
                                },
                              ),

                              const SizedBox(height: 24),

                              SizedBox(
                                height: 52,
                                child: ElevatedButton.icon(
                                  onPressed: _isLoading
                                      ? null
                                      : _activateApplication,
                                  icon: _isLoading
                                      ? const SizedBox(
                                          height: 20,
                                          width: 20,
                                          child:
                                              CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(Icons.lock_open),
                                  label: Text(
                                    _isLoading
                                        ? 'ACTIVATING...'
                                        : 'ACTIVATE APPLICATION',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor:
                                        const Color(0xFF174A83),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius:
                                          BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),

                              const SizedBox(height: 20),

                              const Text(
                                'AF Training Academy',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blueGrey,
                                ),
                              ),

                              const SizedBox(height: 5),

                              const Text(
                                'Authorized Software License',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

