import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../app_router.dart';
import '../utils/constants.dart';

// Top-level background message handler for customer app
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  debugPrint('Handling customer background message: ${message.messageId}');
  // System displays notification messages automatically
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  bool _isInitialized = false;

  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // 1. Request Notification Permissions
      await _fcm.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      // Set background message handler
      FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

      // 2. Configure Foreground Listeners
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        debugPrint('Got customer message in foreground: ${message.messageId}');
        final notification = message.notification;
        if (notification != null) {
          _showForegroundNotificationBanner(
            notification.title ?? 'New Notification',
            notification.body ?? '',
            message,
          );
        }
      });

      // 3. Configure App Open Listeners (when notification is clicked)
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        debugPrint('Customer app opened via notification click: ${message.messageId}');
        _handleNotificationClick(message);
      });

      // Check if app was opened from terminated state via notification click
      final initialMessage = await _fcm.getInitialMessage();
      if (initialMessage != null) {
        _handleNotificationClick(initialMessage);
      }

      // 4. Subscribe to global customers topic
      await _fcm.subscribeToTopic('all_customers');
      debugPrint('🔔 [FCM SUCCESS] Subscribed to all_customers topic');

      _isInitialized = true;
      debugPrint('🔔 [FCM SUCCESS] Customer FCM Notification Service initialized.');
    } catch (e) {
      debugPrint('❌ [FCM ERROR] Failed to initialize Customer FCM Notification Service: $e');
    }
  }

  // Handle location subscription switching
  Future<void> updateLocationSubscription(String? oldLocationId, String? newLocationId) async {
    if (oldLocationId == newLocationId) return;
    try {
      if (oldLocationId != null && oldLocationId.isNotEmpty) {
        final oldTopic = 'location_$oldLocationId';
        await _fcm.unsubscribeFromTopic(oldTopic);
        debugPrint('🔕 [FCM SUCCESS] Unsubscribed from topic: $oldTopic');
      }
      if (newLocationId != null && newLocationId.isNotEmpty) {
        final newTopic = 'location_$newLocationId';
        await _fcm.subscribeToTopic(newTopic);
        debugPrint('🔔 [FCM SUCCESS] Subscribed to topic: $newTopic');
      }
    } catch (e) {
      debugPrint('❌ [FCM ERROR] Error updating location subscription: $e');
    }
  }

  // Handle click on notification and route user
  void _handleNotificationClick(RemoteMessage message) {
    try {
      final context = rootNavigatorKey.currentContext;
      if (context != null) {
        final data = message.data;
        final screen = data['screen'];
        debugPrint('Notification clicked with screen: $screen, data: $data');

        if (screen == '/offer_details') {
          final offerId = data['offerId'];
          if (offerId != null && offerId.isNotEmpty) {
            context.go('/offer_details/$offerId');
            debugPrint('Navigated customer to Offer Details: $offerId');
            return;
          }
        } else if (screen == '/order_details') {
          final orderId = data['orderId'];
          if (orderId != null && orderId.isNotEmpty) {
            context.go('/orders/$orderId');
            debugPrint('Navigated customer to Order Details: $orderId');
            return;
          }
        }

        // Fallback / Default: Navigate to general notifications inbox or home feed
        if (screen == '/notifications' || screen == Routes.notifications) {
          context.go(Routes.notifications);
          debugPrint('Navigated customer to Notifications screen');
        } else {
          // If unrecognized or no screen, navigate to Notifications screen (fallback)
          context.go(Routes.notifications);
          debugPrint('Navigated customer to general Notifications screen (fallback)');
        }
      } else {
        debugPrint('Could not navigate: context is null');
      }
    } catch (e) {
      debugPrint('Error routing notification click: $e');
    }
  }

  // Show a beautiful in-app overlay banner for foreground notifications
  void _showForegroundNotificationBanner(String title, String body, RemoteMessage message) {
    final context = rootNavigatorKey.currentContext;
    if (context == null) return;

    OverlayState? overlayState = Overlay.of(context);
    late OverlayEntry overlayEntry;

    overlayEntry = OverlayEntry(
      builder: (context) {
        return Positioned(
          top: MediaQuery.of(context).padding.top + 10,
          left: 16,
          right: 16,
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: InkWell(
                onTap: () {
                  if (overlayEntry.mounted) {
                    overlayEntry.remove();
                  }
                  _handleNotificationClick(message);
                },
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: const BoxDecoration(
                        color: Color(0xFF00626A),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.notifications_active,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1A1C1C),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            body,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF5E5E5E),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 18, color: Color(0xFF6E797A)),
                      onPressed: () {
                        if (overlayEntry.mounted) {
                          overlayEntry.remove();
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );

    overlayState.insert(overlayEntry);

    // Auto dismiss after 4 seconds
    Timer(const Duration(seconds: 4), () {
      if (overlayEntry.mounted) {
        overlayEntry.remove();
      }
    });
  }
}
