import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../theme/muciriz_theme.dart';
import '../utils/constants.dart';
import '../utils/api_service.dart';
import '../state/auth_notifier.dart';

class NotificationItemModel {
  final String id;
  final String title;
  final String message;
  final String time;
  final String? type;
  final String? relatedOrderId;
  final String? relatedOfferId;
  bool isUnread;
  final IconData icon;

  NotificationItemModel({
    required this.id,
    required this.title,
    required this.message,
    required this.time,
    this.type,
    this.relatedOrderId,
    this.relatedOfferId,
    required this.isUnread,
    required this.icon,
  });
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  List<NotificationItemModel> _items = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadNotifications();
    });
  }

  Future<void> _loadNotifications() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final auth = context.read<AuthNotifier>();
    final token = auth.token ?? '';
    if (token.isEmpty) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Please log in to view notifications.';
      });
      return;
    }

    try {
      final rawData = await ApiService.getNotifications(token);
      final mappedItems = rawData.map((n) {
        return NotificationItemModel(
          id: n['id'] ?? '',
          title: n['title'] ?? 'Notification',
          message: n['message'] ?? '',
          time: _formatTime(n['createdAt']),
          type: n['type'],
          relatedOrderId: n['relatedOrderId'],
          relatedOfferId: n['relatedOfferId'],
          isUnread: n['isRead'] != true,
          icon: _getIconForType(n['type']),
        );
      }).toList();

      if (!mounted) return;
      setState(() {
        _items = mappedItems;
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

  String _formatTime(String? createdAtStr) {
    if (createdAtStr == null) return 'Recently';
    try {
      final dateTime = DateTime.parse(createdAtStr);
      final diff = DateTime.now().difference(dateTime);
      if (diff.inMinutes < 1) return 'Just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      if (diff.inDays < 7) return '${diff.inDays}d ago';
      return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
    } catch (_) {
      return 'Recently';
    }
  }

  IconData _getIconForType(String? type) {
    switch (type) {
      case 'OrderStatus':
        return Icons.local_shipping_outlined;
      case 'Offer':
        return Icons.local_offer_outlined;
      default:
        return Icons.campaign_outlined;
    }
  }

  Future<void> _markItemAsRead(NotificationItemModel item) async {
    if (!item.isUnread) return;
    final auth = context.read<AuthNotifier>();
    final token = auth.token ?? '';
    setState(() {
      item.isUnread = false;
    });

    if (token.isNotEmpty) {
      try {
        await ApiService.markNotificationAsRead(token, item.id);
      } catch (_) {
        // Ignore background errors if state updated locally
      }
    }
  }

  Future<void> _markAllRead() async {
    final auth = context.read<AuthNotifier>();
    final token = auth.token ?? '';
    final unreadItems = _items.where((i) => i.isUnread).toList();
    
    setState(() {
      for (final item in _items) {
        item.isUnread = false;
      }
    });

    if (token.isNotEmpty) {
      for (final item in unreadItems) {
        try {
          await ApiService.markNotificationAsRead(token, item.id);
        } catch (_) {}
      }
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All notifications marked as read')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(Routes.home);
            }
          },
        ),
        title: const Text('Notifications',
            style: TextStyle(color: MucirizTheme.onSurface)),
        actions: [
          if (_items.any((i) => i.isUnread))
            TextButton(
              onPressed: _markAllRead,
              child: const Text('Mark all read',
                  style: TextStyle(
                      color: MucirizTheme.primaryContainer,
                      fontWeight: FontWeight.bold)),
            ),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(color: Colors.grey.shade200, height: 1.0),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _loadNotifications,
        color: MucirizTheme.primary,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: MucirizTheme.primary),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: MucirizTheme.outline),
              const SizedBox(height: 16),
              Text(_errorMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: MucirizTheme.onSurfaceVariant)),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loadNotifications,
                style: ElevatedButton.styleFrom(
                  backgroundColor: MucirizTheme.primary,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (_items.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 120),
          Center(
            child: Column(
              children: [
                Icon(Icons.notifications_none, size: 64, color: MucirizTheme.outline),
                SizedBox(height: 16),
                Text(
                  'No notifications yet',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: MucirizTheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 24.0),
      itemCount: _items.length,
      itemBuilder: (context, index) => _buildNotificationCard(_items[index]),
    );
  }

  void _handleNotificationTap(NotificationItemModel item) {
    _markItemAsRead(item);

    if (item.type == 'Offer') {
      context.go(Routes.offers);
    } else if (item.type == 'OrderStatus') {
      if (item.relatedOrderId != null && item.relatedOrderId!.isNotEmpty) {
        context.push('/orders/${item.relatedOrderId}');
      } else {
        context.go(Routes.orders);
      }
    } else {
      context.go(Routes.home);
    }
  }

  Widget _buildNotificationCard(NotificationItemModel item) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: InkWell(
        onTap: () => _handleNotificationTap(item),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(16.0),
          decoration: BoxDecoration(
            color: MucirizTheme.surfaceLowest,
            border: Border.all(
                color: item.isUnread
                    ? MucirizTheme.primary.withValues(alpha: 0.3)
                    : Colors.grey.shade200),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: item.isUnread
                      ? MucirizTheme.primary.withValues(alpha: 0.1)
                      : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(item.icon,
                    color: item.isUnread
                        ? MucirizTheme.primary
                        : Colors.grey.shade600,
                    size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(item.title,
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: item.isUnread
                                      ? FontWeight.bold
                                      : FontWeight.w600,
                                  color: MucirizTheme.onSurface)),
                        ),
                        Text(item.time,
                            style: const TextStyle(
                                fontSize: 12, color: MucirizTheme.outline)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(item.message,
                        style: const TextStyle(
                            fontSize: 14,
                            color: MucirizTheme.onSurfaceVariant)),
                  ],
                ),
              ),
              if (item.isUnread) ...[
                const SizedBox(width: 8),
                Container(
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(
                      color: MucirizTheme.primary, shape: BoxShape.circle),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
