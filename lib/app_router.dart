import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'state/auth_notifier.dart';
import 'utils/constants.dart';
import 'widgets/bottom_nav_shell.dart';
import 'screens/splash_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/registration_screen.dart';
import 'screens/otp_screen.dart';
import 'screens/category_home_screen.dart';
import 'screens/brand_categories_screen.dart';
import 'screens/product_list_screen.dart';
import 'screens/cart_checkout_screen.dart';
import 'screens/order_confirmation_screen.dart';
import 'screens/order_history_screen.dart';
import 'screens/order_detail_screen.dart';
import 'screens/offers_screen.dart';
import 'screens/offer_detail_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/static_pages_screen.dart';
import 'screens/error_states_screen.dart';

class AppRouter {
  static bool _isAuthRoute(String location) {
    return location.startsWith(Routes.splash) ||
        location.startsWith(Routes.onboarding) ||
        location.startsWith(Routes.register) ||
        location.startsWith(Routes.otp);
  }

  static GoRouter createRouter(AuthNotifier authNotifier) {
    return GoRouter(
      navigatorKey: rootNavigatorKey,
      initialLocation: Routes.splash,
      refreshListenable: authNotifier,
      redirect: (context, state) {
        final isAuthenticated = authNotifier.isAuthenticated;
        final location = state.matchedLocation;
        final onAuthRoute = _isAuthRoute(location);

        // Allow splash to run its own navigation logic.
        if (location == Routes.splash) return null;

        if (!isAuthenticated && !onAuthRoute) {
          return Routes.splash;
        }
        if (isAuthenticated && onAuthRoute) {
          return Routes.home;
        }
        return null;
      },
      routes: [
        GoRoute(
          path: Routes.splash,
          builder: (context, state) => const SplashScreen(),
        ),
        GoRoute(
          path: Routes.onboarding,
          builder: (context, state) => const OnboardingScreen(),
        ),
        GoRoute(
          path: Routes.register,
          builder: (context, state) => const RegistrationScreen(),
        ),
        GoRoute(
          path: Routes.otp,
          builder: (context, state) => const OtpScreen(),
        ),
        // Shell with bottom nav for the 5 main tabs.
        ShellRoute(
          builder: (context, state, child) => BottomNavShell(child: child),
          routes: [
            GoRoute(
              path: Routes.home,
              builder: (context, state) => const CategoryHomeScreen(),
              routes: [
                GoRoute(
                  path: 'brand/:brandId',
                  parentNavigatorKey: rootNavigatorKey,
                  builder: (context, state) => BrandCategoriesScreen(
                    brandId: state.pathParameters['brandId']!,
                    brandName: state.uri.queryParameters['name'],
                  ),
                ),
                GoRoute(
                  path: 'category/:id',
                  parentNavigatorKey: rootNavigatorKey,
                  builder: (context, state) {
                    final onlyOffers = state.uri.queryParameters['onlyOffers'] == 'true';
                    return ProductListScreen(
                      categoryId: state.pathParameters['id']!,
                      showOnlyOffers: onlyOffers,
                      categoryName: state.uri.queryParameters['name'],
                    );
                  },
                ),
              ],
            ),
            GoRoute(
              path: Routes.cart,
              builder: (context, state) => const CartCheckoutScreen(),
            ),
            GoRoute(
              path: Routes.orders,
              builder: (context, state) => const OrderHistoryScreen(),
            ),
            GoRoute(
              path: Routes.offers,
              builder: (context, state) => const OffersScreen(),
            ),
            GoRoute(
              path: Routes.profile,
              builder: (context, state) => const ProfileScreen(),
            ),
          ],
        ),
        // Full-screen routes (outside the bottom nav shell).
        GoRoute(
          path: Routes.confirmation,
          builder: (context, state) => OrderConfirmationScreen(
            orderId: state.uri.queryParameters['orderId'] ?? '',
          ),
        ),
        GoRoute(
          path: '/orders/:id',
          builder: (context, state) => OrderDetailScreen(
            orderId: state.pathParameters['id']!,
          ),
        ),
        GoRoute(
          path: '/offer_details/:id',
          builder: (context, state) => OfferDetailScreen(
            offerId: state.pathParameters['id']!,
          ),
        ),
        GoRoute(
          path: Routes.settings,
          builder: (context, state) => const SettingsScreen(),
        ),
        GoRoute(
          path: Routes.notifications,
          builder: (context, state) => const NotificationsScreen(),
        ),
        GoRoute(
          path: Routes.privacy,
          builder: (context, state) =>
              const StaticPagesScreen(pageType: StaticPageType.privacy),
        ),
        GoRoute(
          path: Routes.terms,
          builder: (context, state) =>
              const StaticPagesScreen(pageType: StaticPageType.terms),
        ),
        GoRoute(
          path: Routes.about,
          builder: (context, state) =>
              const StaticPagesScreen(pageType: StaticPageType.about),
        ),
        GoRoute(
          path: Routes.connectionError,
          builder: (context, state) => const ErrorStatesScreen(),
        ),
      ],
    );
  }
}

final GlobalKey<NavigatorState> rootNavigatorKey =
    GlobalKey<NavigatorState>();
