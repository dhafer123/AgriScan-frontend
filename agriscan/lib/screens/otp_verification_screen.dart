import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import 'home_screen.dart';

class OtpVerificationScreen extends StatefulWidget {
  final String email;
  const OtpVerificationScreen({super.key, required this.email});

  @override
  State<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends State<OtpVerificationScreen> {
  final TextEditingController _otpController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _otpController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Verify OTP'), backgroundColor: Colors.transparent, elevation: 0),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Consumer<AuthProvider>(builder: (context, auth, _) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 24),
                Text(
                  'Enter the 6-digit code sent to ${""}${widget.email}',
                  style: const TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 24),
                Form(
                  key: _formKey,
                  child: TextFormField(
                    controller: _otpController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'OTP'),
                    validator: (value) {
                      if (value == null || value.isEmpty) return 'Please enter the OTP';
                      if (value.length < 4) return 'Enter a valid OTP';
                      return null;
                    },
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: auth.isLoading
                      ? null
                      : () async {
                          if (_formKey.currentState!.validate()) {
                            final otp = _otpController.text.trim();
                            final success = await auth.verifyOTP(email: widget.email, otp: otp);
                            if (success) {
                              Navigator.pushAndRemoveUntil(
                                context,
                                MaterialPageRoute(builder: (_) => const HomeScreen()),
                                (route) => false,
                              );
                            } else {
                              final msg = auth.errorMessage ?? 'OTP verification failed';
                              // If the session expired, offer to resend or go back to sign-up
                              if (msg.toLowerCase().contains('signup session expired') || msg.toLowerCase().contains('session expired')) {
                                showDialog(
                                  context: context,
                                  builder: (_) => AlertDialog(
                                    title: const Text('Session expired'),
                                    content: const Text('Your signup session expired. Would you like to resend the OTP or go back to Sign Up?'),
                                    actions: [
                                      TextButton(
                                        onPressed: () async {
                                          Navigator.of(context).pop();
                                          final resendSuccess = await auth.resendOTP(widget.email);
                                          if (resendSuccess) {
                                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('OTP resent')));
                                          } else {
                                            final rm = auth.errorMessage ?? 'Failed to resend OTP';
                                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(rm)));
                                          }
                                        },
                                        child: const Text('Resend OTP'),
                                      ),
                                      TextButton(
                                        onPressed: () {
                                          Navigator.of(context).pop();
                                          Navigator.of(context).pop(); // go back to SignUpScreen
                                        },
                                        child: const Text('Back to Sign Up'),
                                      ),
                                    ],
                                  ),
                                );
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
                              }
                            }
                          }
                        },
                  child: auth.isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Verify'),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: auth.isLoading
                      ? null
                      : () async {
                          final success = await auth.resendOTP(widget.email);
                          if (success) {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('OTP resent')));
                          } else {
                            final msg = auth.errorMessage ?? 'Failed to resend OTP';
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
                          }
                        },
                  child: const Text('Resend OTP'),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }
}
