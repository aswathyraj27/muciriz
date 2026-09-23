import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../state/cart_notifier.dart';
import '../theme/muciriz_theme.dart';
import '../utils/constants.dart';

class BottomNavShell extends StatelessWidget {
  final Widget child;
  const BottomNavShell({super.key, required this.child});

  static const _tabs = [
    Routes.home,
    Routes.cart,
    Routes.orders,
    Routes.offers,
    Routes.profile,
  ];

  int _locationToIndex(String location) {
    if (location.startsWith(Routes.home)) return 0;
    if (location.startsWith(Routes.cart)) return 1;
    if (location.startsWith(Routes.orders)) return 2;
    if (location.startsWith(Routes.offers)) return 3;
    if (location.startsWith(Routes.profile)) return 4;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).uri.toString();
    final currentIndex = _locationToIndex(location);
    final cartCount = context.watch<CartNotifier>().items.length;

    return Scaffold(
      body: child,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: currentIndex,
        onTap: (index) => context.go(_tabs[index]),
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: MucirizTheme.primary,
        unselectedItemColor: MucirizTheme.outline,
        selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w700),
        items: [
          const BottomNavigationBarItem(
              icon: Icon(LucideIcons.home), label: 'Home'),
          BottomNavigationBarItem(
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(LucideIcons.shoppingCart),
                if (cartCount > 0)
                  Positioned(
                    right: -8,
                    top: -6,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: MucirizTheme.primaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      constraints:
                          const BoxConstraints(minWidth: 16, minHeight: 16),
                      child: Text('$cartCount',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
              ],
            ),
            label: 'Cart',
          ),
          const BottomNavigationBarItem(
              icon: Icon(LucideIcons.scrollText), label: 'Orders'),
          const BottomNavigationBarItem(
              icon: Icon(LucideIcons.tag), label: 'Offers'),
          const BottomNavigationBarItem(
              icon: Icon(LucideIcons.user), label: 'Profile'),
        ],
      ),
    );
  }
}
