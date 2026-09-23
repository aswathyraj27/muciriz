import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'services/notification_service.dart';
import 'app_router.dart';
import 'state/auth_notifier.dart';
import 'state/cart_notifier.dart';
import 'state/order_notifier.dart';
import 'theme/muciriz_theme.dart';

import 'dart:async';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  debugPrint('Starting Muciriz Customer App...');
  try {
    debugPrint('Initializing Firebase...');
    await Firebase.initializeApp().timeout(
      const Duration(seconds: 5),
      onTimeout: () {
        debugPrint('Firebase initialization timed out.');
        throw TimeoutException('Firebase took too long to initialize');
      },
    );
    debugPrint('Firebase initialized successfully.');
    
    debugPrint('Initializing NotificationService asynchronously...');
    NotificationService().initialize().catchError((e) {
      debugPrint('Failed to initialize NotificationService: $e');
    });
  } catch (e) {
    debugPrint('Firebase/FCM failed to initialize: $e');
  }
  debugPrint('Calling runApp(MucirizRoot)...');
  runApp(const MucirizRoot());
}

class MucirizRoot extends StatelessWidget {
  const MucirizRoot({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthNotifier()),
        ChangeNotifierProvider(create: (_) => CartNotifier()),
        ChangeNotifierProxyProvider<CartNotifier, OrderNotifier>(
          create: (ctx) => OrderNotifier(ctx.read<CartNotifier>()),
          update: (_, cart, prev) =>
              (prev ?? OrderNotifier(cart))..updateCart(cart),
        ),
      ],
      child: const MucirizApp(),
    );
  }
}

class MucirizApp extends StatefulWidget {
  const MucirizApp({super.key});

  @override
  State<MucirizApp> createState() => _MucirizAppState();
}

class _MucirizAppState extends State<MucirizApp> {
  late final _router = AppRouter.createRouter(context.read<AuthNotifier>());

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Muciriz',
      debugShowCheckedModeBanner: false,
      theme: MucirizTheme.lightTheme,
      routerConfig: _router,
      builder: (context, child) {
        final mediaQueryData = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQueryData.copyWith(
            textScaler: TextScaler.linear(mediaQueryData.textScaler.scale(1.0) * 1.1),
          ),
          child: child!,
        );
      },
    );
  }
}
