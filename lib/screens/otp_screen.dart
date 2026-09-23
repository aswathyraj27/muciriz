import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../state/auth_notifier.dart';
import '../utils/constants.dart';

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key});

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final List<FocusNode> _focusNodes = List.generate(6, (index) => FocusNode());
  final List<TextEditingController> _controllers =
      List.generate(6, (index) => TextEditingController());

  int _secondsRemaining = 60; // 1 minute resend timer
  Timer? _timer;
  bool _canResend = false;
  String? _errorText;
  int _attempts = 0;
  bool _isVerifying = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (var node in _focusNodes) {
      node.dispose();
    }
    for (var controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _startTimer() {
    setState(() {
      _secondsRemaining = 60;
      _canResend = false;
      _errorText = null;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsRemaining > 0) {
        setState(() => _secondsRemaining--);
      } else {
        setState(() {
          _canResend = true;
          _timer?.cancel();
        });
      }
    });
  }

  Future<void> _resendOtp() async {
    if (!_canResend) return;

    for (var controller in _controllers) {
      controller.clear();
    }
    _attempts = 0;
    _focusNodes[0].requestFocus();
    
    try {
      final auth = context.read<AuthNotifier>();
      await auth.login(auth.userPhone);
      _startTimer();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('OTP code resent successfully',
                style: GoogleFonts.hankenGrotesk(fontWeight: FontWeight.w600)),
            backgroundColor: const Color(0xFF00626a),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _errorText = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  Future<void> _submitOtp() async {
    final otpCode = _controllers.map((e) => e.text).join();
    if (otpCode.length < 6) {
      setState(() => _errorText = 'Please enter all 6 digits');
      return;
    }

    setState(() {
      _isVerifying = true;
      _errorText = null;
    });

    try {
      final success = await context.read<AuthNotifier>().verifyOtp(otpCode);
      if (success) {
        if (mounted) context.go(Routes.home);
      } else {
        throw Exception('Invalid OTP code');
      }
    } catch (e) {
      _attempts++;
      setState(() {
        _isVerifying = false;
        if (_attempts >= 3) {
          _errorText = 'Too many failed attempts. Please resend the code.';
        } else {
          _errorText = 'Invalid verification code. Please check backend logs.';
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = context.watch<AuthNotifier>().userPhone;
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF9F9F9),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft, color: Color(0xFF1a1c1c)),
          onPressed: () => context.go(Routes.register),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Image.asset(
                  'assets/images/muciriz_app_icon.png',
                  width: 36,
                  height: 36,
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(height: 24),
              Text('Verify your phone',
                  style: GoogleFonts.hankenGrotesk(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFF1a1c1c),
                      letterSpacing: -0.5)),
              const SizedBox(height: 8),
              Text(
                'We sent a 6-digit verification code to ${phone.isEmpty ? "your phone" : phone}. Please check the backend console log for the code.',
                style: GoogleFonts.hankenGrotesk(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF5E5E5E),
                    height: 1.4),
              ),
              const SizedBox(height: 36),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(
                  6,
                  (index) => SizedBox(
                    width: 46,
                    height: 56,
                    child: TextField(
                      controller: _controllers[index],
                      focusNode: _focusNodes[index],
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      maxLength: 1,
                      style: GoogleFonts.hankenGrotesk(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF1a1c1c)),
                      decoration: InputDecoration(
                        counterText: '',
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: EdgeInsets.zero,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              const BorderSide(color: Color(0xFFBDC9CA)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              const BorderSide(color: Color(0xFFBDC9CA)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                              color: Color(0xFF00626a), width: 2),
                        ),
                      ),
                      onChanged: (value) {
                        if (value.isNotEmpty) {
                          if (index < 5) {
                            _focusNodes[index + 1].requestFocus();
                          } else {
                            _focusNodes[index].unfocus();
                            _submitOtp();
                          }
                        } else if (index > 0) {
                          _focusNodes[index - 1].requestFocus();
                        }
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              if (_errorText != null)
                Row(
                  children: [
                    const Icon(LucideIcons.alertTriangle,
                        color: Color(0xFFBA1A1A), size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(_errorText!,
                          style: GoogleFonts.hankenGrotesk(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFFBA1A1A))),
                    ),
                  ],
                ),
              const SizedBox(height: 36),
              Center(
                child: !_canResend
                    ? Text(
                        'Resend code in ${_secondsRemaining ~/ 60}:${(_secondsRemaining % 60).toString().padLeft(2, '0')}',
                        style: GoogleFonts.hankenGrotesk(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF5E5E5E)))
                    : TextButton(
                        onPressed: _resendOtp,
                        child: Text('Resend Verification Code',
                            style: GoogleFonts.hankenGrotesk(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF00626a),
                                decoration: TextDecoration.underline)),
                      ),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: _isVerifying ? null : _submitOtp,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00626a),
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: const Color(0xFF00626a).withValues(alpha: 0.6),
                    elevation: 1,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _isVerifying
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : Text('Verify & Proceed',
                          style: GoogleFonts.hankenGrotesk(
                              fontSize: 15, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
