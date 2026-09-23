import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../models/types.dart';
import '../state/auth_notifier.dart';
import '../state/order_notifier.dart';
import '../utils/formatters.dart';

class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  String _activeFilter = 'NEW';
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadOrders();
    });
  }

  Future<void> _loadOrders() async {
    final auth = context.read<AuthNotifier>();
    if (auth.token != null && auth.token!.isNotEmpty) {
      await context.read<OrderNotifier>().fetchUserOrders(auth.token!);
    }
  }

  List<Order> _getFilteredOrders(List<Order> orders) {
    return orders.where((order) {
      final matchesSearch = order.orderNumber.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          order.id.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          order.items.any((item) => item.product.name.toLowerCase().contains(_searchQuery.toLowerCase()));

      if (!matchesSearch) return false;

      if (_activeFilter == 'NEW') {
        return order.status == OrderStatus.pending ||
            order.status == OrderStatus.confirmed ||
            order.status == OrderStatus.outForDelivery;
      } else if (_activeFilter == 'DELIVERED') {
        return order.status == OrderStatus.delivered ||
            order.status == OrderStatus.completed;
      }
      return true; // 'ALL'
    }).toList();
  }

  String _statusText(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return 'Pending';
      case OrderStatus.confirmed:
        return 'Processing';
      case OrderStatus.outForDelivery:
        return 'Out for Delivery';
      case OrderStatus.delivered:
        return 'Delivered';
      case OrderStatus.completed:
        return 'Completed';
      case OrderStatus.cancelled:
        return 'Cancelled';
    }
  }

  Color _statusColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return Colors.orange.shade800;
      case OrderStatus.confirmed:
      case OrderStatus.outForDelivery:
        return const Color(0xFF0e7c86);
      case OrderStatus.delivered:
      case OrderStatus.completed:
        return Colors.green.shade800;
      case OrderStatus.cancelled:
        return const Color(0xFFBA1A1A);
    }
  }

  Widget _buildFilterChip(String filterKey, String label) {
    final isSelected = _activeFilter == filterKey;
    return ChoiceChip(
      label: Text(label, style: GoogleFonts.hankenGrotesk(
        color: isSelected ? Colors.white : const Color(0xFF1a1c1c),
        fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
        fontSize: 12,
      )),
      selected: isSelected,
      selectedColor: const Color(0xFF00626a),
      backgroundColor: Colors.white,
      checkmarkColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isSelected ? const Color(0xFF00626a) : const Color(0xFFEEEEEE),
        ),
      ),
      onSelected: (selected) {
        if (selected) {
          setState(() {
            _activeFilter = filterKey;
          });
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final orderNotifier = context.watch<OrderNotifier>();
    final orders = orderNotifier.orders;
    final isLoading = orderNotifier.isLoading;
    final errorMessage = orderNotifier.errorMessage;

    final filtered = _getFilteredOrders(orders);

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text('Your Orders',
            style: GoogleFonts.hankenGrotesk(
                color: const Color(0xFF1a1c1c),
                fontWeight: FontWeight.w900,
                fontSize: 18)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(color: Colors.grey.shade200, height: 1.0),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                TextField(
                  onChanged: (val) => setState(() => _searchQuery = val),
                  style: GoogleFonts.hankenGrotesk(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1a1c1c),
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search order ID, product name...',
                    hintStyle: GoogleFonts.hankenGrotesk(
                      color: const Color(0xFF8E8E8E),
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                    prefixIcon: const Icon(LucideIcons.search, color: Color(0xFF8E8E8E), size: 18),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFEEEEEE)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFF00626a)),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildFilterChip('NEW', 'New Orders (${orders.where((o) => o.status == OrderStatus.pending || o.status == OrderStatus.confirmed || o.status == OrderStatus.outForDelivery).length})'),
                      const SizedBox(width: 8),
                      _buildFilterChip('DELIVERED', 'Delivered (${orders.where((o) => o.status == OrderStatus.delivered || o.status == OrderStatus.completed).length})'),
                      const SizedBox(width: 8),
                      _buildFilterChip('ALL', 'All Orders (${orders.length})'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadOrders,
              color: const Color(0xFF00626a),
              child: isLoading && filtered.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00626a)),
                      ),
                    )
                  : errorMessage != null && filtered.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 80.0, horizontal: 24.0),
                              child: Center(
                                child: Column(
                                  children: [
                                    const Icon(LucideIcons.frown, size: 48, color: Color(0xFF6E797A)),
                                    const SizedBox(height: 16),
                                    Text(
                                      errorMessage,
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.hankenGrotesk(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFFBA1A1A),
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    ElevatedButton(
                                      onPressed: _loadOrders,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF00626a),
                                      ),
                                      child: const Text('Try Again'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        )
                      : filtered.isEmpty
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 80.0, horizontal: 24.0),
                                  child: Center(
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(20),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF00626a).withValues(alpha: 0.06),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(LucideIcons.scrollText,
                                              color: Color(0xFF00626a), size: 40),
                                        ),
                                        const SizedBox(height: 18),
                                        Text('No orders yet',
                                            style: GoogleFonts.hankenGrotesk(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w800,
                                                color: const Color(0xFF1a1c1c))),
                                        const SizedBox(height: 6),
                                        Text('No orders matching this filter were found.',
                                            textAlign: TextAlign.center,
                                            style: GoogleFonts.hankenGrotesk(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w500,
                                                color: const Color(0xFF5E5E5E))),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              itemCount: filtered.length,
                              separatorBuilder: (c, i) => const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final order = filtered[index];
                                final totalQty = order.itemCount;
                                return GestureDetector(
                                  onTap: () => context.go('/orders/${order.id}'),
                                  child: Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(color: const Color(0xFFEEEEEE)),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(order.orderNumber.startsWith('#') ? order.orderNumber : '#${order.orderNumber}',
                                                    style: GoogleFonts.hankenGrotesk(
                                                        fontSize: 14,
                                                        fontWeight: FontWeight.w900,
                                                        color: const Color(0xFF1a1c1c))),
                                                const SizedBox(height: 2),
                                                Text(formatDateTime(order.createdAt),
                                                    style: GoogleFonts.hankenGrotesk(
                                                        fontSize: 11,
                                                        fontWeight: FontWeight.w500,
                                                        color: const Color(0xFF5E5E5E))),
                                              ],
                                            ),
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                  horizontal: 10, vertical: 4),
                                              decoration: BoxDecoration(
                                                color: _statusColor(order.status)
                                                    .withValues(alpha: 0.1),
                                                borderRadius: BorderRadius.circular(20),
                                              ),
                                              child: Text(_statusText(order.status),
                                                  style: GoogleFonts.hankenGrotesk(
                                                      fontSize: 10,
                                                      fontWeight: FontWeight.w800,
                                                      color: _statusColor(order.status))),
                                            ),
                                          ],
                                        ),
                                        const Padding(
                                          padding: EdgeInsets.symmetric(vertical: 12.0),
                                          child:
                                              Divider(height: 1, color: Color(0xFFEEEEEE)),
                                        ),
                                        Row(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                      order.items
                                                          .map((e) =>
                                                              '${e.product.name} (x${e.quantity})')
                                                          .join(', '),
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: GoogleFonts.hankenGrotesk(
                                                          fontSize: 12,
                                                          fontWeight: FontWeight.w600,
                                                          color: const Color(0xFF1a1c1c))),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                      '$totalQty items • Total: ${formatCurrency(order.total)}',
                                                      style: GoogleFonts.hankenGrotesk(
                                                          fontSize: 11,
                                                          fontWeight: FontWeight.w500,
                                                          color: const Color(0xFF5E5E5E))),
                                                ],
                                              ),
                                            ),
                                            const Icon(LucideIcons.chevronRight,
                                                color: Color(0xFF00626a)),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
            ),
          ),
        ],
      ),
    );
  }
}
