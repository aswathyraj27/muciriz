import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../models/types.dart';
import '../state/auth_notifier.dart';
import '../state/cart_notifier.dart';
import '../utils/api_service.dart';
import '../utils/ui_helpers.dart';

class CartCheckoutScreen extends StatefulWidget {
  const CartCheckoutScreen({super.key});

  @override
  State<CartCheckoutScreen> createState() => _CartCheckoutScreenState();
}

class _CartCheckoutScreenState extends State<CartCheckoutScreen> {
  int _selectedDateIndex = 0; // 0: Today, 1: Tomorrow, 2: Custom Picked Date
  DateTime? _customPickedDate;
  bool _isExpressDelivery = false;
  bool _isPlacingOrder = false;

  late List<Map<String, dynamic>> _deliveryDates;
  List<Map<String, dynamic>> _deliveryTimes = [];
  bool _isLoadingSlots = true;
  String? _selectedSlotId;
  String _selectedPaymentMethod = 'UPI';

  List<Product> _recommendations = [];
  bool _isLoadingRecommendations = false;
  String? _recommendationsError;
  List<String> _prevCartIds = [];
  CartNotifier? _cartNotifier;
  final ScrollController _recommendationsScrollController = ScrollController();
  Timer? _recommendationsScrollTimer;

  Map<String, dynamic>? _activeMembership;
  bool _isLoadingMembership = false;
  bool _hasLoadedMembership = false;

  @override
  void initState() {
    super.initState();
    _deliveryDates = _generateDeliveryDates();
    _loadDeliveryTimes();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final cart = Provider.of<CartNotifier>(context);
    if (_cartNotifier != cart) {
      _cartNotifier?.removeListener(_onCartChanged);
      _cartNotifier = cart;
      _cartNotifier?.addListener(_onCartChanged);
      // Fetch initial recommendations
      _onCartChanged();
    }
    if (!_hasLoadedMembership) {
      _hasLoadedMembership = true;
      _loadActiveMembership();
    }
  }

  Future<void> _loadActiveMembership() async {
    final auth = context.read<AuthNotifier>();
    if (auth.token == null || auth.token!.isEmpty) return;
    setState(() => _isLoadingMembership = true);
    try {
      final res = await ApiService.getActiveMembership(auth.token!);
      if (res != null && res['active'] == true) {
        setState(() {
          _activeMembership = res['membership'];
        });
      } else {
        setState(() {
          _activeMembership = null;
        });
      }
    } catch (e) {
      debugPrint('Failed to load active membership: $e');
    } finally {
      setState(() => _isLoadingMembership = false);
    }
  }

  @override
  void dispose() {
    _cartNotifier?.removeListener(_onCartChanged);
    _recommendationsScrollTimer?.cancel();
    _recommendationsScrollController.dispose();
    super.dispose();
  }

  void _onCartChanged() {
    if (mounted) {
      _loadRecommendations();
    }
  }

