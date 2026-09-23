import 'package:flutter/foundation.dart';
import '../models/types.dart';
import '../utils/api_service.dart';
import 'cart_notifier.dart';

class OrderNotifier extends ChangeNotifier {
  CartNotifier _cartNotifier;
  List<Order> _orders = [];
  bool _isLoading = false;
  String? _errorMessage;

  OrderNotifier(this._cartNotifier);

  void updateCart(CartNotifier cart) {
    _cartNotifier = cart;
  }

  CartNotifier get cartNotifier => _cartNotifier;

  List<Order> get orders => List.unmodifiable(_orders);
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Order? get activeOrder {
    try {
      return _orders.firstWhere(
        (o) =>
            o.status == OrderStatus.pending ||
            o.status == OrderStatus.confirmed ||
            o.status == OrderStatus.outForDelivery,
      );
    } catch (_) {
      return null;
    }
  }

  Order? getOrderById(String id) {
    try {
      return _orders.firstWhere((o) => o.id == id || o.id.replaceAll('#', '') == id.replaceAll('#', ''));
    } catch (_) {
      return null;
    }
  }

  Future<void> fetchUserOrders(String token) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final list = await ApiService.getOrders(token);
      _orders = list.map((json) => _mapJsonToOrder(json)).toList();
      _isLoading = false;
      notifyListeners();

      // Trigger background fetches for orders missing items list
      final ordersToFetch = _orders.where((o) => o.items.isEmpty).toList();
      if (ordersToFetch.isNotEmpty) {
        for (final order in ordersToFetch) {
          fetchOrderDetails(token, order.id).catchError((e) {
            debugPrint('Failed to background fetch details for order ${order.id}: $e');
            return order;
          });
        }
      }
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      _isLoading = false;
      notifyListeners();
    }
  }

  // Fetch a single order detail from API
  Future<Order> fetchOrderDetails(String token, String orderId) async {
    try {
      final json = await ApiService.getOrderById(token, orderId);
      final order = _mapJsonToOrder(json);
      
      // Update in local list if present
      final idx = _orders.indexWhere((o) => o.id == order.id || o.id == orderId);
      if (idx != -1) {
        _orders[idx] = order;
        notifyListeners();
      } else {
        _orders.insert(0, order);
        notifyListeners();
      }
      return order;
    } catch (e) {
      rethrow;
    }
  }

  // Cancel order via API
  Future<void> cancelOrder(String token, String orderId, [String reason = 'Customer cancelled']) async {
    try {
      await ApiService.cancelOrder(token, orderId, reason);
      await fetchOrderDetails(token, orderId);
    } catch (e) {
      rethrow;
    }
  }

  Order _mapJsonToOrder(Map<String, dynamic> json) {
    final String orderId = json['id'] ?? '';
    Order? existingOrder;
    try {
      existingOrder = _orders.firstWhere((o) => o.id == orderId);
    } catch (_) {}

    // Parse items
    final List rawItems = json['items'] ?? [];
    List<CartItem> items;
    if (rawItems.isEmpty && existingOrder != null && existingOrder.items.isNotEmpty) {
      items = existingOrder.items;
    } else {
      items = rawItems.map((item) {
        final prodJson = item['product'] ?? {};
        final double lineTotalVal = _parseDouble(item['lineTotalWithGst'] ?? item['lineTotal']);
        final double unitPriceVal = _parseDouble(item['unitPriceSnapshot']);
        final int discountPercentVal = (item['discountPercentSnapshot'] as num?)?.toInt() ?? 0;
        final bool isMembershipVal = item['isMembershipDiscountApplied'] == true;
        final double gstPercentVal = _parseDouble(item['gstPercentSnapshot']);

        final prod = Product(
          id: item['productId'] ?? '',
          name: item['productNameSnapshot'] ?? prodJson['name'] ?? 'Product',
          price: _parseDouble(item['unitPriceSnapshot'] ?? prodJson['price']),
          weight: (item['netWeightSnapshot'] ?? prodJson['weight'] ?? '500g').toString(),
          image: prodJson['imageUrl'] ?? 'https://via.placeholder.com/150',
          category: prodJson['categoryId'] ?? '',
          inStock: prodJson['isActive'] ?? true,
          netWeight: item['netWeightSnapshot'] != null ? _parseDouble(item['netWeightSnapshot']) : null,
          grossWeight: item['grossWeightSnapshot'] != null ? _parseDouble(item['grossWeightSnapshot']) : null,
          weightUnit: prodJson['weightUnit']?.toString(),
          brandId: prodJson['brandId'],
        );
        return CartItem(
          product: prod,
          quantity: item['quantity'] ?? 1,
          unitPrice: unitPriceVal,
          discountPercent: discountPercentVal,
          isMembershipDiscount: isMembershipVal,
          lineTotalWithGst: lineTotalVal,
          gstPercent: gstPercentVal,
        );
      }).toList();
    }

    int itemCount = 0;
    if (json['itemCount'] != null && (json['itemCount'] as num).toInt() > 0) {
      itemCount = (json['itemCount'] as num).toInt();
    } else {
      itemCount = items.fold(0, (sum, i) => sum + i.quantity);
    }

    // Parse date
    final createdAtStr = json['createdAt'] ?? '';
    final DateTime createdAt = createdAtStr.isNotEmpty
        ? DateTime.parse(createdAtStr)
        : DateTime.now();

    // Map status
    final statusStr = json['state'] ?? 'Pending';
    OrderStatus status = OrderStatus.pending;
    if (statusStr == 'OrderConfirmed') {
      status = OrderStatus.confirmed;
    } else if (statusStr == 'OutForDelivery') {
      status = OrderStatus.outForDelivery;
    } else if (statusStr == 'Delivered') {
      status = OrderStatus.delivered;
    } else if (statusStr == 'Completed') {
      status = OrderStatus.completed;
    } else if (statusStr == 'Cancelled') {
      status = OrderStatus.cancelled;
    }

    // Map PaymentMethod
    final payMethodStr = json['paymentMethodPreference'] ?? 'UPI';
    PaymentMethod paymentMethod = PaymentMethod.upi;
    if (payMethodStr == 'CashOnDelivery' || payMethodStr == 'Cash') {
      paymentMethod = PaymentMethod.cash;
    }

    final addressSnapshot = json['deliveryAddressSnapshot'] ?? '';
    final double subtotal = _parseDouble(json['subtotal']);
    final double taxes = _parseDouble(json['gstTotal']);
    final double total = _parseDouble(json['total']);
    final double discount = _parseDouble(json['discountTotal']);

    return Order(
      id: json['id'] ?? '',
      orderNumber: json['orderNumber'] ?? '',
      createdAt: createdAt,
      status: status,
      items: items,
      subtotal: subtotal,
      taxes: taxes,
      total: total,
      discount: discount,
      paymentMethod: paymentMethod,
      address: Address(
        name: json['customerName'] ?? 'Customer',
        line1: addressSnapshot,
        line2: '',
        phone: json['customerPhone'] ?? '',
      ),
      deliverySlot: DeliverySlot(
        date: json['deliveryDate'] ?? '',
        timeRange: json['deliveryTimeLabel'] ?? 'Scheduled Slot',
      ),
      itemCount: itemCount,
    );
  }

  double _parseDouble(dynamic val) {
    if (val == null) return 0.0;
    if (val is num) return val.toDouble();
    if (val is String) {
      if (val.isEmpty) return 0.0;
      return double.tryParse(val) ?? 0.0;
    }
    return 0.0;
  }
}
