import 'dart:async';
import 'dart:math' show pi;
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

class OfferDetailScreen extends StatefulWidget {
  final String offerId;
  const OfferDetailScreen({super.key, required this.offerId});

  @override
  State<OfferDetailScreen> createState() => _OfferDetailScreenState();
}

class _OfferDetailScreenState extends State<OfferDetailScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  Offer? _offer;

  List<Product> _relatedProducts = [];
  List<Category> _relatedCategories = [];
  List<Brand> _relatedBrands = [];

  final Map<String, bool> _flippedCards = {};
  final Map<String, Timer> _productFlipTimers = {};
  final Map<String, bool> _restockNotified = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadOfferDetails();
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

  Future<void> _loadOfferDetails() async {
    final auth = context.read<AuthNotifier>();
    final token = auth.token;
    final locationId = auth.selectedLocationId;

    if (token == null || token.isEmpty) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Please sign in to view offer details';
      });
      return;
    }

    if (locationId.isEmpty) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'No delivery location selected';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Fetch all required data in parallel
      final results = await Future.wait([
        ApiService.getOffers(locationId, token),
        ApiService.getCategories(locationId, token),
        ApiService.getProducts(locationId: locationId, token: token),
        ApiService.getBrands(locationId, token),
      ]);

      final List offersData = results[0];
      final List categoriesData = results[1];
      final List productsData = results[2];
      final List brandsData = results[3];

      final List<Offer> loadedOffers = offersData.map((o) {
        final endsAtStr = o['endsAt'] ?? '';
        final DateTime validUntil = endsAtStr.isNotEmpty ? DateTime.parse(endsAtStr) : DateTime.now();
        return Offer(
          id: o['id'] ?? '',
          title: o['title'] ?? '',
          subtitle: o['message'] ?? '',
          discount: o['discountPercent'] != null && o['discountPercent'] != 0 ? '${o['discountPercent']}% OFF' : 'SPECIAL',
          validUntil: validUntil,
          imageUrl: o['bannerImageUrl'],
          applicableCategory: o['targetName'],
          targetType: o['targetType'],
          targetId: o['targetId'],
        );
      }).toList();

      // Find offer by ID
      Offer? foundOffer;
      for (final offer in loadedOffers) {
        if (offer.id == widget.offerId) {
          foundOffer = offer;
          break;
        }
      }

      if (foundOffer == null) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Offer details not found or has expired';
        });
        return;
      }

      // Parse other data entities
      final List<Category> loadedCategories = categoriesData.map((c) {
        return Category(
          id: c['id'],
          name: c['name'],
          itemCount: '${c['productsCount'] ?? 0} Items',
          image: c['imageUrl'] ?? 'https://via.placeholder.com/150',
          brandId: c['brandId'],
          description: c['description'],
        );
      }).toList();

      final List<Product> loadedProducts = productsData.map((p) {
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

      final List<Brand> loadedBrands = brandsData.map((b) {
        return Brand(
          id: b['id'],
          name: b['name'],
          image: b['imageUrl'] ?? 'https://via.placeholder.com/150',
          description: b['description'],
        );
      }).toList();

      // Resolve related entities based on offer targets
      List<Product> relatedProducts = [];
      List<Category> relatedCategories = [];
      List<Brand> relatedBrands = [];

      if (foundOffer.targetType == 'Product' && foundOffer.targetId != null) {
        final targetProduct = loadedProducts.firstWhere(
          (p) => p.id == foundOffer!.targetId,
          orElse: () => loadedProducts.first,
        );
        relatedProducts = [targetProduct];

        final productCategory = loadedCategories.firstWhere(
          (c) => c.id == targetProduct.category,
          orElse: () => loadedCategories.first,
        );
        relatedCategories = [productCategory];

        if (targetProduct.brandId != null) {
          final productBrand = loadedBrands.firstWhere(
            (b) => b.id == targetProduct.brandId,
            orElse: () => loadedBrands.first,
          );
          relatedBrands = [productBrand];
        }
      } else if (foundOffer.targetType == 'Category' && foundOffer.targetId != null) {
        final targetCategory = loadedCategories.firstWhere(
          (c) => c.id == foundOffer!.targetId,
          orElse: () => loadedCategories.first,
        );
        relatedCategories = [targetCategory];

        relatedProducts = loadedProducts.where((p) => p.category == foundOffer!.targetId).toList();

        final brandIds = relatedProducts.map((p) => p.brandId).whereType<String>().toSet();
        if (targetCategory.brandId != null) {
          brandIds.add(targetCategory.brandId!);
        }
        relatedBrands = loadedBrands.where((b) => brandIds.contains(b.id)).toList();
      } else {
        // Global Offer / targetType == 'All'
        relatedProducts = loadedProducts.take(10).toList();
        relatedCategories = loadedCategories.take(4).toList();
        relatedBrands = loadedBrands.take(4).toList();
      }

      setState(() {
        _offer = foundOffer;
        _relatedProducts = relatedProducts;
        _relatedCategories = relatedCategories;
        _relatedBrands = relatedBrands;
        _isLoading = false;
      });
    } catch (e) {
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

  String _getMonthName(int month) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    if (month >= 1 && month <= 12) {
      return months[month - 1];
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(LucideIcons.arrowLeft, color: Color(0xFF1a1c1c)),
            onPressed: () => context.pop(),
          ),
          title: Text('Offer Details', style: GoogleFonts.hankenGrotesk(fontWeight: FontWeight.w900)),
        ),
        body: const Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00626a)),
          ),
        ),
      );
    }

    if (_errorMessage != null || _offer == null) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(LucideIcons.arrowLeft, color: Color(0xFF1a1c1c)),
            onPressed: () => context.pop(),
          ),
          title: Text('Offer Details', style: GoogleFonts.hankenGrotesk(fontWeight: FontWeight.w900)),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(LucideIcons.frown, size: 48, color: Color(0xFFBA1A1A)),
                const SizedBox(height: 16),
                Text(
                  _errorMessage ?? 'Offer details not found',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.hankenGrotesk(color: const Color(0xFFBA1A1A), fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _loadOfferDetails,
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00626a)),
                  child: const Text('Try Again'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final offer = _offer!;
    final validUntilStr = 'VALID TILL ${offer.validUntil.day} ${_getMonthName(offer.validUntil.month)} ${offer.validUntil.year}'.toUpperCase();

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft, color: Color(0xFF1a1c1c)),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Exclusive Offer Details',
          style: GoogleFonts.hankenGrotesk(
            color: const Color(0xFF1a1c1c),
            fontWeight: FontWeight.w900,
            fontSize: 18,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Hero Banner Image
              Stack(
                children: [
                  Container(
                    height: 220,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: const Color(0xFF00626a).withValues(alpha: 0.05),
                    ),
                    child: offer.imageUrl != null && offer.imageUrl!.isNotEmpty
                        ? Image.network(
                            offer.imageUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) => const Center(
                              child: Icon(LucideIcons.image, size: 48, color: Color(0xFFBDC9CA)),
                            ),
                          )
                        : Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xFF00626a), Color(0xFF008b95)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                          ),
                  ),
                  Positioned.fill(
                    child: Container(
                      color: Colors.black.withValues(alpha: offer.imageUrl != null && offer.imageUrl!.isNotEmpty ? 0.40 : 0.15),
                    ),
                  ),
                  Positioned(
                    bottom: 20,
                    left: 20,
                    right: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFBA1A1A),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            offer.discount,
                            style: GoogleFonts.hankenGrotesk(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          offer.title,
                          style: GoogleFonts.hankenGrotesk(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            height: 1.2,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Description details
                    Text(
                      offer.subtitle,
                      style: GoogleFonts.hankenGrotesk(
                        fontSize: 14.5,
                        color: const Color(0xFF5E5E5E),
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Validity badge
                    Row(
                      children: [
                        const Icon(LucideIcons.calendar, size: 16, color: Color(0xFF00626a)),
                        const SizedBox(width: 8),
                        Text(
                          validUntilStr,
                          style: GoogleFonts.hankenGrotesk(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF00626a),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Related Categories & Brands Sections
                    if (_relatedCategories.isNotEmpty) ...[
                      Text(
                        'Applicable Categories',
                        style: GoogleFonts.hankenGrotesk(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF1a1c1c),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 48,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _relatedCategories.length,
                          separatorBuilder: (c, i) => const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final cat = _relatedCategories[index];
                            return GestureDetector(
                              onTap: () {
                                context.go('/home/category/${cat.id}?name=${Uri.encodeComponent(cat.name)}');
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  border: Border.all(color: const Color(0xFFEEEEEE)),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: Image.network(
                                        cat.image,
                                        width: 24,
                                        height: 24,
                                        fit: BoxFit.cover,
                                        errorBuilder: (c, e, s) => const Icon(LucideIcons.tag, size: 14),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      cat.name,
                                      style: GoogleFonts.hankenGrotesk(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFF1a1c1c),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],

                    if (_relatedBrands.isNotEmpty) ...[
                      Text(
                        'Featured Brands in this Offer',
                        style: GoogleFonts.hankenGrotesk(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF1a1c1c),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 48,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _relatedBrands.length,
                          separatorBuilder: (c, i) => const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final brand = _relatedBrands[index];
                            return GestureDetector(
                              onTap: () {
                                context.go('/home/brand/${brand.id}?name=${Uri.encodeComponent(brand.name)}');
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  border: Border.all(color: const Color(0xFFEEEEEE)),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  children: [
                                    Image.network(
                                      brand.image,
                                      width: 24,
                                      height: 24,
                                      fit: BoxFit.contain,
                                      errorBuilder: (c, e, s) => const Icon(LucideIcons.tag, size: 14),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      brand.name,
                                      style: GoogleFonts.hankenGrotesk(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFF1a1c1c),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],

                    // Applicable Products Section
                    Text(
                      'Products under this Offer',
                      style: GoogleFonts.hankenGrotesk(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF1a1c1c),
                      ),
                    ),
                    const SizedBox(height: 12),
                    
                    _buildProductsGrid(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProductsGrid() {
    if (_relatedProducts.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(32.0),
        alignment: Alignment.center,
        child: Text(
          'No products are currently matching this offer.',
          style: GoogleFonts.hankenGrotesk(
            color: const Color(0xFF7E7E7E),
            fontWeight: FontWeight.w500,
          ),
        ),
      );
    }

    final cart = context.watch<CartNotifier>();
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
        childAspectRatio: 0.60,
      ),
      itemCount: _relatedProducts.length,
      itemBuilder: (context, index) {
        final product = _relatedProducts[index];
        final isFlipped = _flippedCards[product.id] ?? false;
        final qty = cart.getQuantity(product.id);
        return _FlipCardWidget(
          isFlipped: isFlipped,
          front: _buildProductFrontCard(product, qty, cart),
          back: _buildProductBackCard(product),
        );
      },
    );
  }

  Widget _buildProductFrontCard(Product product, int qty, CartNotifier cart) {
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
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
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
                    Builder(
                      builder: (context) {
                        final offerObj = _offer;
                        final String offerBadge = (offerObj != null && offerObj.discount != 'SPECIAL' && offerObj.discount.isNotEmpty)
                            ? offerObj.discount
                            : ((product.basePrice != null && product.basePrice! > product.price)
                                ? '${(((product.basePrice! - product.price) / product.basePrice!) * 100).round()}% OFF'
                                : '');
                        if (offerBadge.isEmpty) return const SizedBox.shrink();
                        return Positioned(
                          top: 8,
                          left: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFBA1A1A),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              offerBadge,
                              style: GoogleFonts.hankenGrotesk(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        );
                      },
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
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  padding: EdgeInsets.zero,
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      _restockNotified[product.id] == true ? LucideIcons.bellRing : LucideIcons.bell,
                                      size: 11,
                                      color: const Color(0xFFBA1A1A),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      _restockNotified[product.id] == true ? 'Active' : 'Alert',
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
                                    icon: const Icon(LucideIcons.minus, size: 12, color: Colors.white),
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
                                    icon: const Icon(LucideIcons.plus, size: 12, color: Colors.white),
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
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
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
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: const Icon(LucideIcons.info, color: Color(0xFF00626a), size: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductBackCard(Product product) {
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
                    const Icon(LucideIcons.shieldCheck, color: Color(0xFF00626a), size: 14),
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
                                        const Text('• ', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF00626a))),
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
                                fontWeight: FontWeight.w500,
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
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: const Icon(LucideIcons.undo, color: Color(0xFF00626a), size: 14),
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
