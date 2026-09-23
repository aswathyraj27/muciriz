import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'constants.dart';

class ApiService {
  static String get baseUrl {
    final url = apiBaseUrl;
    return url.endsWith('/') ? url.substring(0, url.length - 1) : url;
  }

  static String _extractErrorMessage(String responseBody, String defaultMessage) {
    try {
      final body = jsonDecode(responseBody);
      if (body is Map) {
        if (body['error'] is Map) {
          final errMap = body['error'];
          final fields = errMap['fields'];
          if (fields is List && fields.isNotEmpty) {
            return fields.map((f) => f.toString()).join('\n');
          }
          if (errMap['message'] != null && errMap['message'].toString().isNotEmpty) {
            return errMap['message'].toString();
          }
          return defaultMessage;
        } else if (body['message'] != null) {
          return body['message'].toString();
        }
      }
    } catch (_) {}
    return defaultMessage;
  }

  static Map<String, String> _headers([String? token]) {
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  static String _normalizeImageUrl(String? path) {
    if (path == null || path.isEmpty) return 'https://via.placeholder.com/150';
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }
    if (path.startsWith('/')) {
      return '$baseUrl$path';
    }
    return '$baseUrl/$path';
  }

  // Get current logged in profile
  static Future<Map<String, dynamic>> getMe(String token) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/auth/me'),
        headers: _headers(token),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception('Failed to get profile');
      }
    } catch (e) {
      rethrow;
    }
  }

  // Customer registration
  static Future<Map<String, dynamic>> registerCustomer({
    required String name,
    required String phone,
    required String deliveryAddress,
    required String nearestLandmark,
    required String locationId,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/v1/auth/register'),
        headers: _headers(),
        body: jsonEncode({
          'name': name,
          'phone': phone,
          'deliveryAddress': deliveryAddress,
          'nearestLandmark': nearestLandmark,
          'locationId': locationId,
        }),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        return jsonDecode(response.body);
      } else {
        throw Exception(_extractErrorMessage(response.body, 'Failed to register'));
      }
    } catch (e) {
      rethrow;
    }
  }

  // Customer login request
  static Future<Map<String, dynamic>> loginCustomer(String phone) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/v1/auth/login/customer'),
        headers: _headers(),
        body: jsonEncode({'phone': phone}),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception(_extractErrorMessage(response.body, 'Failed to login customer'));
      }
    } catch (e) {
      rethrow;
    }
  }

  // Verify OTP
  static Future<Map<String, dynamic>> verifyOtp({
    required String otpToken,
    required String otp,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/v1/auth/verify-otp'),
        headers: _headers(),
        body: jsonEncode({
          'otpToken': otpToken,
          'otp': otp,
        }),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception(_extractErrorMessage(response.body, 'Invalid OTP'));
      }
    } catch (e) {
      rethrow;
    }
  }

  // Request OTP for customer phone login
  static Future<Map<String, dynamic>> requestOtp(String phone) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/v1/auth/customer/otp/request'),
        headers: _headers(),
        body: jsonEncode({'phone': phone}),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception(_extractErrorMessage(response.body, 'Failed to send OTP'));
      }
    } catch (e) {
      rethrow;
    }
  }

  // Get active location options
  static Future<List<Map<String, dynamic>>> getLocations([String? token]) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/locations'),
        headers: _headers(token),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final List data = body['data'] ?? [];
        return data.cast<Map<String, dynamic>>();
      } else {
        throw Exception('Failed to load locations');
      }
    } catch (e) {
      rethrow;
    }
  }

  // Update customer profile
  static Future<Map<String, dynamic>> updateCustomerProfile({
    required String token,
    String? name,
    String? deliveryAddress,
    String? nearestLandmark,
    String? locationId,
  }) async {
    try {
      final Map<String, dynamic> payload = {};
      if (name != null) payload['name'] = name;
      if (deliveryAddress != null) payload['deliveryAddress'] = deliveryAddress;
      if (nearestLandmark != null) payload['nearestLandmark'] = nearestLandmark;
      if (locationId != null) payload['locationId'] = locationId;

      final response = await http.patch(
        Uri.parse('$baseUrl/v1/auth/profile'),
        headers: _headers(token),
        body: jsonEncode(payload),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception(_extractErrorMessage(response.body, 'Failed to update profile'));
      }
    } catch (e) {
      rethrow;
    }
  }

  // Get customer profile
  static Future<Map<String, dynamic>> getCustomerProfile(String token) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/auth/me'),
        headers: _headers(token),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception(_extractErrorMessage(response.body, 'Failed to load profile'));
      }
    } catch (e) {
      rethrow;
    }
  }

  // Get active brands for a location
  static Future<List<Map<String, dynamic>>> getBrands(String locationId, [String? token]) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/brands?location=$locationId'),
        headers: _headers(token),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final List data = body['data'] ?? [];
        final mapped = data.map((b) {
          final map = Map<String, dynamic>.from(b);
          map['imageUrl'] = _normalizeImageUrl(map['imageUrl']);
          return map;
        }).toList();
        return mapped;
      } else {
        throw Exception('Failed to load brands');
      }
    } catch (e) {
      rethrow;
    }
  }

  // Get active categories for a location
  static Future<List<Map<String, dynamic>>> getCategories(String locationId, [String? token]) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/categories?location=$locationId'),
        headers: _headers(token),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final List data = body['data'] ?? [];
        final mapped = data.map((c) {
          final map = Map<String, dynamic>.from(c);
          map['imageUrl'] = _normalizeImageUrl(map['imageUrl']);
          return map;
        }).toList();
        return mapped;
      } else {
        throw Exception('Failed to load categories');
      }
    } catch (e) {
      rethrow;
    }
  }

  // Get products filtered by location and optionally category
  static Future<List<Map<String, dynamic>>> getProducts({
    required String locationId,
    String? token,
    String? categoryId,
    String? search,
  }) async {
    try {
      String url = '$baseUrl/v1/products?location=$locationId';
      if (categoryId != null && categoryId.isNotEmpty && categoryId != 'all') {
        url += '&category=$categoryId';
      }
      if (search != null && search.isNotEmpty) {
        url += '&search=${Uri.encodeComponent(search)}';
      }
      final response = await http.get(
        Uri.parse(url),
        headers: _headers(token),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final List data = body['data'] ?? [];
        final mapped = data.map((p) {
          final map = Map<String, dynamic>.from(p);
          map['imageUrl'] = _normalizeImageUrl(map['imageUrl']);
          return map;
        }).toList();
        return mapped;
      } else {
        throw Exception('Failed to load products');
      }
    } catch (e) {
      rethrow;
    }
  }

  // Get active offers for location
  static Future<List<Map<String, dynamic>>> getOffers(String locationId, [String? token]) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/offers?location=$locationId'),
        headers: _headers(token),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final List data = body['data'] ?? [];
        final mapped = data.map((o) {
          final map = Map<String, dynamic>.from(o);
          if (map['bannerImageUrl'] != null && map['bannerImageUrl'].toString().isNotEmpty) {
            map['bannerImageUrl'] = _normalizeImageUrl(map['bannerImageUrl']);
          }
          return map;
        }).toList();
        return mapped;
      } else {
        throw Exception('Failed to load offers');
      }
    } catch (e) {
      rethrow;
    }
  }

  // Get delivery time slots for a location
  static Future<List<Map<String, dynamic>>> getDeliveryTimes(String locationId, String token) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/delivery-times?location=$locationId'),
        headers: _headers(token),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final List data = body['data'] ?? [];
        return data.cast<Map<String, dynamic>>();
      } else {
        throw Exception('Failed to load delivery times');
      }
    } catch (e) {
      rethrow;
    }
  }

  // Get cart recommendations
  static Future<List<Map<String, dynamic>>> getCartRecommendations({
    required String token,
    required String cartProductIds,
  }) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/cart/recommendations?cartProductIds=$cartProductIds'),
        headers: _headers(token),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final List data = body['recommendations'] ?? [];
        final mapped = data.map((p) {
          final map = Map<String, dynamic>.from(p);
          map['imageUrl'] = _normalizeImageUrl(map['imageUrl']);
          return map;
        }).toList();
        return mapped;
      } else {
        throw Exception('Failed to load recommendations');
      }
    } catch (e) {
      rethrow;
    }
  }

  // Get active membership of customer
  static Future<Map<String, dynamic>?> getActiveMembership(String token) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/memberships/my-active'),
        headers: _headers(token),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        return null;
      }
    } catch (e) {
      debugPrint('Error getting active membership: $e');
      return null;
    }
  }

  // Place a new order
  static Future<Map<String, dynamic>> placeOrder({
    required String token,
    required List<Map<String, dynamic>> items,
    required String deliveryDate,
    required String deliveryTimeId,
    required String paymentMethod,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/v1/orders'),
        headers: _headers(token),
        body: jsonEncode({
          'items': items,
          'deliveryDate': deliveryDate,
          'deliveryTimeId': deliveryTimeId,
          'paymentMethod': paymentMethod == 'UPI' ? 'Gpay' : paymentMethod,
        }),
      );
      if (response.statusCode == 201) {
        return jsonDecode(response.body);
      } else {
        throw Exception(_extractErrorMessage(response.body, 'Failed to place order'));
      }
    } catch (e) {
      rethrow;
    }
  }

  // Cancel an unconfirmed order
  static Future<Map<String, dynamic>> cancelOrder(String token, String orderId, [String reason = 'Customer cancelled']) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/v1/orders/$orderId/cancel'),
        headers: _headers(token),
        body: jsonEncode({
          'reason': reason,
        }),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception(_extractErrorMessage(response.body, 'Failed to cancel order'));
      }
    } catch (e) {
      rethrow;
    }
  }

  // Get orders list
  static Future<List<Map<String, dynamic>>> getOrders(String token) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/orders'),
        headers: _headers(token),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final List data = body['data'] ?? [];
        return data.cast<Map<String, dynamic>>();
      } else {
        throw Exception('Failed to load orders');
      }
    } catch (e) {
      rethrow;
    }
  }

  // Get order details by ID
  static Future<Map<String, dynamic>> getOrderById(String token, String orderId) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/orders/$orderId'),
        headers: _headers(token),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception('Failed to load order details');
      }
    } catch (e) {
      rethrow;
    }
  }

  // Get invoice PDF download URL
  static String getInvoiceUrl(String orderId, String? token) {
    if (token != null && token.isNotEmpty) {
      return '$baseUrl/v1/orders/$orderId/invoice?token=$token';
    }
    return '$baseUrl/v1/orders/$orderId/invoice';
  }

  // Get notifications for authenticated customer
  static Future<List<Map<String, dynamic>>> getNotifications(String token) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/v1/notifications'),
        headers: _headers(token),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final List data = body['data'] ?? [];
        return data.cast<Map<String, dynamic>>();
      } else {
        throw Exception('Failed to load notifications: ${response.body}');
      }
    } catch (e) {
      rethrow;
    }
  }

  // Mark a notification as read
  static Future<void> markNotificationAsRead(String token, String notificationId) async {
    try {
      final response = await http.patch(
        Uri.parse('$baseUrl/v1/notifications/$notificationId/read'),
        headers: _headers(token),
      );
      if (response.statusCode != 200) {
        debugPrint('Failed to mark notification read');
      }
    } catch (e) {
      debugPrint('Error marking notification read: $e');
    }
  }
}