  void _startRecommendationsAutoScroll() {
    _recommendationsScrollTimer?.cancel();
    if (_recommendations.isEmpty) return;
    _recommendationsScrollTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (_recommendationsScrollController.hasClients) {
        final maxScroll = _recommendationsScrollController.position.maxScrollExtent;
        final currentScroll = _recommendationsScrollController.offset;
        
        if (maxScroll <= 0) return;
        
        // Item card width (260) + margin (12) = 272
        double nextScroll = currentScroll + 272.0;
        
        if (nextScroll >= maxScroll + 10) {
          nextScroll = 0.0;
        }
        
        _recommendationsScrollController.animateTo(
          nextScroll,
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  Future<void> _loadRecommendations() async {
    final cart = context.read<CartNotifier>();
    final auth = context.read<AuthNotifier>();
    if (auth.token == null || auth.token!.isEmpty || cart.items.isEmpty) {
      _recommendationsScrollTimer?.cancel();
      if (mounted) {
        setState(() {
          _recommendations = [];
        });
      }
      return;
    }

    final currentIds = cart.items.map((item) => item.product.id).toList();
    currentIds.sort();
    if (listEquals(currentIds, _prevCartIds)) {
      return;
    }
    _prevCartIds = currentIds;

    setState(() {
      _isLoadingRecommendations = true;
      _recommendationsError = null;
    });

    try {
      final idsParam = cart.items.map((item) => item.product.id).join(',');
      final recsData = await ApiService.getCartRecommendations(
        token: auth.token!,
        cartProductIds: idsParam,
      );

      final List<Product> loadedRecs = recsData.map((p) {
        return Product(
          id: p['id'],
          name: p['name'],
          subName: p['subName'],
          price: (p['price'] as num).toDouble(),
          basePrice: p['basePrice'] != null ? (p['basePrice'] as num).toDouble() : null,
          weight: p['weight'] != null
              ? p['weight'].toString()
              : '${p['netWeight'] ?? 250}${p['weightUnit'] ?? 'g'}',
          image: p['imageUrl'] ?? 'https://via.placeholder.com/150',
          category: p['categoryId'] ?? '',
          inStock: (p['isActive'] ?? true) && (() {
            final stockData = p['stock'];
            if (stockData is Map) {
              if (stockData.containsKey('count')) {
                return (stockData['count'] as num) > 0;
              }
              if (stockData.containsKey(auth.selectedLocationId)) {
                final locStock = stockData[auth.selectedLocationId];
                if (locStock is Map && locStock.containsKey('count')) {
                  return (locStock['count'] as num) > 0;
                }
              }
            }
            return true;
          }()),
          sourcingDetails: p['sourcingDetails'] != null
              ? List<String>.from(p['sourcingDetails'])
              : null,
          netWeight: p['netWeight'] != null ? (p['netWeight'] as num).toDouble() : null,
          grossWeight: p['grossWeight'] != null ? (p['grossWeight'] as num).toDouble() : null,
          weightUnit: p['weightUnit']?.toString(),
          gstApplicable: p['gstApplicable'] != null
              ? (p['gstApplicable'] is bool ? p['gstApplicable'] : p['gstApplicable'].toString().toLowerCase() == 'true')
              : null,
          gstPercent: p['gstPercent'] != null ? int.tryParse(p['gstPercent'].toString()) : null,
          brandId: p['brandId'],
        );
      }).toList();

      if (!mounted) return;
      setState(() {
        _recommendations = loadedRecs;
        _isLoadingRecommendations = false;
      });
      _startRecommendationsAutoScroll();
    } catch (e) {
      debugPrint('Failed to load cart recommendations: $e');
      if (!mounted) return;
      setState(() {
        _isLoadingRecommendations = false;
        _recommendationsError = e.toString();
      });
    }
  }

  List<Map<String, dynamic>> _generateDeliveryDates() {
    final list = <Map<String, dynamic>>[];
    final now = DateTime.now();
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    // Box 1: Today (Index 0)
    final todayStr = '${now.day} ${months[now.month - 1]}';
    final todayApi = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    list.add({
      'isToday': true,
      'isTomorrow': false,
      'day': 'Today',
      'date': todayStr,
      'apiDate': todayApi,
      'dateTime': now,
    });

    // Box 2: Tomorrow (Index 1)
    final tmw = now.add(const Duration(days: 1));
    final tmwStr = '${tmw.day} ${months[tmw.month - 1]}';
    final tmwApi = '${tmw.year}-${tmw.month.toString().padLeft(2, '0')}-${tmw.day.toString().padLeft(2, '0')}';
    list.add({
      'isToday': false,
      'isTomorrow': true,
      'day': 'Tomorrow',
      'date': tmwStr,
      'apiDate': tmwApi,
      'dateTime': tmw,
    });

    // Box 3: Custom Picked Date or Placeholder (Index 2)
    if (_customPickedDate != null) {
      final dt = _customPickedDate!;
      final dayLabel = weekdays[dt.weekday - 1];
      final dateStr = '${dt.day} ${months[dt.month - 1]}';
      final apiDate = '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
      list.add({
        'isToday': false,
        'isTomorrow': false,
        'day': dayLabel,
        'date': dateStr,
        'apiDate': apiDate,
        'dateTime': dt,
      });
    } else {
      list.add({
        'isToday': false,
        'isTomorrow': false,
        'day': 'Pick Date',
        'date': 'Calendar',
        'apiDate': '',
        'dateTime': null,
      });
    }

    return list;
  }

  Future<void> _pickCustomDate() async {
    final now = DateTime.now();
    final initialDate = _customPickedDate ?? now.add(const Duration(days: 2));
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate.isBefore(now) ? now : initialDate,
      firstDate: now,
      lastDate: now.add(const Duration(days: 30)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF00626a),
              onPrimary: Colors.white,
              onSurface: Color(0xFF1a1c1c),
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      if (!mounted) return;
      setState(() {
        _customPickedDate = picked;
        _deliveryDates = _generateDeliveryDates();
        _selectedDateIndex = 2; // Select Box 3 (Custom Date)
        _updateSelectedSlotForCurrentDate();
      });
    }
  }

  Future<void> _loadDeliveryTimes() async {
    final auth = context.read<AuthNotifier>();
    if (auth.token == null || auth.token!.isEmpty) {
      setState(() {
        _isLoadingSlots = false;
      });
      return;
    }
    try {
      final slots = await ApiService.getDeliveryTimes(auth.selectedLocationId, auth.token!);
      final loaded = slots.where((s) => s['isActive'] == true).toList();

      // Ensure Express slot exists in list
      final hasExpress = loaded.any((s) => (s['label'] ?? '').toString().contains('Express') || s['isExpress'] == true);
      if (!hasExpress) {
        loaded.insert(0, {
          'id': '3e08be11-4743-4b48-ae1c-8806e126ea0a',
          'label': 'Express (60 min)',
          'startTime': 'Immediate',
          'endTime': '60 min',
          'isExpress': true,
          'isActive': true,
        });
      }

      if (!mounted) return;
      setState(() {
        _deliveryTimes = loaded;
        _updateSelectedSlotForCurrentDate();
        _isLoadingSlots = false;
      });
    } catch (e) {
      debugPrint('Failed to load slots: $e');
      if (!mounted) return;
      setState(() {
        _isLoadingSlots = false;
      });
    }
  }

  /// Checks if Express Delivery is allowed right now:
  /// - Only for same-day delivery ("Today")
  /// - Between 8:00 AM (08:00) and 7:00 PM (19:00)
  bool _isExpressAvailable() {
    if (_selectedDateIndex >= _deliveryDates.length) return false;
    final isToday = _deliveryDates[_selectedDateIndex]['isToday'] == true;
    if (!isToday) return false;

    final now = DateTime.now();
    final currentMinutes = now.hour * 60 + now.minute;
    const startMinutes = 8 * 60; // 8:00 AM (480)
    const endMinutes = 19 * 60; // 7:00 PM (1140)

    return currentMinutes >= startMinutes && currentMinutes < endMinutes;
  }

  /// Filter out slots that are in the past or current time for "Today"
  List<Map<String, dynamic>> _getFilteredSlots() {
    if (_selectedDateIndex >= _deliveryDates.length) return _deliveryTimes;
    final isToday = _deliveryDates[_selectedDateIndex]['isToday'] == true;

    final now = DateTime.now();
    final currentHour = now.hour;
    final expressAvailable = _isExpressAvailable();

    return _deliveryTimes.where((slot) {
      final isExpress = slot['isExpress'] == true ||
          (slot['label'] ?? '').toString().contains('Express');

      // Express delivery is only available for Today between 8 AM and 7 PM
      if (isExpress) {
        return expressAvailable;
      }

      if (!isToday) {
        return true;
      }

      final label = (slot['label'] ?? '').toString();
      final startTimeStr = (slot['startTime'] ?? '').toString();

      int slotStartHour = 0;

      if (startTimeStr.isNotEmpty) {
        slotStartHour = _parseHourFromString(startTimeStr);
      } else if (label.isNotEmpty) {
        final parts = label.split('-');
        if (parts.isNotEmpty) {
          slotStartHour = _parseHourFromString(parts[0]);
        }
      }

      // Past time or current hour/slot cannot be selected for today
      // Slot must start strictly AFTER current hour
      return slotStartHour > currentHour;
    }).toList();
  }

  int _parseHourFromString(String text) {
    text = text.trim().toUpperCase();
    final isPM = text.contains('PM');
    final isAM = text.contains('AM');

    final clean = text.replaceAll('AM', '').replaceAll('PM', '').trim();
    final parts = clean.split(':');
    int hour = int.tryParse(parts[0]) ?? 0;

    if (isPM && hour < 12) {
      hour += 12;
    } else if (isAM && hour == 12) {
      hour = 0;
    }
    return hour;
  }

  void _updateSelectedSlotForCurrentDate() {
    final availableSlots = _getFilteredSlots();
    if (availableSlots.isNotEmpty) {
      if (_selectedSlotId == null || !availableSlots.any((s) => s['id'] == _selectedSlotId)) {
        _selectedSlotId = availableSlots.first['id'];
      }
    } else {
      _selectedSlotId = null;
    }

    _syncExpressState();
  }

  void _syncExpressState() {
    if (_selectedSlotId == null) {
      _isExpressDelivery = false;
      return;
    }
    final selectedSlot = _deliveryTimes.firstWhere(
      (s) => s['id'] == _selectedSlotId,
      orElse: () => {},
    );
    final isExpress = selectedSlot['isExpress'] == true ||
        (selectedSlot['label'] ?? '').toString().contains('Express');

    _isExpressDelivery = isExpress && _isExpressAvailable();
  }

  Future<void> _submitOrder() async {
    final cart = context.read<CartNotifier>();
    final auth = context.read<AuthNotifier>();
    if (cart.items.isEmpty) return;
    if (auth.token == null || auth.token!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please log in to place an order')),
      );
      return;
    }

    final availableSlots = _getFilteredSlots();
    if (_selectedSlotId == null || availableSlots.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a valid future delivery slot')),
      );
      return;
    }

    if (_isExpressDelivery && !_isExpressAvailable()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Express Delivery is only available between 8:00 AM and 7:00 PM')),
      );
      return;
    }

