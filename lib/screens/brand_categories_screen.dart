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

class BrandCategoriesScreen extends StatefulWidget {
  final String brandId;
  final String? brandName;
  const BrandCategoriesScreen({super.key, required this.brandId, this.brandName});

  @override
  State<BrandCategoriesScreen> createState() => _BrandCategoriesScreenState();
}

class _BrandCategoriesScreenState extends State<BrandCategoriesScreen> {
  List<Category> _categories = [];
  List<Product> _suggestedProducts = [];
  List<Map<String, dynamic>> _offers = [];
  final Map<String, bool> _flippedCategories = {};
  final Map<String, Timer> _categoryFlipTimers = {};
  late String _brandName;
  bool _isLoading = true;
  String? _errorMessage;

  int _currentBannerIndex = 0;
  late final PageController _bannerPageController;
  Timer? _bannerTimer;

  int _currentBestSellerPageIndex = 0;
  late final PageController _bestSellersPageController;
  Timer? _bestSellersTimer;

  void _toggleCategoryFlip(String categoryId) {
    setState(() {
      final isCurrentlyFlipped = _flippedCategories[categoryId] ?? false;
      final newFlippedState = !isCurrentlyFlipped;
      _flippedCategories[categoryId] = newFlippedState;

      _categoryFlipTimers[categoryId]?.cancel();
      _categoryFlipTimers.remove(categoryId);

      if (newFlippedState) {
        _categoryFlipTimers[categoryId] = Timer(const Duration(seconds: 6), () {
          if (mounted) {
            setState(() {
              _flippedCategories[categoryId] = false;
              _categoryFlipTimers.remove(categoryId);
            });
          }
        });
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _brandName = widget.brandName ?? '';
    _bannerPageController = PageController();
    _bestSellersPageController = PageController();
    _startBannerAutoScroll();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = context.read<AuthNotifier>();
      _loadData(auth.selectedLocationId);
    });
  }

  Future<void> _loadData(String locationId) async {
    if (locationId.isEmpty) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'No delivery location selected.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final auth = context.read<AuthNotifier>();
      final token = auth.token;

      // 1. Fetch Brand name
      final brandsData = await ApiService.getBrands(locationId, token);
      final brand = brandsData.firstWhere(
        (b) => b['id'] == widget.brandId,
        orElse: () => {'name': _brandName.isEmpty ? 'Categories' : _brandName},
      );

      // 2. Fetch Categories for location
      final catsData = await ApiService.getCategories(locationId, token);
      final List<Category> loadedCategories = catsData
          .where((c) => c['brandId'] == widget.brandId)
          .map((c) {
        return Category(
          id: c['id'],
          name: c['name'],
          itemCount: '${c['productsCount'] ?? 0} Items',
          image: c['imageUrl'] ?? 'https://via.placeholder.com/150',
          brandId: c['brandId'],
          description: c['description'],
        );
      }).toList();

      // 3. Fetch products under the current brand
      final prodsData = await ApiService.getProducts(locationId: locationId, token: token);
      final currentBrandCatIds = loadedCategories.map((c) => c.id).toSet();
      final List<Product> suggestedProducts = prodsData
          .where((p) => currentBrandCatIds.contains(p['categoryId']))
          .map((p) {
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
          inStock: (p['isActive'] ?? true),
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

      // 4. Fetch dynamic offers for the location
      List<Map<String, dynamic>> loadedOffers = [];
      if (token != null) {
        try {
          loadedOffers = await ApiService.getOffers(locationId, token);
        } catch (e) {
          debugPrint('Failed to load offers on brand categories screen: $e');
        }
      }

      setState(() {
        _brandName = brand['name'] ?? 'Categories';
        _categories = loadedCategories;
        _suggestedProducts = suggestedProducts;
        _offers = loadedOffers;
        _isLoading = false;
      });

      _currentBestSellerPageIndex = 0;
      _startBestSellersAutoScroll((suggestedProducts.length / 2).ceil());
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  void _startBannerAutoScroll() {
    _bannerTimer?.cancel();
    _bannerTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (_bannerPageController.hasClients) {
        final int totalBanners = _offers.length; // only dynamic offers from backend
        if (totalBanners > 0) {
          int nextPage = _currentBannerIndex + 1;
          if (nextPage >= totalBanners) {
            nextPage = 0;
          }
          _bannerPageController.animateToPage(
            nextPage,
            duration: const Duration(milliseconds: 800),
            curve: Curves.easeInOut,
          );
        }
      }
    });
  }

  void _startBestSellersAutoScroll(int totalPages) {
    _bestSellersTimer?.cancel();
    if (totalPages <= 1) return;
    _bestSellersTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (_bestSellersPageController.hasClients) {
        int nextPage = _currentBestSellerPageIndex + 1;
        if (nextPage >= totalPages) {
          nextPage = 0;
        }
        _bestSellersPageController.animateToPage(
          nextPage,
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _bannerPageController.dispose();
    _bestSellersTimer?.cancel();
    _bestSellersPageController.dispose();
    for (final timer in _categoryFlipTimers.values) {
      timer.cancel();
    }
    _categoryFlipTimers.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthNotifier>();
    final cart = context.watch<CartNotifier>();

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft, color: Color(0xFF1a1c1c)),
          onPressed: () => context.go('/home'),
        ),
        title: Text(
          _brandName,
          style: GoogleFonts.hankenGrotesk(
            color: const Color(0xFF1a1c1c),
            fontWeight: FontWeight.w900,
            fontSize: 18,
          ),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => _loadData(auth.selectedLocationId),
          color: const Color(0xFF00626a),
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
                              onPressed: () => _loadData(auth.selectedLocationId),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF00626a),
                              ),
                              child: const Text('Try Again'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_categories.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 40),
                              child: Center(
                                child: Text(
                                  'No categories found under this brand.',
                                  style: GoogleFonts.hankenGrotesk(
                                    color: const Color(0xFF5E5E5E),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            )
                          else ...[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 4.0),
                              child: Text(
                                'Explore Categories',
                                style: GoogleFonts.hankenGrotesk(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF1a1c1c),
                                ),
                              ),
                            ),
                            GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 16.0),
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                                childAspectRatio: 0.95,
                              ),
                              itemCount: _categories.length,
                              itemBuilder: (context, index) {
                                final category = _categories[index];
                                final isFlipped = _flippedCategories[category.id] ?? false;
                                return _FlipCardWidget(
                                  isFlipped: isFlipped,
                                  front: _buildCategoryFrontCard(category),
                                  back: _buildCategoryBackCard(category),
                                );
                              },
                            ),
                          ],
                          // Special Offers Carousel
                          Builder(
                            builder: (context) {
                              List<PromoBanner> banners = [];
                              if (_offers.isNotEmpty) {
                                for (final offer in _offers) {
                                  banners.add(PromoBanner(
                                    label: "OFFER",
                                    title: offer['title'] ?? 'Special Discount',
                                    message: offer['message'] ?? 'Limited time offer!',
                                    discountText: offer['discountPercent'] != null && offer['discountPercent'] != 0 ? '${offer['discountPercent']}% OFF' : 'SPECIAL',
                                    gradient: [const Color(0xFF00626a), const Color(0xFF008b95)],
                                    targetType: offer['targetType'],
                                    targetId: offer['targetId'],
                                    imageUrl: offer['bannerImageUrl'],
                                  ));
                                }
                              }

                              if (banners.isEmpty) {
                                return const SizedBox.shrink();
                              }

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
                                    child: Text(
                                      'Special Offers',
                                      style: GoogleFonts.hankenGrotesk(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: const Color(0xFF1a1c1c),
                                      ),
                                    ),
                                  ),
                                  _buildOfferCarousel(banners),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 16),
                          // Best Sellers Horizontal Carousel
                          if (_suggestedProducts.isNotEmpty) ...[
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
                              child: Text(
                                'Best Sellers Today',
                                style: GoogleFonts.hankenGrotesk(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF1a1c1c),
                                ),
                              ),
                            ),
                            Builder(
                              builder: (context) {
                                final List<List<Product>> chunks = [];
                                for (var i = 0; i < _suggestedProducts.length; i += 2) {
                                  final chunk = [_suggestedProducts[i]];
                                  if (i + 1 < _suggestedProducts.length) {
                                    chunk.add(_suggestedProducts[i + 1]);
                                  }
                                  chunks.add(chunk);
                                }

                                return Column(
                                  children: [
                                    SizedBox(
                                      height: 280,
                                      child: PageView.builder(
                                        controller: _bestSellersPageController,
                                        itemCount: chunks.length,
                                        onPageChanged: (index) {
                                          setState(() {
                                            _currentBestSellerPageIndex = index;
                                          });
                                          _startBestSellersAutoScroll(chunks.length);
                                        },
                                        itemBuilder: (context, pageIndex) {
                                          final chunk = chunks[pageIndex];
                                          return Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 16.0),
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: _BestSellerCard(
                                                    product: chunk[0],
                                                    qty: cart.getQuantity(chunk[0].id),
                                                  ),
                                                ),
                                                const SizedBox(width: 16),
                                                Expanded(
                                                  child: chunk.length > 1
                                                      ? _BestSellerCard(
                                                          product: chunk[1],
                                                          qty: cart.getQuantity(chunk[1].id),
                                                        )
                                                      : const SizedBox(),
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: List.generate(chunks.length, (index) {
                                        final isSelected = _currentBestSellerPageIndex == index;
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
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 24),
                          ],
                        ],
                      ),
                    ),
        ),
      ),
    );
  }

  Widget _buildOfferCarousel(List<PromoBanner> banners) {
    return Column(
      children: [
        SizedBox(
          height: 165,
          child: PageView.builder(
            controller: _bannerPageController,
            itemCount: banners.length,
            onPageChanged: (index) {
              setState(() {
                _currentBannerIndex = index;
              });
              _startBannerAutoScroll();
            },
            itemBuilder: (context, index) {
              final banner = banners[index];
              return GestureDetector(
                onTap: () {
                  if (banner.targetType == 'Category' && banner.targetId != null && banner.targetId!.isNotEmpty) {
                    context.go('/home/category/${banner.targetId}');
                  } else {
                    context.go('/offers');
                  }
                },
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: banner.gradient[0].withValues(alpha: 0.3),
                        blurRadius: 12,
                        offset: const Offset(0, 5),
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
                            gradient: banner.imageUrl == null || banner.imageUrl!.isEmpty
                                ? LinearGradient(
                                    colors: banner.gradient,
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  )
                                : null,
                            image: banner.imageUrl != null && banner.imageUrl!.isNotEmpty
                                ? DecorationImage(
                                    image: NetworkImage(banner.imageUrl!),
                                    fit: BoxFit.cover,
                                  )
                                : null,
                          ),
                        ),
                        // Dark overlay to ensure text readability on top of the image
                        if (banner.imageUrl != null && banner.imageUrl!.isNotEmpty)
                          Container(
                            color: Colors.black.withValues(alpha: 0.45),
                          ),
                        // Decorative background bubble 1 (Top Right) - only shown for gradient background
                        if (banner.imageUrl == null || banner.imageUrl!.isEmpty)
                          Positioned(
                            right: -30,
                            top: -30,
                            child: Container(
                              width: 120,
                              height: 120,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white.withValues(alpha: 0.08),
                              ),
                            ),
                          ),
                        // Decorative background bubble 2 (Bottom Left) - only shown for gradient background
                        if (banner.imageUrl == null || banner.imageUrl!.isEmpty)
                          Positioned(
                            left: -20,
                            bottom: -40,
                            child: Container(
                              width: 100,
                              height: 100,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white.withValues(alpha: 0.06),
                              ),
                            ),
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
                                        banner.label,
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
                                      banner.title,
                                      style: GoogleFonts.hankenGrotesk(
                                        fontSize: 19,
                                        fontWeight: FontWeight.w900,
                                        color: Colors.white,
                                        letterSpacing: -0.5,
                                        height: 1.15,
                                        shadows: [
                                          Shadow(
                                            color: Colors.black.withValues(alpha: 0.15),
                                            offset: const Offset(0, 1.5),
                                            blurRadius: 3,
                                          ),
                                        ],
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    // Description text
                                    Text(
                                      banner.message,
                                      style: GoogleFonts.hankenGrotesk(
                                        fontSize: 10.5,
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
                                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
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
                                        banner.discountText.split(' ').first,
                                        style: GoogleFonts.hankenGrotesk(
                                          fontSize: 20,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                          height: 1.0,
                                        ),
                                      ),
                                      if (banner.discountText.contains(' ')) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          banner.discountText.split(' ').skip(1).join(' '),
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
        // Dots indicator
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(banners.length, (index) {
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
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildCategoryFrontCard(Category category) {
    return GestureDetector(
      onTap: () => context.go('/home/category/${category.id}?name=${Uri.encodeComponent(category.name)}'),
      child: Container(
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
                Expanded(
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                    child: category.image.startsWith('http')
                        ? Image.network(
                            category.image,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                color: const Color(0xFFF3F3F3),
                                child: const Center(
                                  child: Icon(
                                    Icons.broken_image_outlined,
                                    color: Color(0xFFBDC9CA),
                                    size: 24,
                                  ),
                                ),
                              );
                            },
                          )
                        : Image.asset(
                            category.image,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                color: const Color(0xFF00626a).withValues(alpha: 0.1),
                                child: const Center(
                                  child: Icon(
                                    Icons.category,
                                    color: Color(0xFF00626a),
                                    size: 24,
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (category.name.contains(' - ')) ...[
                        Text(
                          category.name.split(' - ')[0].trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.hankenGrotesk(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF1a1c1c),
                            height: 1.2,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          category.name.split(' - ').sublist(1).join(' - ').trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.hankenGrotesk(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFF7E7E7E),
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ] else ...[
                        Text(
                          category.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.hankenGrotesk(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF1a1c1c),
                            height: 1.2,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                      const SizedBox(height: 2),
                      Text(
                        category.itemCount,
                        style: GoogleFonts.hankenGrotesk(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF5E5E5E),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Positioned(
              top: 8,
              right: 8,
              child: GestureDetector(
                onTap: () => _toggleCategoryFlip(category.id),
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
      ),
    );
  }

  Widget _buildCategoryBackCard(Category category) {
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
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (category.name.contains(' - ')) ...[
                  Text(
                    category.name.split(' - ')[0].trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.hankenGrotesk(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF1a1c1c),
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    category.name.split(' - ').sublist(1).join(' - ').trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.hankenGrotesk(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF7E7E7E),
                    ),
                  ),
                ] else ...[
                  Text(
                    category.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.hankenGrotesk(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF1a1c1c),
                      height: 1.2,
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                Expanded(
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 24, right: 16),
                      child: Text(
                        (category.description != null && category.description!.isNotEmpty)
                            ? category.description!
                            : 'Explore our premium selection of fresh ${category.name.toLowerCase()} sourced daily.',
                        style: GoogleFonts.hankenGrotesk(
                          fontSize: 11,
                          color: const Color(0xFF5E5E5E),
                          fontWeight: FontWeight.w500,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            bottom: 6,
            right: 6,
            child: GestureDetector(
              onTap: () => _toggleCategoryFlip(category.id),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: const BoxDecoration(
                    color: Colors.white, shape: BoxShape.circle),
                child: const Icon(LucideIcons.undo,
                    color: Color(0xFF00626a), size: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PromoBanner {
  final String label;
  final String title;
  final String message;
  final String discountText;
  final List<Color> gradient;
  final String? targetType;
  final String? targetId;
  final String? imageUrl;

  PromoBanner({
    required this.label,
    required this.title,
    required this.message,
    required this.discountText,
    required this.gradient,
    this.targetType,
    this.targetId,
    this.imageUrl,
  });
}

class _BestSellerCard extends StatelessWidget {
  final Product product;
  final int qty;

  const _BestSellerCard({required this.product, required this.qty});

  @override
  Widget build(BuildContext context) {
    final cart = context.read<CartNotifier>();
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
      child: Column(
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
            flex: 13,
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
                      // Price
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
                      // Add Button / Qty Manager
                      if (!product.inStock)
                        SizedBox(
                          width: double.infinity,
                          height: 32,
                          child: Center(
                            child: Text(
                              'Out of Stock',
                              style: GoogleFonts.hankenGrotesk(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFFBA1A1A),
                              ),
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
                              'ADD',
                              style: GoogleFonts.hankenGrotesk(
                                fontSize: 11,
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
