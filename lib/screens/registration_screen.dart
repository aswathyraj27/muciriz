import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../state/auth_notifier.dart';
import '../utils/api_service.dart';
import '../utils/constants.dart';

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _landmarkController = TextEditingController();
  
  final _nameFocusNode = FocusNode();
  final _phoneFocusNode = FocusNode();
  final _addressFocusNode = FocusNode();
  final _landmarkFocusNode = FocusNode();
  
  bool _isLoginMode = false;
  bool _isLoadingLocations = true;
  bool _isSubmitting = false;
  List<Map<String, dynamic>> _locations = [];
  String? _selectedLocationId;
  String _selectedLocationName = '';
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchLocations();
    _isLoginMode = context.read<AuthNotifier>().hasRegistered;

    _nameFocusNode.addListener(_onFocusChange);
    _phoneFocusNode.addListener(_onFocusChange);
    _addressFocusNode.addListener(_onFocusChange);
    _landmarkFocusNode.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    setState(() {});
  }

  Future<void> _fetchLocations() async {
    try {
      final fetched = await ApiService.getLocations();
      setState(() {
        _locations = fetched;
        _isLoadingLocations = false;
        if (fetched.isNotEmpty) {
          _selectedLocationId = fetched.first['id'];
          _selectedLocationName = fetched.first['name'];
        }
      });
    } catch (e) {
      debugPrint('Failed to load locations: $e');
      setState(() {
        _isLoadingLocations = false;
        // Fallback mock locations
        _locations = [
          {'id': '6a9473b2-c266-4592-9582-12a193a59d0d', 'name': 'Perumbavoor'},
          {'id': '3115bf58-177f-4ea7-b608-80c984ce0d27', 'name': 'Kalady'},
          {'id': '3d166d42-d389-4165-9a2c-4ee12611d990', 'name': 'Angamaly'},
          {'id': '1fa6c747-a2dc-433a-a105-5cab539ff277', 'name': 'Kollam'},
        ];
        _selectedLocationId = _locations.first['id'];
        _selectedLocationName = _locations.first['name'];
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _landmarkController.dispose();
    _nameFocusNode.dispose();
    _phoneFocusNode.dispose();
    _addressFocusNode.dispose();
    _landmarkFocusNode.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final auth = context.read<AuthNotifier>();
      if (_isLoginMode) {
        // Login Flow
        final otpRequired = await auth.login(_phoneController.text.trim());
        if (mounted) {
          if (otpRequired) {
            context.go(Routes.otp);
          } else {
            // Already logged in directly (without OTP)
            context.go(Routes.home);
          }
        }
      } else {
        // Registration Flow
        if (_selectedLocationId == null) {
          throw Exception('Please select a delivery location');
        }
        final otpRequired = await auth.register(
          name: _nameController.text.trim(),
          phone: _phoneController.text.trim(),
          deliveryAddress: _addressController.text.trim(),
          nearestLandmark: _landmarkController.text.trim(),
          locationId: _selectedLocationId!,
        );
        // Sync location name to AuthNotifier
        auth.setLocation(_selectedLocationName, _selectedLocationId!);
        if (mounted) {
          if (otpRequired) {
            context.go(Routes.otp);
          } else {
            context.go(Routes.home);
          }
        }
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  InputDecoration _decoration(String hint, IconData icon, {bool hasFocus = false}) {
    return InputDecoration(
      hintText: hasFocus ? '' : hint,
      hintStyle:
          GoogleFonts.hankenGrotesk(color: const Color(0xFF6E797A), fontSize: 14),
      prefixIcon: Icon(icon, size: 18, color: const Color(0xFF6E797A)),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFBDC9CA)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFBDC9CA)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF00626a), width: 1.5),
      ),
    );
  }

  Widget _locationSelector() {
    if (_isLoadingLocations) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 10.0),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00626a)),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFBDC9CA)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedLocationId,
          isExpanded: true,
          icon: const Icon(LucideIcons.chevronDown, size: 18, color: Color(0xFF6E797A)),
          items: _locations.map((loc) {
            return DropdownMenuItem<String>(
              value: loc['id'],
              child: Text(
                loc['name'],
                style: GoogleFonts.hankenGrotesk(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1a1c1c),
                ),
              ),
            );
          }).toList(),
          onChanged: (val) {
            if (val != null) {
              final loc = _locations.firstWhere((element) => element['id'] == val);
              setState(() {
                _selectedLocationId = val;
                _selectedLocationName = loc['name'];
              });
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              // Register/Login Mode switcher
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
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
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _isLoginMode = !_isLoginMode;
                        _errorMessage = null;
                      });
                    },
                    child: Text(
                      _isLoginMode ? 'New User? Register' : 'Already registered? Sign In',
                      style: GoogleFonts.hankenGrotesk(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF00626a),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Text(
                _isLoginMode ? 'Sign In with OTP' : 'Create Account',
                style: GoogleFonts.hankenGrotesk(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF1a1c1c),
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _isLoginMode
                    ? 'Enter your registered mobile number to receive a verification OTP.'
                    : 'Register your details to start ordering fresh seafood, meat, and organic greens.',
                style: GoogleFonts.hankenGrotesk(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF5E5E5E),
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 30),
              
              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(LucideIcons.alertCircle, color: Colors.red.shade800, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: GoogleFonts.hankenGrotesk(
                            fontSize: 13,
                            color: Colors.red.shade900,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],

              Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!_isLoginMode) ...[
                      Text('Your Name',
                          style: GoogleFonts.hankenGrotesk(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF1a1c1c))),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _nameController,
                        focusNode: _nameFocusNode,
                        keyboardType: TextInputType.name,
                        textCapitalization: TextCapitalization.words,
                        decoration:
                            _decoration('Enter your full name', LucideIcons.user, hasFocus: _nameFocusNode.hasFocus),
                        style: GoogleFonts.hankenGrotesk(
                            fontSize: 15, fontWeight: FontWeight.w600),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter your name';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),
                    ],
                    
                    Text('Mobile Number',
                        style: GoogleFonts.hankenGrotesk(
                            fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF1a1c1c))),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _phoneController,
                      focusNode: _phoneFocusNode,
                      keyboardType: TextInputType.phone,
                      decoration: _decoration(
                          'Enter 10-digit number', LucideIcons.phone, hasFocus: _phoneFocusNode.hasFocus),
                      style: GoogleFonts.hankenGrotesk(
                          fontSize: 15, fontWeight: FontWeight.w600),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your mobile number';
                        }
                        if (value.length < 10) {
                          return 'Please enter a valid 10-digit phone number';
                        }
                        return null;
                      },
                    ),
                    
                    if (!_isLoginMode) ...[
                      const SizedBox(height: 20),
                      Text('Delivery Location',
                          style: GoogleFonts.hankenGrotesk(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF1a1c1c))),
                      const SizedBox(height: 6),
                      _locationSelector(),
                      const SizedBox(height: 20),
                      Text('Delivery Address',
                          style: GoogleFonts.hankenGrotesk(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF1a1c1c))),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _addressController,
                        focusNode: _addressFocusNode,
                        maxLines: 2,
                        decoration: _decoration(
                            'Flat, Building, Street Name', LucideIcons.home, hasFocus: _addressFocusNode.hasFocus),
                        style: GoogleFonts.hankenGrotesk(
                            fontSize: 14, fontWeight: FontWeight.w600),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter your delivery address';
                          }
                          if (value.trim().length < 5) {
                            return 'Address must be at least 5 characters';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),
                      Text('Nearest Landmark',
                          style: GoogleFonts.hankenGrotesk(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF1a1c1c))),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _landmarkController,
                        focusNode: _landmarkFocusNode,
                        decoration: _decoration(
                            'e.g. Near Metro Station, Temple', LucideIcons.map, hasFocus: _landmarkFocusNode.hasFocus),
                        style: GoogleFonts.hankenGrotesk(
                            fontSize: 14, fontWeight: FontWeight.w600),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter a nearby landmark';
                          }
                          if (value.trim().length < 2) {
                            return 'Landmark must be at least 2 characters';
                          }
                          return null;
                        },
                      ),
                    ],
                    
                    const SizedBox(height: 36),
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton(
                        onPressed: _isSubmitting ? null : _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF00626a),
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: const Color(0xFF00626a).withValues(alpha: 0.6),
                          elevation: 1,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: _isSubmitting
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              )
                            : Text(
                                _isLoginMode ? 'Send Sign-In OTP' : 'Register & Send OTP',
                                style: GoogleFonts.hankenGrotesk(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.2),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
