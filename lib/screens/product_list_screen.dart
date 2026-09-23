import 'dart:async';
import 'dart:math';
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

class ProductListScreen extends StatefulWidget {
  final String categoryId;
  final bool showOnlyOffers;
  final String? categoryName;
  const ProductListScreen({
    super.key,
    required this.categoryId,
    this.showOnlyOffers = false,
    this.categoryName,
  });

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  late String _activeCategoryId;
  String? _categoryName;
  final Map<String, bool> _flippedCards = {};
  final Map<String, Timer> _productFlipTimers = {};
  final Map<String, bool> _restockNotified = {};
  
  List<Category> _categories = [];
  List<Product> _products = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _activeCategoryId = widget.categoryId;
    _categoryName = widget.categoryName;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = context.read<AuthNotifier>();
      _loadData(auth.selectedLocationId, _activeCategoryId);
    });
  }

  @override
  void dispose() {
    for (final timer in _productFlipTimers.values) {
      timer.cancel();
    }
    _productFlipTimers.clear();
    super.dispose();
  }

  Future<void> _loadData(String locationId, String categoryId) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final auth = context.read<AuthNotifier>();
      final token = auth.token;
      // 1. Fetch categories to populate top horizontal scroll tab if not already loaded
      if (_categories.isEmpty) {
        final catsData = await ApiService.getCategories(locationId, token);
        final List<Category> allCategories = catsData.map((c) {
          return Category(
            id: c['id'],
            name: c['name'],
            itemCount: '${c['productsCount'] ?? 0} Items',
            image: c['imageUrl'] ?? 'https://via.placeholder.com/150',
            brandId: c['brandId'],
            description: c['description'],
          );
        }).toList();

        final activeCat = allCategories.firstWhere(
          (cat) => cat.id == categoryId,
          orElse: () => Category(id: categoryId, name: _categoryName ?? '', itemCount: '', image: '', brandId: null),
        );

        _categoryName = activeCat.name;
        _categories = allCategories.where((cat) => cat.brandId == activeCat.brandId).toList();
      }

      // 2. Fetch products for this specific location and category
      final prodsData = await ApiService.getProducts(
        locationId: locationId,
        token: token,
        categoryId: categoryId,
      );

      _products = prodsData.map((p) {
        return Product(
          id: p['id'],
          name: p['name'],
          subName: p['subName'],
          price: (p['price'] as num).toDouble(),
          basePrice: p['basePrice'] != null ? (p['basePrice'] as num).toDouble() : null,
          weight: p['weight'] != null
              ? p['weight'].toString()
              : '${p['netWeight'] ?? 500}${p['weightUnit'] ?? 'g'}',
          image: p['imageUrl'] ?? 'https://via.placeholder.com/150',
          category: p['categoryId'] ?? '',
          inStock: (p['isActive'] ?? true) && (() {
            final stockData = p['stock'];
            if (stockData is Map && stockData.containsKey(locationId)) {
              final locStock = stockData[locationId];
              if (locStock is Map && locStock.containsKey('count')) {
                return (locStock['count'] as num) > 0;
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
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  void _toggleFlip(String productId) {
    setState(() {
      final isCurrentlyFlipped = _flippedCards[productId] ?? false;
      final newFlippedState = !isCurrentlyFlipped;
      _flippedCards[productId] = newFlippedState;

      _productFlipTimers[productId]?.cancel();
      _productFlipTimers.remove(productId);

      if (newFlippedState) {
        _productFlipTimers[productId] = Timer(const Duration(seconds: 6), () {
          if (mounted) {
            setState(() {
              _flippedCards[productId] = false;
              _productFlipTimers.remove(productId);
            });
          }
        });
      }
    });
  }

  void _configureRestockAlert(String productId) {
    setState(() => _restockNotified[productId] = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Restock alert configured! We will notify you at 7:00 AM.',
            style: GoogleFonts.hankenGrotesk(fontWeight: FontWeight.w600)),
        backgroundColor: const Color(0xFF00626a),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthNotifier>();
    final cart = context.watch<CartNotifier>();

    final activeCategory = _categories.firstWhere(
      (cat) => cat.id == _activeCategoryId,
      orElse: () => Category(id: _activeCategoryId, name: 'Products', itemCount: '', image: '', brandId: null),
    );

    final filteredProducts = _products;

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft, color: Color(0xFF1a1c1c)),
          onPressed: () {
            if (widget.showOnlyOffers) {
              context.go('/home');
            } else if (activeCategory.brandId != null) {
              context.go('/home/brand/${activeCategory.brandId}');
            } else {
              context.go('/home');
            }
          },
        ),
        title: Text(
            activeCategory.name + (widget.showOnlyOffers ? " (Offers)" : ""),
            style: GoogleFonts.hankenGrotesk(
                color: const Color(0xFF1a1c1c),
                fontWeight: FontWeight.w900,
                fontSize: 18)),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Top categories horizontal scroll tab bar
            if (_categories.isNotEmpty)
              Container(
                color: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                height: 64,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _categories.length,
                  separatorBuilder: (c, i) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final cat = _categories[index];
                    final isSelected = cat.id == _activeCategoryId;
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          _activeCategoryId = cat.id;
                        });
                        _loadData(auth.selectedLocationId, cat.id);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF00626a)
                              : const Color(0xFFF3F3F3),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        alignment: Alignment.center,
                        child: Text(cat.name,
                            style: GoogleFonts.hankenGrotesk(
                                fontSize: 13,
                                fontWeight: isSelected
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: isSelected
                                    ? Colors.white
                                    : const Color(0xFF5E5E5E))),
                      ),
                    );
                  },
                ),
              ),
            
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00626a)),
                      ),
                    )
                  : _errorMessage != null
                      ? Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(LucideIcons.frown, size: 48, color: Color(0xFF6E797A)),
                                const SizedBox(height: 16),
                                Text(
                                  _errorMessage!,
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.hankenGrotesk(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFFBA1A1A),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                ElevatedButton(
                                  onPressed: () => _loadData(auth.selectedLocationId, _activeCategoryId),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF00626a),
                                  ),
                                  child: const Text('Try Again'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : filteredProducts.isEmpty
                          ? Center(
                              child: Text(
                                  widget.showOnlyOffers
                                      ? 'No offer products available right now'
                                      : 'No products in this category',
                                  style: GoogleFonts.hankenGrotesk(
                                      color: const Color(0xFF5E5E5E))))
                          : GridView.builder(
                              padding: const EdgeInsets.all(16),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                crossAxisSpacing: 16,
                                mainAxisSpacing: 16,
                                childAspectRatio: 0.60,
                              ),
                              itemCount: filteredProducts.length,
                              itemBuilder: (context, index) {
                                final product = filteredProducts[index];
                                final isFlipped = _flippedCards[product.id] ?? false;
                                final qty = cart.getQuantity(product.id);
                                return _FlipCardWidget(
                                  isFlipped: isFlipped,
                                  front: _buildFrontCard(product, qty, cart),
                                  back: _buildBackCard(product),
                                );
                              },
                            ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFrontCard(Product product, int qty, CartNotifier cart) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEEEEEE)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Image Section
              Expanded(
                flex: 12,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(16)),
                        child: product.image.startsWith('http')
                            ? Image.network(
                                product.image,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return Container(
                                    color: const Color(0xFFF3F3F3),
                                    child: const Center(
                                      child: Icon(
                                        Icons.broken_image_outlined,
                                        color: Color(0xFFBDC9CA),
                                        size: 32,
                                      ),
                                    ),
                                  );
                                },
                              )
                            : Image.asset(product.image, fit: BoxFit.cover),
                      ),
                    ),
                    if (product.basePrice != null && product.basePrice! > product.price)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFBA1A1A),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '${(((product.basePrice! - product.price) / product.basePrice!) * 100).round()}% OFF',
                            style: GoogleFonts.hankenGrotesk(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              // Details Section
              Expanded(
                flex: 11,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 8.0),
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
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF1a1c1c),
                              height: 1.2,
                            ),
                          ),
                          if (product.subName != null && product.subName!.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              product.subName!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.hankenGrotesk(
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFF7E7E7E),
                              ),
                            ),
                          ],
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Price / Weight
                           Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                '₹${product.price.toStringAsFixed(0)}',
                                style: GoogleFonts.hankenGrotesk(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                  color: const Color(0xFF00626a),
                                ),
                              ),
                              if (product.basePrice != null && product.basePrice! > product.price) ...[
                                const SizedBox(width: 4),
                                Text(
                                  '₹${product.basePrice!.toStringAsFixed(0)}',
                                  style: GoogleFonts.hankenGrotesk(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: const Color(0xFF9E9E9E),
                                    decoration: TextDecoration.lineThrough,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 4),
                          if (product.netWeight != null && product.grossWeight != null)
                            Text(
                              'Net: ${product.netWeight!.toStringAsFixed(0)}${product.weightUnit ?? 'g'} | Gross: ${product.grossWeight!.toStringAsFixed(0)}${product.weightUnit ?? 'g'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.hankenGrotesk(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF6E797A),
                              ),
                            )
                          else
                            Text(
                              product.weight,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.hankenGrotesk(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF6E797A),
                              ),
                            ),
                          const SizedBox(height: 6),
                          // Button Section
                          if (!product.inStock)
                            SizedBox(
                              width: double.infinity,
                              height: 32,
                              child: OutlinedButton(
                                onPressed: () => _configureRestockAlert(product.id),
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(color: Color(0xFFBA1A1A)),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8)),
                                  padding: EdgeInsets.zero,
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      _restockNotified[product.id] == true
                                          ? LucideIcons.bellRing
                                          : LucideIcons.bell,
                                      size: 11,
                                      color: const Color(0xFFBA1A1A),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      _restockNotified[product.id] == true
                                          ? 'Active'
                                          : 'Alert',
                                      style: GoogleFonts.hankenGrotesk(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: const Color(0xFFBA1A1A),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else if (qty > 0)
                            Container(
                              height: 32,
                              decoration: BoxDecoration(
                                color: const Color(0xFF00626a),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  IconButton(
                                    icon: const Icon(LucideIcons.minus,
                                        size: 12, color: Colors.white),
                                    onPressed: () => cart.removeItem(product),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                  ),
                                  Text(
                                    '$qty',
                                    style: GoogleFonts.hankenGrotesk(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(LucideIcons.plus,
                                        size: 12, color: Colors.white),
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
                          else
                            SizedBox(
                              width: double.infinity,
                              height: 32,
                              child: ElevatedButton(
                                onPressed: () {
                                  cart.addItem(product);
                                  UIHelpers.showProductAddedToast(context, product.name);
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF00626a),
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8)),
                                  elevation: 0,
                                  padding: EdgeInsets.zero,
                                ),
                                child: Text(
                                  'ADD TO CART',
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
              ),
            ],
          ),
          Positioned(
            top: 8,
            right: 8,
            child: GestureDetector(
              onTap: () => _toggleFlip(product.id),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                    color: Colors.white, shape: BoxShape.circle),
                child: const Icon(LucideIcons.info,
                    color: Color(0xFF00626a), size: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBackCard(Product product) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEEEEEE)),
      ),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(10.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(LucideIcons.shieldCheck,
                        color: Color(0xFF00626a), size: 14),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text('Traceability & Source',
                          style: GoogleFonts.hankenGrotesk(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF1a1c1c))),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 24, right: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (product.sourcingDetails != null && product.sourcingDetails!.isNotEmpty)
                            ...product.sourcingDetails!.take(2).map(
                                  (detail) => Padding(
                                    padding: const EdgeInsets.only(bottom: 6.0),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('• ',
                                            style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                color: Color(0xFF00626a))),
                                        Expanded(
                                          child: Text(detail,
                                              style: GoogleFonts.hankenGrotesk(
                                                  fontSize: 10,
                                                  color: const Color(0xFF5E5E5E),
                                                  fontWeight: FontWeight.w500,
                                                  height: 1.2)),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                          else
                            Text(
                                'Tested strictly against 14-point purity parameters. Kept under chilled transit temperature of 2°C.',
                                style: GoogleFonts.hankenGrotesk(
                                    fontSize: 10,
                                    color: const Color(0xFF5E5E5E),
                                    fontWeight: FontWeight.w500)),
                          const SizedBox(height: 8),
                          if (product.fishermanStory != null)
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF3F3F3),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(LucideIcons.anchor,
                                          size: 10, color: Color(0xFF0e7c86)),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(product.fishermanStory!.title,
                                            style: GoogleFonts.hankenGrotesk(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                                color: const Color(0xFF00626a))),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(product.fishermanStory!.description,
                                      style: GoogleFonts.hankenGrotesk(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w500,
                                          color: const Color(0xFF5E5E5E),
                                          height: 1.2)),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            bottom: 8,
            right: 8,
            child: GestureDetector(
              onTap: () => _toggleFlip(product.id),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                    color: Colors.white, shape: BoxShape.circle),
                child: const Icon(LucideIcons.undo,
                    color: Color(0xFF00626a), size: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FlipCardWidget extends StatelessWidget {
  final bool isFlipped;
  final Widget front;
  final Widget back;

  const _FlipCardWidget({
    required this.isFlipped,
    required this.front,
    required this.back,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOut,
      tween: Tween<double>(begin: 0, end: isFlipped ? pi : 0),
      builder: (context, value, child) {
        final isBack = value >= pi / 2;
        return Transform(
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.001)
            ..rotateY(value),
          alignment: Alignment.center,
          child: isBack
              ? Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()..rotateY(pi),
                  child: back,
                )
              : front,
        );
      },
    );
  }
}
