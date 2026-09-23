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
import '../utils/constants.dart';
import '../utils/ui_helpers.dart';

class CategoryHomeScreen extends StatefulWidget {
  const CategoryHomeScreen({super.key});

  @override
  State<CategoryHomeScreen> createState() => _CategoryHomeScreenState();
}

class _CategoryHomeScreenState extends State<CategoryHomeScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  
  List<Brand> _brands = [];
  List<Category> _categories = [];
  List<Product> _products = [];
  List<Map<String, dynamic>> _offers = [];
  final Map<String, bool> _flippedBrands = {};
  final Map<String, Timer> _brandFlipTimers = {};
  int _currentBannerIndex = 0;
  int _currentBestSellerPageIndex = 0;
  bool _isLoading = true;
  String? _errorMessage;
  String _lastLoadedLocationId = '';
  bool _hasUnreadNotifications = false;
  String? _lastToken;
  late final PageController _bannerPageController;
  Timer? _bannerTimer;
  late final PageController _bestSellersPageController;
  Timer? _bestSellersTimer;

  void _toggleBrandFlip(String brandId) {
    setState(() {
      final isCurrentlyFlipped = _flippedBrands[brandId] ?? false;
      final newFlippedState = !isCurrentlyFlipped;
      _flippedBrands[brandId] = newFlippedState;

      _brandFlipTimers[brandId]?.cancel();
      _brandFlipTimers.remove(brandId);

      if (newFlippedState) {
        _brandFlipTimers[brandId] = Timer(const Duration(seconds: 6), () {
          if (mounted) {
            setState(() {
              _flippedBrands[brandId] = false;
              _brandFlipTimers.remove(brandId);
            });
          }
        });
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _bannerPageController = PageController();
    _bestSellersPageController = PageController();
    _startBannerAutoScroll();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAndLoadData();
    });
  }

  void _checkAndLoadData() {
    final auth = context.read<AuthNotifier>();
    if (auth.selectedLocationId != _lastLoadedLocationId) {
      _loadData(auth.selectedLocationId);
    }
  }

  Future<void> _loadData(String locationId) async {
    if (locationId.isEmpty) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'No delivery location selected. Please select one.';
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
      final brandsData = await ApiService.getBrands(locationId, token);
      final catsData = await ApiService.getCategories(locationId, token);
      final prodsData = await ApiService.getProducts(locationId: locationId, token: token);

      List<Map<String, dynamic>> loadedOffers = [];
      bool hasUnread = false;
      if (token != null) {
        try {
          loadedOffers = await ApiService.getOffers(locationId, token);
        } catch (e) {
          debugPrint('Failed to load offers: $e');
        }
        try {
          final notifications = await ApiService.getNotifications(token);
          hasUnread = notifications.any((n) => n['isRead'] != true);
        } catch (e) {
          debugPrint('Failed to load notifications: $e');
        }
      }

      final List<Brand> loadedBrands = brandsData.map((b) {
        return Brand(
          id: b['id'],
          name: b['name'],
          image: b['imageUrl'] ?? 'https://via.placeholder.com/150',
          description: b['description'],
        );
      }).toList();

      final List<Category> loadedCategories = catsData.map((c) {
        return Category(
          id: c['id'],
          name: c['name'],
          itemCount: '${c['productsCount'] ?? 0} Items',
          image: c['imageUrl'] ?? 'https://via.placeholder.com/150',
          brandId: c['brandId'],
          description: c['description'],
        );
      }).toList();

      final List<Product> loadedProducts = prodsData.map((p) {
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

      setState(() {
        _brands = loadedBrands;
        _categories = loadedCategories;
        _products = loadedProducts;
        _offers = loadedOffers;
        _hasUnreadNotifications = hasUnread;
        _lastLoadedLocationId = locationId;
        _lastToken = token;
        _isLoading = false;
      });

      _currentBestSellerPageIndex = 0;
      _startBestSellersAutoScroll((loadedProducts.length / 2).ceil());
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    }
  }


  Future<void> _refreshNotificationStatus() async {
    final auth = context.read<AuthNotifier>();
    final token = auth.token;
    if (token != null) {
      try {
        final notifications = await ApiService.getNotifications(token);
        final hasUnread = notifications.any((n) => n['isRead'] != true);
        if (mounted) {
          setState(() {
            _hasUnreadNotifications = hasUnread;
          });
        }
      } catch (e) {
        debugPrint('Failed to refresh notification status: $e');
      }
    }
  }

  void _startBannerAutoScroll() {
    _bannerTimer?.cancel();
    if (_offers.isEmpty) return;
    _bannerTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (_bannerPageController.hasClients) {
        final int totalBanners = _offers.length;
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
    _searchController.dispose();
    for (final timer in _brandFlipTimers.values) {
      timer.cancel();
    }
    _brandFlipTimers.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthNotifier>();
    final cart = context.watch<CartNotifier>();

    // Trigger data reload if selected location changed in global state (e.g. from Profile) or if token changed
    final bool locationChanged = auth.selectedLocationId.isNotEmpty && auth.selectedLocationId != _lastLoadedLocationId;
    final bool tokenChanged = auth.token != _lastToken;

    if ((locationChanged || tokenChanged) && !_isLoading) {
      _lastToken = auth.token;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadData(auth.selectedLocationId);
      });
    }

    final filteredProducts = _products.where((product) {
      final query = _searchQuery.toLowerCase();
      final categoryName = _categories
          .firstWhere((c) => c.id == product.category,
              orElse: () => const Category(id: '', name: '', itemCount: '', image: ''))
          .name
          .toLowerCase();

      return product.name.toLowerCase().contains(query) ||
          (product.subName?.toLowerCase().contains(query) ?? false) ||
          categoryName.contains(query);
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 16,
        automaticallyImplyLeading: false,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF00626a).withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(LucideIcons.mapPin,
                  color: Color(0xFF00626a), size: 16),
            ),
            const SizedBox(width: 8),
            Text(
              auth.selectedLocation.isEmpty ? 'Select Location' : auth.selectedLocation,
              style: GoogleFonts.hankenGrotesk(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF1a1c1c)),
            ),
          ],
        ),
        actions: [
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: const Icon(LucideIcons.bell, color: Color(0xFF1a1c1c)),
                onPressed: () async {
                  await context.push(Routes.notifications);
                  _refreshNotificationStatus();
                },
              ),
              if (_hasUnreadNotifications)
                Positioned(
                  right: 12,
                  top: 12,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0xFFBA1A1A),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => _loadData(auth.selectedLocationId),
          color: const Color(0xFF00626a),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_isLoading) ...[
                  _buildBannerSkeleton(),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16.0, vertical: 12.0),
                    child: TextField(
                      enabled: false,
                      decoration: InputDecoration(
                        hintText: 'Search fish, prawns, beef, greens...',
                        hintStyle: GoogleFonts.hankenGrotesk(
                            color: const Color(0xFFBDC9CA), fontSize: 14),
                        prefixIcon: const Icon(LucideIcons.search,
                            size: 18, color: Color(0xFFBDC9CA)),
                        filled: true,
                        fillColor: const Color(0xFFF2F5F5),
                        contentPadding: const EdgeInsets.symmetric(vertical: 14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(color: Color(0xFFE9F1F2)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(color: Color(0xFFE9F1F2)),
                        ),
                      ),
                    ),
                  ),
                  _buildBrandGridSkeleton(),
                  const SizedBox(height: 16),
                  _buildBestSellersSkeleton(),
                  const SizedBox(height: 32),
                ] else if (_errorMessage != null)
                  Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Center(
                      child: Column(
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
                else ...[
                  // Banner / Offer Scrolling Widget
                  _buildOfferCarousel(),
                  // Search
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16.0, vertical: 12.0),
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Search fish, prawns, beef, greens...',
                        hintStyle: GoogleFonts.hankenGrotesk(
                            color: const Color(0xFF6E797A), fontSize: 14),
                        prefixIcon: const Icon(LucideIcons.search,
                            size: 18, color: Color(0xFF6E797A)),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(LucideIcons.x,
                                    size: 16, color: Color(0xFF6E797A)),
                                onPressed: () {
                                  setState(() {
                                    _searchController.clear();
                                    _searchQuery = '';
                                  });
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(vertical: 14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(color: Color(0xFFBDC9CA)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(color: Color(0xFFBDC9CA)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide:
                              const BorderSide(color: Color(0xFF00626a), width: 1.5),
                        ),
                      ),
                      style: GoogleFonts.hankenGrotesk(
                          fontSize: 14, fontWeight: FontWeight.w600),
                      onChanged: (val) => setState(() => _searchQuery = val),
                    ),
                  ),
                  if (_searchQuery.isEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16.0, vertical: 8.0),
                      child: Text('Shop by Brand',
                          style: GoogleFonts.hankenGrotesk(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF1a1c1c))),
                    ),
                    if (_brands.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        child: Text(
                          'No brands found.',
                          style: GoogleFonts.hankenGrotesk(color: const Color(0xFF5E5E5E)),
                        ),
                      )
                    else
                      GridView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 0.95,
                        ),
                        itemCount: _brands.length,
                        itemBuilder: (context, index) {
                          final brand = _brands[index];
                          final isFlipped = _flippedBrands[brand.id] ?? false;
                          return _FlipCardWidget(
                            isFlipped: isFlipped,
                            front: _buildBrandFrontCard(brand),
                            back: _buildBrandBackCard(brand),
                          );
                        },
                      ),
                    const SizedBox(height: 16),
                  ],
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16.0, vertical: 16.0),
                    child: Text(
                      _searchQuery.isEmpty
                          ? 'Best Sellers Today'
                          : 'Search Results (${filteredProducts.length})',
                      style: GoogleFonts.hankenGrotesk(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF1a1c1c)),
                    ),
                  ),
                  if (filteredProducts.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Center(
                        child: Text(
                          _searchQuery.isEmpty
                              ? 'No products available for this location today.'
                              : 'No products match your search query.',
                          style: GoogleFonts.hankenGrotesk(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFF5E5E5E),
                          ),
                        ),
                      ),
                    )
                  else if (_searchQuery.isEmpty)
                    Builder(
                      builder: (context) {
                        final List<List<Product>> chunks = [];
                        for (var i = 0; i < filteredProducts.length; i += 2) {
                          final chunk = [filteredProducts[i]];
                          if (i + 1 < filteredProducts.length) {
                            chunk.add(filteredProducts[i + 1]);
                          }
                          chunks.add(chunk);
                        }

                        if (chunks.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16.0),
                            child: Text(
                              'No products available.',
                              style: GoogleFonts.hankenGrotesk(color: const Color(0xFF5E5E5E)),
                            ),
                          );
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
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: filteredProducts.length,
                        separatorBuilder: (c, i) => const SizedBox(height: 14),
                        itemBuilder: (context, index) {
                          final product = filteredProducts[index];
                          final qty = cart.getQuantity(product.id);
                          return _ProductRow(product: product, qty: qty);
                        },
                      ),
                    ),
                ],
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBannerSkeleton() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: _SkeletonLoader(
        width: double.infinity,
        height: 165,
        borderRadius: BorderRadius.circular(16),
      ),
    );
  }

  Widget _buildBrandGridSkeleton() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Text('Shop by Brand',
              style: GoogleFonts.hankenGrotesk(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF1a1c1c))),
        ),
        GridView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 0.95,
          ),
          itemCount: 2,
          itemBuilder: (context, index) {
            return Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE9F1F2)),
              ),
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  _SkeletonLoader(
                    width: 50,
                    height: 50,
                    borderRadius: BorderRadius.all(Radius.circular(25)),
                  ),
                  SizedBox(height: 12),
                  _SkeletonLoader(
                    width: 60,
                    height: 12,
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildProductCardSkeleton() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE9F1F2)),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Center(
            child: _SkeletonLoader(
              width: 100,
              height: 100,
              borderRadius: BorderRadius.all(Radius.circular(12)),
            ),
          ),
          const SizedBox(height: 12),
          const _SkeletonLoader(
            width: 120,
            height: 14,
          ),
          const SizedBox(height: 6),
          const _SkeletonLoader(
            width: 80,
            height: 12,
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  _SkeletonLoader(
                    width: 50,
                    height: 16,
                  ),
                  SizedBox(height: 4),
                  _SkeletonLoader(
                    width: 40,
                    height: 10,
                  ),
                ],
              ),
              const _SkeletonLoader(
                width: 32,
                height: 32,
                borderRadius: BorderRadius.all(Radius.circular(16)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBestSellersSkeleton() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
          child: Text('Best Sellers Today',
              style: GoogleFonts.hankenGrotesk(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF1a1c1c))),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Row(
            children: [
              Expanded(child: _buildProductCardSkeleton()),
              const SizedBox(width: 16),
              Expanded(child: _buildProductCardSkeleton()),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOfferCarousel() {
    List<PromoBanner> banners = [];
    if (_offers.isNotEmpty) {
      for (final offer in _offers) {
        banners.add(PromoBanner(
          label: "OFFER",
          title: offer['title'] ?? 'Special Discount',
          message: offer['message'] ?? 'Limited time offer!',
          discountText: offer['discountPercent'] != null && offer['discountPercent'] != 0 ? '${offer['discountPercent']}% OFF' : 'SPECIAL',
          gradient: const [Color(0xFF00626a), Color(0xFF008b95)],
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
                    final hasOfferProducts = _products.any((p) =>
                        p.category == banner.targetId &&
                        p.basePrice != null &&
                        p.basePrice! > p.price);
                    if (hasOfferProducts) {
                      context.go('/home/category/${banner.targetId}?onlyOffers=true');
                    }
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

  Widget _buildBrandFrontCard(Brand brand) {
    return GestureDetector(
      onTap: () => context.go('/home/brand/${brand.id}?name=${Uri.encodeComponent(brand.name)}'),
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
                    child: brand.image.startsWith('http')
                        ? Image.network(
                            brand.image,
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
                            brand.image,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                color: const Color(0xFF00626a).withValues(alpha: 0.1),
                                child: const Center(
                                  child: Icon(
                                    Icons.storefront,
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
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                  child: Text(
                    brand.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.hankenGrotesk(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF1a1c1c),
                      height: 1.2,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
            Positioned(
              top: 8,
              right: 8,
              child: GestureDetector(
                onTap: () => _toggleBrandFlip(brand.id),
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

  Widget _buildBrandBackCard(Brand brand) {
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
                Text(
                  brand.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.hankenGrotesk(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF1a1c1c),
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                Expanded(
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 24, right: 16),
                      child: Text(
                        (brand.description != null && brand.description!.isNotEmpty)
                            ? brand.description!
                            : 'Experience top quality products from ${brand.name}, trusted for freshness and purity.',
                        style: GoogleFonts.hankenGrotesk(
                          fontSize: 9,
                          color: const Color(0xFF5E5E5E),
                          fontWeight: FontWeight.w500,
                          height: 1.2,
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
              onTap: () => _toggleBrandFlip(brand.id),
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

class _ProductRow extends StatelessWidget {
  final Product product;
  final int qty;
  const _ProductRow({required this.product, required this.qty});

  @override
  Widget build(BuildContext context) {
    final cart = context.read<CartNotifier>();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEEEEEE)),
      ),
      child: Row(
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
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
                    : Image.asset(product.image, width: 80, height: 80, fit: BoxFit.cover),
              ),
              if (product.basePrice != null && product.basePrice! > product.price)
                Positioned(
                  top: 4,
                  left: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFBA1A1A),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '${(((product.basePrice! - product.price) / product.basePrice!) * 100).round()}% OFF',
                      style: GoogleFonts.hankenGrotesk(
                        color: Colors.white,
                        fontSize: 8,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(product.name,
                    style: GoogleFonts.hankenGrotesk(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF1a1c1c))),
                if (product.subName != null && product.subName!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(product.subName!,
                      style: GoogleFonts.hankenGrotesk(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF5E5E5E))),
                ],
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text('₹${product.price.toStringAsFixed(0)}',
                        style: GoogleFonts.hankenGrotesk(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: const Color(0xFF00626a))),
                    if (product.basePrice != null && product.basePrice! > product.price) ...[
                      const SizedBox(width: 4),
                      Text('₹${product.basePrice!.toStringAsFixed(0)}',
                          style: GoogleFonts.hankenGrotesk(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF9E9E9E),
                              decoration: TextDecoration.lineThrough)),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                if (product.netWeight != null && product.grossWeight != null)
                  Text(
                    'Net: ${product.netWeight!.toStringAsFixed(0)}${product.weightUnit ?? 'g'} | Gross: ${product.grossWeight!.toStringAsFixed(0)}${product.weightUnit ?? 'g'}',
                    style: GoogleFonts.hankenGrotesk(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF6E797A)),
                  )
                else
                  Text(
                    product.weight,
                    style: GoogleFonts.hankenGrotesk(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF6E797A)),
                  ),
              ],
            ),
          ),
          if (!product.inStock)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFEEEEEE),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text('Out of Stock',
                  style: GoogleFonts.hankenGrotesk(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF5E5E5E))),
            )
          else if (qty > 0)
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFF00626a),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(LucideIcons.minus,
                        size: 14, color: Colors.white),
                    onPressed: () => cart.removeItem(product),
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 32, minHeight: 32),
                  ),
                  Text('$qty',
                      style: GoogleFonts.hankenGrotesk(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w800)),
                  IconButton(
                    icon: const Icon(LucideIcons.plus,
                        size: 14, color: Colors.white),
                    onPressed: () {
                      cart.addItem(product);
                      UIHelpers.showProductAddedToast(context, product.name);
                    },
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 32, minHeight: 32),
                  ),
                ],
              ),
            )
          else
            ElevatedButton(
              onPressed: () {
                cart.addItem(product);
                UIHelpers.showProductAddedToast(context, product.name);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00626a),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                elevation: 0,
              ),
              child: Text('ADD',
                  style: GoogleFonts.hankenGrotesk(
                      fontSize: 12, fontWeight: FontWeight.w900)),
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

class _SkeletonLoader extends StatefulWidget {
  final double width;
  final double height;
  final BorderRadius borderRadius;

  const _SkeletonLoader({
    required this.width,
    required this.height,
    this.borderRadius = const BorderRadius.all(Radius.circular(8)),
  });

  @override
  State<_SkeletonLoader> createState() => _SkeletonLoaderState();
}

class _SkeletonLoaderState extends State<_SkeletonLoader> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.3, end: 0.8).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Opacity(
          opacity: _animation.value,
          child: Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: widget.borderRadius,
            ),
          ),
        );
      },
    );
  }
}
