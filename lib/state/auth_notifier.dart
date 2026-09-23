import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/api_service.dart';
import '../services/notification_service.dart';

class AuthNotifier extends ChangeNotifier {
  bool _isAuthenticated = false;
  bool _hasRegistered = false;
  String _userName = '';
  String _userPhone = '';
  String _selectedLocation = 'Kochi'; // fallback name
  String _selectedLocationId = '';
  String _deliveryAddress = '';
  String _nearestLandmark = '';
  String? _token;
  String? _otpToken;

  bool get isAuthenticated => _isAuthenticated;
  bool get hasRegistered => _hasRegistered;
  String get userName => _userName;
  String get userPhone => _userPhone;
  String get selectedLocation => _selectedLocation;
  String get selectedLocationId => _selectedLocationId;
  String get deliveryAddress => _deliveryAddress;
  String get nearestLandmark => _nearestLandmark;
  String? get token => _token;
  String? get otpToken => _otpToken;

  AuthNotifier() {
    _loadSession();
  }

  // Load session from SharedPreferences on startup
  Future<void> _loadSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _hasRegistered = prefs.getBool('muciriz_has_registered') ?? false;
      final savedToken = prefs.getString('muciriz_jwt_token');
      if (savedToken != null && savedToken.isNotEmpty) {
        final profile = await ApiService.getMe(savedToken);
        final user = profile['user'] ?? profile;
        _token = savedToken;
        _userName = user['name'] ?? '';
        _userPhone = user['phone'] ?? '';
        _selectedLocation = user['locationName'] ?? 'Kochi';
        final oldLocation = _selectedLocationId;
        _selectedLocationId = user['locationId'] ?? '';
        NotificationService().updateLocationSubscription(oldLocation, _selectedLocationId);
        _deliveryAddress = user['deliveryAddress'] ?? '';
        _nearestLandmark = user['nearestLandmark'] ?? '';
        _isAuthenticated = true;
      }
    } catch (e) {
      debugPrint('Failed to restore session: $e');
      logout();
    }
    notifyListeners();
  }

  // Set location locally (and eventually save/patch if needed)
  void setLocation(String locationName, String locationId) async {
    _selectedLocation = locationName;
    final oldLocation = _selectedLocationId;
    _selectedLocationId = locationId;
    NotificationService().updateLocationSubscription(oldLocation, _selectedLocationId);
    notifyListeners();

    // If logged in, we could update backend profile.
    // The backend updateCustomerProfileSchema accepts locationId optionally.
    // Let's implement that if the token is available.
    if (_token != null && _token!.isNotEmpty) {
      try {
        // Call backend profile patch if needed (optional enrichment)
      } catch (e) {
        debugPrint('Failed to sync location to backend: $e');
      }
    }
  }

  // Register Customer (calls POST /v1/auth/register)
  Future<bool> register({
    required String name,
    required String phone,
    required String deliveryAddress,
    required String nearestLandmark,
    required String locationId,
  }) async {
    // Standardize phone format to +91XXXXXXXXXX
    String formattedPhone = phone.trim();
    if (!formattedPhone.startsWith('+')) {
      if (formattedPhone.startsWith('91') && formattedPhone.length > 10) {
        formattedPhone = '+$formattedPhone';
      } else {
        formattedPhone = '+91$formattedPhone';
      }
    }

    Map<String, dynamic> result;
    try {
      result = await ApiService.registerCustomer(
        name: name,
        phone: formattedPhone,
        deliveryAddress: deliveryAddress,
        nearestLandmark: nearestLandmark,
        locationId: locationId,
      );
    } catch (e) {
      if (e.toString().contains('already verified') || e.toString().contains('Please login')) {
        return await login(formattedPhone);
      }
      rethrow;
    }

    final bool otpRequired = result['otpRequired'] ?? true;

    if (otpRequired) {
      _otpToken = result['otpToken'];
      _userName = name;
      _userPhone = formattedPhone;
      final oldLocation = _selectedLocationId;
      _selectedLocationId = locationId;
      NotificationService().updateLocationSubscription(oldLocation, _selectedLocationId);
      _deliveryAddress = deliveryAddress;
      _nearestLandmark = nearestLandmark;
      notifyListeners();
      return true;
    } else {
      final tokenVal = result['token'];
      final user = result['user'] ?? {};

      _token = tokenVal;
      _userName = user['name'] ?? name;
      _userPhone = user['phone'] ?? formattedPhone;
      _selectedLocation = user['locationName'] ?? 'Kochi';
      final oldLocation = _selectedLocationId;
      _selectedLocationId = user['locationId'] ?? locationId;
      NotificationService().updateLocationSubscription(oldLocation, _selectedLocationId);
      _deliveryAddress = user['deliveryAddress'] ?? deliveryAddress;
      _nearestLandmark = user['nearestLandmark'] ?? nearestLandmark;
      _isAuthenticated = true;
      _hasRegistered = true;

      // Save token persistently
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('muciriz_jwt_token', tokenVal);
      await prefs.setBool('muciriz_has_registered', true);

      notifyListeners();
      return false;
    }
  }

  // Login Customer (calls POST /v1/auth/login/customer)
  // Returns true if OTP is required, false if logged in directly
  Future<bool> login(String phone) async {
    String formattedPhone = phone.trim();
    if (!formattedPhone.startsWith('+')) {
      if (formattedPhone.startsWith('91') && formattedPhone.length > 10) {
        formattedPhone = '+$formattedPhone';
      } else {
        formattedPhone = '+91$formattedPhone';
      }
    }

    final result = await ApiService.loginCustomer(formattedPhone);
    final bool otpRequired = result['otpRequired'] ?? true;

    if (otpRequired) {
      _otpToken = result['otpToken'];
      _userPhone = formattedPhone;
      notifyListeners();
      return true;
    } else {
      final tokenVal = result['token'];
      final user = result['user'] ?? {};
      
      _token = tokenVal;
      _userName = user['name'] ?? '';
      _userPhone = user['phone'] ?? '';
      _selectedLocation = user['locationName'] ?? 'Kochi';
      final oldLocation = _selectedLocationId;
      _selectedLocationId = user['locationId'] ?? '';
      NotificationService().updateLocationSubscription(oldLocation, _selectedLocationId);
      _deliveryAddress = user['deliveryAddress'] ?? '';
      _nearestLandmark = user['nearestLandmark'] ?? '';
      _isAuthenticated = true;
      _hasRegistered = true;

      // Save token persistently
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('muciriz_jwt_token', tokenVal);
      await prefs.setBool('muciriz_has_registered', true);

      notifyListeners();
      return false;
    }
  }

  // Verify OTP (calls POST /v1/auth/verify-otp)
  Future<bool> verifyOtp(String code) async {
    if (_otpToken == null || _otpToken!.isEmpty) {
      throw Exception('No active OTP request found');
    }

    final data = await ApiService.verifyOtp(
      otpToken: _otpToken!,
      otp: code,
    );

    final tokenVal = data['token'];
    final user = data['user'] ?? {};

    _token = tokenVal;
    _userName = user['name'] ?? '';
    _userPhone = user['phone'] ?? '';
    _selectedLocation = user['locationName'] ?? 'Kochi';
    final oldLocation = _selectedLocationId;
    _selectedLocationId = user['locationId'] ?? '';
    NotificationService().updateLocationSubscription(oldLocation, _selectedLocationId);
    _deliveryAddress = data['user']?['deliveryAddress'] ?? user['deliveryAddress'] ?? '';
    _nearestLandmark = data['user']?['nearestLandmark'] ?? user['nearestLandmark'] ?? '';
    _isAuthenticated = true;
    _hasRegistered = true;

    // Save token persistently
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('muciriz_jwt_token', tokenVal);
    await prefs.setBool('muciriz_has_registered', true);

    notifyListeners();
    return true;
  }

  // Logout (Clear token and reset state)
  void logout() async {
    _isAuthenticated = false;
    _token = null;
    _otpToken = null;
    _userName = '';
    _userPhone = '';
    _deliveryAddress = '';
    _nearestLandmark = '';
    
    final oldLocation = _selectedLocationId;
    _selectedLocationId = '';
    NotificationService().updateLocationSubscription(oldLocation, '');
    
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('muciriz_jwt_token');

    notifyListeners();
  }
}