    setState(() => _isPlacingOrder = true);

    try {
      final itemsPayload = cart.items.map((item) => {
        'productId': item.product.id,
        'quantity': item.quantity,
      }).toList();

      final selectedDateObj = _deliveryDates[_selectedDateIndex];
      String apiDate = selectedDateObj['apiDate'] as String;
      if (apiDate.isEmpty) {
        final now = DateTime.now();
        apiDate = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      }

      final res = await ApiService.placeOrder(
        token: auth.token!,
        items: itemsPayload,
        deliveryDate: apiDate,
        deliveryTimeId: _selectedSlotId!,
        paymentMethod: _selectedPaymentMethod,
      );

      // Clear local cart
      cart.clearAll();

      if (!mounted) return;
      setState(() => _isPlacingOrder = false);

      final orderId = res['id'] ?? '';
      context.go('/cart/confirmation?orderId=$orderId');
    } catch (e) {
      if (mounted) {
        setState(() => _isPlacingOrder = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', ''),
                style: GoogleFonts.hankenGrotesk(fontWeight: FontWeight.w600)),
            backgroundColor: Colors.red.shade800,
          ),
        );
      }
    }
  }



  Widget _slotSelector() {
    if (_isLoadingSlots) {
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

    final availableSlots = _getFilteredSlots();

    if (availableSlots.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.amber.shade50,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.amber.shade300),
        ),
        child: Row(
          children: [
            Icon(LucideIcons.clock, color: Colors.amber.shade900, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'No remaining delivery slots available for Today. Please select Tomorrow or another date.',
                style: GoogleFonts.hankenGrotesk(
                  fontSize: 12,
                  color: Colors.amber.shade900,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFEEEEEE)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: availableSlots.any((s) => s['id'] == _selectedSlotId)
              ? _selectedSlotId
              : availableSlots.first['id'],
          isExpanded: true,
          icon: const Icon(LucideIcons.chevronDown, size: 16),
          items: availableSlots.map((slot) {
            final startTime = slot['startTime'] ?? '';
            final endTime = slot['endTime'] ?? '';
            final label = slot['label'] ?? '';
            String display = '';
            if (slot['isExpress'] == true || label.contains('Express')) {
              display = '⚡ Express (60 min) (+₹50)';
            } else if (label.isNotEmpty) {
              display = '$startTime - $endTime ($label)';
            } else {
              display = '$startTime - $endTime';
            }
            return DropdownMenuItem<String>(
              value: slot['id'],
              child: Text(display,
                  style: GoogleFonts.hankenGrotesk(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1a1c1c))),
            );
          }).toList(),
          onChanged: (value) {
            if (value != null) {
              setState(() {
                _selectedSlotId = value;
                _syncExpressState();
              });
            }
          },
        ),
      ),
    );
  }

  Widget _buildDateBox(int index) {
    final isSelected = _selectedDateIndex == index;
    final isBox3 = index == 2;
    final boxData = _deliveryDates[index];

    final dayText = boxData['day'] as String;
    final dateText = boxData['date'] as String;
    final hasCustomDate = _customPickedDate != null;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (isBox3) {
            _pickCustomDate();
          } else {
            setState(() {
              _selectedDateIndex = index;
              _updateSelectedSlotForCurrentDate();
            });
          }
        },
        child: Container(
          height: 72,
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF00626a) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? Colors.transparent : const Color(0xFFEEEEEE),
              width: 1.0,
            ),
          ),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isBox3 && !hasCustomDate) ...[
                Icon(
                  LucideIcons.calendar,
                  size: 18,
                  color: isSelected ? Colors.white : const Color(0xFF00626a),
                ),
                const SizedBox(height: 4),
                Text(
                  'Pick Date',
                  style: GoogleFonts.hankenGrotesk(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: isSelected ? Colors.white : const Color(0xFF00626a),
                  ),
                ),
              ] else ...[
                if (isBox3 && hasCustomDate)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        LucideIcons.calendar,
                        size: 12,
                        color: isSelected ? Colors.white : const Color(0xFF00626a),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        dayText,
                        style: GoogleFonts.hankenGrotesk(
                          fontSize: 11,
                          fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                          color: isSelected ? Colors.white : const Color(0xFF5E5E5E),
                        ),
                      ),
                    ],
                  )
                else
                  Text(
                    dayText,
                    style: GoogleFonts.hankenGrotesk(
                      fontSize: 11,
                      fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                      color: isSelected ? Colors.white : const Color(0xFF5E5E5E),
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  dateText,
                  style: GoogleFonts.hankenGrotesk(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: isSelected ? Colors.white : const Color(0xFF1a1c1c),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartNotifier>();
    final auth = context.watch<AuthNotifier>();
    final rawSubtotal = cart.subtotal;
    const offerDiscount = 0.0; // Dynamic offer discount if applicable

    double membershipDiscount = 0.0;
    if (_activeMembership != null) {
      final List<dynamic> allowedBrands = _activeMembership!['brands'] ?? [];
      final double discountPercent = (_activeMembership!['discountPercent'] as num?)?.toDouble() ?? 5.0;
      final double maxDiscount = (_activeMembership!['maxDiscount'] as num?)?.toDouble() ?? 0.0;
      final double discountEarned = (_activeMembership!['discountEarned'] as num?)?.toDouble() ?? 0.0;
      final double remainingLimit = maxDiscount - discountEarned;

      for (final item in cart.items) {
        if (item.product.brandId != null && allowedBrands.contains(item.product.brandId)) {
          final double itemTotal = item.product.price * item.quantity;
          final double itemDiscount = itemTotal * (discountPercent / 100.0);
          membershipDiscount += itemDiscount;
        }
      }

      if (membershipDiscount > remainingLimit) {
        membershipDiscount = remainingLimit;
      }
    }

    final totalPayableInclusive = rawSubtotal - offerDiscount - membershipDiscount;

    double calculatedTaxes = 0.0;
    for (final item in cart.items) {
      final double lineTotal = item.product.price * item.quantity;
      final isGstApplicable = item.product.gstApplicable ?? true;
      final gstPercent = isGstApplicable ? (item.product.gstPercent?.toDouble() ?? 5.0) : 0.0;

      if (gstPercent > 0) {
        final double gstFactor = 1.0 + (gstPercent / 100.0);
        calculatedTaxes += lineTotal - (lineTotal / gstFactor);
      }
    }

    final double totalDiscount = offerDiscount + membershipDiscount;
    if (rawSubtotal > 0 && totalDiscount > 0) {
      final double discountRatio = totalPayableInclusive / rawSubtotal;
      calculatedTaxes = calculatedTaxes * discountRatio;
    }

    final subtotal = rawSubtotal - offerDiscount;
    final extraAmount = _isExpressDelivery ? 50.0 : 0.0;
    final totalPayable = totalPayableInclusive + extraAmount;

    if (cart.items.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          title: Text('Your Cart',
              style: GoogleFonts.hankenGrotesk(
                  color: const Color(0xFF1a1c1c),
                  fontWeight: FontWeight.w900)),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: const Color(0xFF00626a).withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(LucideIcons.shoppingBag,
                    color: Color(0xFF00626a), size: 54),
              ),
              const SizedBox(height: 24),
              Text('Your cart is empty',
                  style: GoogleFonts.hankenGrotesk(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF1a1c1c))),
              const SizedBox(height: 8),
              Text('Add delicious fresh items to your list to get started.',
                  style: GoogleFonts.hankenGrotesk(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF5E5E5E))),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => context.go('/home'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00626a),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                ),
                child: Text('Start Shopping',
                    style:
                        GoogleFonts.hankenGrotesk(fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        title: Text('Review Order',
            style: GoogleFonts.hankenGrotesk(
                color: const Color(0xFF1a1c1c),
                fontWeight: FontWeight.w900,
                fontSize: 18)),
      ),
      body: SafeArea(
        child: _isPlacingOrder
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CircularProgressIndicator(
                        valueColor:
                            AlwaysStoppedAnimation<Color>(Color(0xFF00626a))),
                    const SizedBox(height: 24),
                    Text('Locking in Freshness...',
                        style: GoogleFonts.hankenGrotesk(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF1a1c1c))),
                  ],
                ),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Selected Items',
                        style: GoogleFonts.hankenGrotesk(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF1a1c1c))),
                    const SizedBox(height: 10),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFEEEEEE)),
                      ),
                      child: ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: cart.items.length,
                        separatorBuilder: (c, i) => const Divider(
                            height: 1, color: Color(0xFFEEEEEE)),
                        itemBuilder: (context, index) {
                          final item = cart.items[index];
                          return Padding(
                            padding: const EdgeInsets.all(14.0),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: item.product.image.startsWith('http')
                                      ? Image.network(
                                          item.product.image,
                                          width: 54,
                                          height: 54,
                                          fit: BoxFit.cover,
                                          errorBuilder: (context, error, stackTrace) {
                                            return Container(
                                              width: 54,
                                              height: 54,
                                              color: const Color(0xFFF3F3F3),
                                              child: const Center(
                                                child: Icon(
                                                  Icons.broken_image_outlined,
                                                  color: Color(0xFFBDC9CA),
                                                  size: 20,
                                                ),
                                              ),
                                            );
                                          },
                                        )
                                      : Image.asset(item.product.image, width: 54, height: 54, fit: BoxFit.cover),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(item.product.name,
                                          style: GoogleFonts.hankenGrotesk(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                              color: const Color(0xFF1a1c1c))),
                                      const SizedBox(height: 2),
                                      if (item.product.netWeight != null && item.product.grossWeight != null)
                                        Text(
                                            '₹${item.product.price.toStringAsFixed(0)} (Net: ${item.product.netWeight!.toStringAsFixed(0)}${item.product.weightUnit ?? 'g'} | Gross: ${item.product.grossWeight!.toStringAsFixed(0)}${item.product.weightUnit ?? 'g'})',
                                            style: GoogleFonts.hankenGrotesk(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: const Color(0xFF5E5E5E)))
                                      else
                                        Text(
                                            '₹${item.product.price.toStringAsFixed(0)} / ${item.product.weight}',
                                            style: GoogleFonts.hankenGrotesk(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: const Color(0xFF5E5E5E))),
                                    ],
                                  ),
                                ),
                                Row(
                                  children: [
                                    IconButton(
                                      icon: const Icon(LucideIcons.minusCircle,
                                          size: 20, color: Color(0xFF00626a)),
                                      onPressed: () =>
                                          cart.removeItem(item.product),
                                    ),
                                    Text('${item.quantity}',
                                        style: GoogleFonts.hankenGrotesk(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800)),
                                    IconButton(
                                      icon: const Icon(LucideIcons.plusCircle,
                                          size: 20, color: Color(0xFF00626a)),
                                      onPressed: () =>
                                          cart.addItem(item.product),
                                    ),
                                  ],
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '₹${(item.product.price * item.quantity).toStringAsFixed(0)}',
                                      style: GoogleFonts.hankenGrotesk(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w900,
                                        color: const Color(0xFF1a1c1c),
                                      ),
                                    ),
                                    Text(
                                      '(Incl. Tax)',
                                      style: GoogleFonts.hankenGrotesk(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w500,
                                        color: const Color(0xFF5E5E5E),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 24),
                    _buildRecommendationsSection(cart),
                    Text('Delivery Address',
                        style: GoogleFonts.hankenGrotesk(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF1a1c1c))),
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFEEEEEE)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(LucideIcons.mapPin, color: Color(0xFF00626a), size: 16),
                              const SizedBox(width: 8),
                              Text(auth.userName.isEmpty ? 'Customer' : auth.userName,
                                  style: GoogleFonts.hankenGrotesk(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF1a1c1c))),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            auth.deliveryAddress.isEmpty 
                                ? 'No address saved.' 
                                : '${auth.deliveryAddress}, Near ${auth.nearestLandmark}',
                            style: GoogleFonts.hankenGrotesk(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFF5E5E5E)),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            auth.userPhone,
                            style: GoogleFonts.hankenGrotesk(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF6E797A)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Delivery Slot Schedule Section - FIXED 3 BOXES
                    Text('Delivery Slot Schedule',
                        style: GoogleFonts.hankenGrotesk(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF1a1c1c))),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _buildDateBox(0), // Today
                        const SizedBox(width: 10),
                        _buildDateBox(1), // Tomorrow
                        const SizedBox(width: 10),
                        _buildDateBox(2), // Pick Date (Single 3rd Box)
                      ],
                    ),
                    const SizedBox(height: 14),
                    _slotSelector(),
                    const SizedBox(height: 14),

                    // Express Delivery Read-Only Indicator Card
                    Builder(builder: (context) {
                      final expressAvailable = _isExpressAvailable();
                      final isToday = _selectedDateIndex < _deliveryDates.length &&
                          _deliveryDates[_selectedDateIndex]['isToday'] == true;

                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: _isExpressDelivery
                              ? const Color(0xFF00626a).withValues(alpha: 0.08)
                              : (expressAvailable ? Colors.white : Colors.grey.shade50),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _isExpressDelivery
                                ? const Color(0xFF00626a)
                                : (expressAvailable ? const Color(0xFFEEEEEE) : Colors.grey.shade300),
                            width: _isExpressDelivery ? 1.5 : 1.0,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: SizedBox(
                                width: 20,
                                height: 20,
                                child: IgnorePointer(
                                  child: Checkbox(
                                    value: _isExpressDelivery,
                                    activeColor: const Color(0xFF00626a),
                                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    visualDensity: VisualDensity.compact,
                                    onChanged: null, // Locked: cannot be toggled directly by user
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: [
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            _isExpressDelivery
                                                ? LucideIcons.zap
                                                : (expressAvailable ? LucideIcons.zap : LucideIcons.clock),
                                            size: 15,
                                            color: _isExpressDelivery
                                                ? const Color(0xFF00626a)
                                                : (expressAvailable ? Colors.grey.shade600 : Colors.grey.shade500),
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            'Express Delivery (60 min)',
                                            style: GoogleFonts.hankenGrotesk(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                              color: _isExpressDelivery
                                                  ? const Color(0xFF1a1c1c)
                                                  : (expressAvailable ? Colors.grey.shade700 : Colors.grey.shade500),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (!expressAvailable)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Colors.amber.shade100,
                                            borderRadius: BorderRadius.circular(6),
                                            border: Border.all(color: Colors.amber.shade300, width: 0.5),
                                          ),
                                          child: Text(
                                            '8 AM - 7 PM only',
                                            style: GoogleFonts.hankenGrotesk(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.amber.shade900,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    _isExpressDelivery
                                        ? 'Express delivery active (+₹50 extra charge)'
                                        : (!isToday
                                            ? 'Express delivery is only available for Today\'s orders between 8:00 AM and 7:00 PM.'
                                            : (!expressAvailable
                                                ? 'Express delivery is closed. Available between 8:00 AM and 7:00 PM only.'
                                                : 'Express delivery has an extra amount of ₹50. Select "Express (60 min)" slot above.')),
                                    style: GoogleFonts.hankenGrotesk(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: _isExpressDelivery
                                          ? const Color(0xFF00626a)
                                          : (expressAvailable ? const Color(0xFF5E5E5E) : Colors.grey.shade600),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '+₹50',
                              style: GoogleFonts.hankenGrotesk(
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                color: _isExpressDelivery
                                    ? const Color(0xFF00626a)
                                    : (expressAvailable ? Colors.grey.shade400 : Colors.grey.shade300),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: 24),
                    _paymentMethodSelector(),
                    const SizedBox(height: 24),

                    // Bill Summary Section
                    Text('Bill Summary',
                        style: GoogleFonts.hankenGrotesk(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF1a1c1c))),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFEEEEEE)),
                      ),
                      child: Column(
                        children: [
                          _billRow('Items Subtotal', '₹${subtotal.toStringAsFixed(2)}'),
                          if (offerDiscount > 0) ...[
                            const SizedBox(height: 8),
                            _billRow('Offer Discount', '-₹${offerDiscount.toStringAsFixed(2)}', isDiscount: true),
                          ],
                          if (membershipDiscount > 0) ...[
                            const SizedBox(height: 8),
                            _billRow('Membership Discount', '-₹${membershipDiscount.toStringAsFixed(2)}', isDiscount: true),
                          ],
                          if (_isExpressDelivery) ...[
                            const SizedBox(height: 8),
                            _billRow('Extra Charge (Express 60 min)', '₹${extraAmount.toStringAsFixed(2)}'),
                          ],
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12.0),
                            child: Divider(height: 1, color: Color(0xFFEEEEEE)),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Total Payable',
                                  style: GoogleFonts.hankenGrotesk(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w900,
                                      color: const Color(0xFF1a1c1c))),
                              Text('₹${totalPayable.toStringAsFixed(2)}',
                                  style: GoogleFonts.hankenGrotesk(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                      color: const Color(0xFF00626a))),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton(
                        onPressed: _submitOrder,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF00626a),
                          foregroundColor: Colors.white,
                          elevation: 1,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: Text('Place Order • ₹${totalPayable.toStringAsFixed(0)}',
                            style: GoogleFonts.hankenGrotesk(
                                fontSize: 15, fontWeight: FontWeight.w800)),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _billRow(String label, String value, {bool isDiscount = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: GoogleFonts.hankenGrotesk(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF5E5E5E))),
        Text(value,
            style: GoogleFonts.hankenGrotesk(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isDiscount ? const Color(0xFF00626a) : const Color(0xFF1a1c1c))),
      ],
    );
  }

  Widget _paymentMethodSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Payment Method',
            style: GoogleFonts.hankenGrotesk(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF1a1c1c))),
        const SizedBox(height: 10),
        Row(
          children: [
            _buildPaymentMethodCard('UPI', 'Pay online via UPI', LucideIcons.smartphone),
            const SizedBox(width: 12),
            _buildPaymentMethodCard('Cash', 'Pay with cash on delivery', LucideIcons.banknote),
          ],
        ),
      ],
    );
  }

  Widget _buildPaymentMethodCard(String method, String subtitle, IconData icon) {
    final isSelected = _selectedPaymentMethod == method;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedPaymentMethod = method;
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF00626a).withValues(alpha: 0.08) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? const Color(0xFF00626a) : const Color(0xFFEEEEEE),
              width: isSelected ? 1.8 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(
                    icon,
                    size: 20,
                    color: isSelected ? const Color(0xFF00626a) : Colors.grey.shade600,
                  ),
                  Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected ? const Color(0xFF00626a) : Colors.grey.shade400,
                        width: 2,
                      ),
                      color: isSelected ? const Color(0xFF00626a) : Colors.transparent,
                    ),
                    child: isSelected
                        ? const Center(
                            child: Icon(
                              Icons.check,
                              size: 10,
                              color: Colors.white,
                            ),
                          )
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                method,
                style: GoogleFonts.hankenGrotesk(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF1a1c1c),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: GoogleFonts.hankenGrotesk(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF5E5E5E),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecommendationsSection(CartNotifier cart) {
    if (_isLoadingRecommendations && _recommendations.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Recommended for You',
            style: GoogleFonts.hankenGrotesk(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF1a1c1c),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 120,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: 3,
              itemBuilder: (context, index) => Container(
                width: 200,
                margin: const EdgeInsets.only(right: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFEEEEEE)),
                ),
                child: const Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00626a)),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      );
    }

    if (_recommendations.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(LucideIcons.sparkles, color: Color(0xFF00626a), size: 18),
            const SizedBox(width: 8),
            Text(
              'Frequently Bought Together',
              style: GoogleFonts.hankenGrotesk(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF1a1c1c),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 135,
          child: ListView.builder(
            controller: _recommendationsScrollController,
            scrollDirection: Axis.horizontal,
            itemCount: _recommendations.length,
            itemBuilder: (context, index) {
              final product = _recommendations[index];
              final qty = cart.getQuantity(product.id);
              return Container(
                width: 260,
                margin: const EdgeInsets.only(right: 12),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFEEEEEE)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.01),
                      blurRadius: 6,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    // Product image
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: product.image.startsWith('http')
                          ? Image.network(
                              product.image,
                              width: 80,
                              height: 80,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return Container(
                                  width: 80,
                                  height: 80,
                                  color: const Color(0xFFF3F3F3),
                                  child: const Icon(
                                    Icons.broken_image_outlined,
                                    color: Color(0xFFBDC9CA),
                                    size: 24,
                                  ),
                                );
                              },
                            )
                          : Image.asset(product.image, width: 80, height: 80, fit: BoxFit.cover),
                    ),
                    const SizedBox(width: 10),
                    // Product Details & Action
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                product.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.hankenGrotesk(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF1a1c1c),
                                  height: 1.2,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                product.weight,
                                style: GoogleFonts.hankenGrotesk(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF6E797A),
                                ),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '₹${product.price.toStringAsFixed(0)}',
                                style: GoogleFonts.hankenGrotesk(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                  color: const Color(0xFF00626a),
                                ),
                              ),
                              if (qty > 0)
                                Container(
                                  height: 26,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF00626a),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Row(
                                    children: [
                                      IconButton(
                                        icon: const Icon(LucideIcons.minus,
                                            size: 10, color: Colors.white),
                                        onPressed: () => cart.removeItem(product),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '$qty',
                                        style: GoogleFonts.hankenGrotesk(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      IconButton(
                                        icon: const Icon(LucideIcons.plus,
                                            size: 10, color: Colors.white),
                                        onPressed: () {
                                          cart.addItem(product);
                                          UIHelpers.showProductAddedToast(context, product.name);
                                        },
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                      ),
                                    ],
                                  ),
                                )
                              else SizedBox(
                                  height: 26,
                                  child: ElevatedButton(
                                    onPressed: () {
                                      cart.addItem(product);
                                      UIHelpers.showProductAddedToast(context, product.name);
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF00626a),
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(horizontal: 10),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                    ),
                                    child: Text(
                                      'ADD',
                                      style: GoogleFonts.hankenGrotesk(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}
