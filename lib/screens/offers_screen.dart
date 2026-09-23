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

class OffersScreen extends StatefulWidget {
  const OffersScreen({super.key});

  @override
  State<OffersScreen> createState() => _OffersScreenState();
}

class _OffersScreenState extends State<OffersScreen> {
  List<Offer> _offers = [];

  List<Product> _productsWithOffers = [];
  List<Category> _categoriesWithOffers = [];
  List<Brand> _brandsWithOffers = [];

  bool _isLoading = true;
  String? _errorMessage;

  int _activeTabIndex = 0; // 0: Products, 1: Categories, 2: Brands
  int _currentBannerIndex = 0;
  late final PageController _bannerPageController;
  Timer? _bannerTimer;

  final Map<String, bool> _flippedCards = {};
  final Map<String, Timer> _productFlipTimers = {};
  final Map<String, bool> _restockNotified = {};

  @override
  void initState() {
    super.initState();
    _bannerPageController = PageController();
    _startBannerAutoScroll();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
    });
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _bannerPageController.dispose();
    for (final timer in _productFlipTimers.values) {
      timer.cancel();
    }
    _productFlipTimers.clear();
    super.dispose();
  }

  void _startBannerAutoScroll() {
    _bannerTimer?.cancel();
    _bannerTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (_bannerPageController.hasClients && _offers.isNotEmpty) {
        int nextPage = _currentBannerIndex + 1;
        if (nextPage >= _offers.length) {
          nextPage = 0;
        }
        _bannerPageController.animateToPage(
          nextPage,
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final auth = context.read<AuthNotifier>();
      final token = auth.token;
      final locationId = auth.selectedLocationId;

      if (token != null && token.isNotEmpty && locationId.isNotEmpty) {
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

        // Filter categories with offers
        final offerCategoryIds = loadedOffers
            .where((o) => o.targetType == 'Category' && o.targetId != null)
            .map((o) => o.targetId!)
            .toSet();
        final categoriesWithOffers = loadedCategories
            .where((c) => offerCategoryIds.contains(c.id))
            .toList();

        // Filter products with offers
        final offerProductIds = loadedOffers
            .where((o) => o.targetType == 'Product' && o.targetId != null)
            .map((o) => o.targetId!)
            .toSet();
        final productsWithOffers = loadedProducts.where((p) {
          return offerProductIds.contains(p.id) || offerCategoryIds.contains(p.category);
        }).toList();

        // Filter brands with offers
        final offerBrandIds = <String>{};
        for (final p in productsWithOffers) {
          if (p.brandId != null) {
            offerBrandIds.add(p.brandId!);
          }
        }
        for (final c in categoriesWithOffers) {
          if (c.brandId != null) {
            offerBrandIds.add(c.brandId!);
          }
        }
        final brandsWithOffers = loadedBrands
            .where((b) => offerBrandIds.contains(b.id))
            .toList();

        setState(() {
          _offers = loadedOffers;

          _productsWithOffers = productsWithOffers;
          _categoriesWithOffers = categoriesWithOffers;
          _brandsWithOffers = brandsWithOffers;

          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
          _offers = [];
          _productsWithOffers = [];
          _categoriesWithOffers = [];
          _brandsWithOffers = [];
        });
      }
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text(
          'Special Offers & Deals',
          style: GoogleFonts.hankenGrotesk(
            color: const Color(0xFF1a1c1c),
            fontWeight: FontWeight.w900,
            fontSize: 20,
          ),
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00626a)),
              ),
            )
          : _errorMessage != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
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
                          onPressed: _loadData,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF00626a),
                          ),
                          child: const Text('Try Again'),
                        ),
                      ],
                    ),
                  ),
                )
              : _buildMainContent(),
    );
  }

  Widget _buildMainContent() {
    if (_offers.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadData,
        color: const Color(0xFF00626a),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 60),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF00626a).withValues(alpha: 0.05),
                  shape: BoxShape.circle,
                ),
                child: const Icon(LucideIcons.tag, size: 48, color: Color(0xFF00626a)),
              ),
              const SizedBox(height: 24),
              Text(
                'No Active Offers Right Now',
                style: GoogleFonts.hankenGrotesk(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF1a1c1c),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Check back later! We regularly post seasonal specials and promotional deals here.',
                textAlign: TextAlign.center,
                style: GoogleFonts.hankenGrotesk(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF5E5E5E),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      color: const Color(0xFF00626a),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 12),
            // Offers horizontal page carousel
            SizedBox(
              height: 175,
              child: PageView.builder(
                controller: _bannerPageController,
                itemCount: _offers.length,
                onPageChanged: (index) {
                  setState(() {
                    _currentBannerIndex = index;
                  });
                  _startBannerAutoScroll();
                },
                itemBuilder: (context, index) {
                  final offer = _offers[index];
                  return GestureDetector(
                    onTap: () {
                      context.push('/offer_details/${offer.id}');
                    },
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF00626a).withValues(alpha: 0.15),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: Stack(
                          children: [
                            // Rich Gradient Background or Image
                            Container(
                              decoration: BoxDecoration(
                                gradient: offer.imageUrl == null || offer.imageUrl!.isEmpty
                                    ? const LinearGradient(
                                        colors: [Color(0xFF00626a), Color(0xFF008b95)],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      )
                                    : null,
                                image: offer.imageUrl != null && offer.imageUrl!.isNotEmpty
                                    ? DecorationImage(
                                        image: NetworkImage(offer.imageUrl!),
                                        fit: BoxFit.cover,
                                      )
                                    : null,
                              ),
                            ),
                            // Dark overlay to ensure text readability on top of the image
                            Container(
                              color: Colors.black.withValues(alpha: offer.imageUrl != null && offer.imageUrl!.isNotEmpty ? 0.45 : 0.15),
                            ),
                            // Content Row
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        // Glowing Label Pill
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(alpha: 0.18),
                                            borderRadius: BorderRadius.circular(30),
                                            border: Border.all(
                                              color: Colors.white.withValues(alpha: 0.25),
                                              width: 1,
                                            ),
                                          ),
                                          child: Text(
                                            "OFFER",
                                            style: GoogleFonts.hankenGrotesk(
                                              fontSize: 8.5,
                                              fontWeight: FontWeight.w900,
                                              color: Colors.white,
                                              letterSpacing: 1.2,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        // Bold Premium Title
                                        Text(
                                          offer.title,
                                          style: GoogleFonts.hankenGrotesk(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w900,
                                            color: Colors.white,
                                            letterSpacing: -0.5,
                                            height: 1.15,
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 4),
                                        // Description text
                                        Text(
                                          offer.subtitle,
                                          style: GoogleFonts.hankenGrotesk(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w500,
                                            color: Colors.white.withValues(alpha: 0.85),
                                            height: 1.25,
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  // Glassmorphism Stamp/Discount badge on Right
                                  Expanded(
                                    flex: 2,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: Colors.white.withValues(alpha: 0.25),
                                          width: 1.5,
                                        ),
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            offer.discount.split(' ').first,
                                            style: GoogleFonts.hankenGrotesk(
                                              fontSize: 18,
                                              fontWeight: FontWeight.w900,
                                              color: Colors.white,
                                              height: 1.0,
                                            ),
                                          ),
                                          if (offer.discount.contains(' ')) ...[
                                            const SizedBox(height: 2),
                                            Text(
                                              offer.discount.split(' ').skip(1).join(' '),
                                              style: GoogleFonts.hankenGrotesk(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w800,
                                                color: Colors.white.withValues(alpha: 0.9),
                                                letterSpacing: 0.5,
                                              ),
                                            ),
                                          ],
                                        ],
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
                },
              ),
            ),
            const SizedBox(height: 8),
            // Dots indicator
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_offers.length, (index) {
                final isSelected = _currentBannerIndex == index;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 4.0),
                  height: 6,
                  width: isSelected ? 18 : 6,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFF00626a)
                        : const Color(0xFF00626a).withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(3),
                  ),
                );
              }),
            ),
            const SizedBox(height: 16),
            
            // Section Divider & Tabs Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              child: Text(
                'Explore Active Deals',
                style: GoogleFonts.hankenGrotesk(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF1a1c1c),
                ),
              ),
            ),

            // Tab bar switcher
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              padding: const EdgeInsets.all(4.0),
              decoration: BoxDecoration(
                color: const Color(0xFFF0F0F0),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  _buildTabButton(0, 'Products (${_productsWithOffers.length})'),
                  _buildTabButton(1, 'Categories (${_categoriesWithOffers.length})'),
                  _buildTabButton(2, 'Brands (${_brandsWithOffers.length})'),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Tab Content
            _buildTabContent(),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildTabButton(int index, String label) {
    final isSelected = _activeTabIndex == index;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _activeTabIndex = index;
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : [],
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: GoogleFonts.hankenGrotesk(
              fontSize: 11.5,
              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
              color: isSelected ? const Color(0xFF00626a) : const Color(0xFF5E5E5E),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabContent() {
    switch (_activeTabIndex) {
      case 0:
        return _buildProductsTab();
      case 1:
        return _buildCategoriesTab();
      case 2:
        return _buildBrandsTab();
      default:
        return const SizedBox();
    }
  }

  Widget _buildProductsTab() {
    if (_productsWithOffers.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Text(
            'No matching products found under active offers.',
            style: GoogleFonts.hankenGrotesk(
              color: const Color(0xFF7E7E7E),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      );
    }

    final cart = context.watch<CartNotifier>();
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
        childAspectRatio: 0.60,
      ),
      itemCount: _productsWithOffers.length,
      itemBuilder: (context, index) {
        final product = _productsWithOffers[index];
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
                        Offer? matchingOffer;
                        for (final o in _offers) {
                          if ((o.targetType == 'Product' && o.targetId == product.id) ||
                              (o.targetType == 'Category' && o.targetId == product.category)) {
                            matchingOffer = o;
                            break;
                          }
                        }
                        final String badgeText = (matchingOffer != null && matchingOffer.discount != 'SPECIAL')
                            ? matchingOffer.discount
                            : ((product.basePrice != null && product.basePrice! > product.price)
                                ? '${(((product.basePrice! - product.price) / product.basePrice!) * 100).round()}% OFF'
                                : '');
                        if (badgeText.isEmpty) return const SizedBox.shrink();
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
                              badgeText,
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

  Widget _buildCategoriesTab() {
    if (_categoriesWithOffers.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Text(
            'No matching categories found under active offers.',
            style: GoogleFonts.hankenGrotesk(
              color: const Color(0xFF7E7E7E),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
        childAspectRatio: 1.1,
      ),
      itemCount: _categoriesWithOffers.length,
      itemBuilder: (context, index) {
        final cat = _categoriesWithOffers[index];
        return GestureDetector(
          onTap: () {
            context.go('/home/category/${cat.id}?name=${Uri.encodeComponent(cat.name)}');
          },
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFEEEEEE)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 6,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                Positioned.fill(
                  child: Image.network(
                    cat.image,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      color: const Color(0xFFF3F3F3),
                      child: const Icon(LucideIcons.image, color: Color(0xFFBDC9CA)),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.black.withValues(alpha: 0.6),
                          Colors.transparent,
                        ],
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 12,
                  left: 12,
                  right: 12,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        cat.name,
                        style: GoogleFonts.hankenGrotesk(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Offers Inside',
                        style: GoogleFonts.hankenGrotesk(
                          color: const Color(0xFF00FFCC),
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBrandsTab() {
    if (_brandsWithOffers.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Text(
            'No matching brands found under active offers.',
            style: GoogleFonts.hankenGrotesk(
              color: const Color(0xFF7E7E7E),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
        childAspectRatio: 1.25,
      ),
      itemCount: _brandsWithOffers.length,
      itemBuilder: (context, index) {
        final brand = _brandsWithOffers[index];
        return GestureDetector(
          onTap: () {
            context.go('/home/brand/${brand.id}?name=${Uri.encodeComponent(brand.name)}');
          },
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFEEEEEE)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 6,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Expanded(
                  child: Image.network(
                    brand.image,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) => const Icon(
                      LucideIcons.tag,
                      color: Color(0xFF00626a),
                      size: 28,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  brand.name,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.hankenGrotesk(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF1a1c1c),
                  ),
                ),
              ],
            ),
          ),
        );
      },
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
