import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/types.dart';
import '../state/auth_notifier.dart';
import '../state/order_notifier.dart';
import '../utils/api_service.dart';

class OrderDetailScreen extends StatefulWidget {
  final String orderId;
  const OrderDetailScreen({super.key, required this.orderId});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  bool _isLoading = true;
  bool _isCancelling = false;
  String? _errorMessage;
  Order? _order;

  Future<void> _downloadBill() async {
    final order = _order;
    if (order == null) return;

    final auth = context.read<AuthNotifier>();
    final token = auth.token;
    final urlString = ApiService.getInvoiceUrl(order.id, token);
    final uri = Uri.parse(urlString);

    try {
      bool launched = false;
      if (await canLaunchUrl(uri)) {
        launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      if (!launched) {
        launched = await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(LucideIcons.fileText, color: Colors.white),
              const SizedBox(width: 8),
              Text(
                'Opening invoice PDF...',
                style: GoogleFonts.hankenGrotesk(color: Colors.white),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF00626a),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final errStr = e.toString();
      final isChannelError = errStr.contains('channel-error') || errStr.contains('Unable to establish connection');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isChannelError
                ? 'Please restart/rebuild the app to enable native PDF download plugin.'
                : 'Could not open invoice: $e',
            style: GoogleFonts.hankenGrotesk(color: Colors.white),
          ),
          backgroundColor: Colors.red.shade800,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadOrderDetail();
    });
  }

  Future<void> _loadOrderDetail() async {
    final auth = context.read<AuthNotifier>();
    final orderNotifier = context.read<OrderNotifier>();

    if (auth.token == null || auth.token!.isEmpty) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'User not logged in';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final order = await orderNotifier.fetchOrderDetails(auth.token!, widget.orderId);
      setState(() {
        _order = order;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  Future<void> _confirmAndCancelOrder() async {
    final order = _order;
    if (order == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            'Cancel Order?',
            style: GoogleFonts.hankenGrotesk(
              fontWeight: FontWeight.w900,
              color: const Color(0xFF1a1c1c),
            ),
          ),
          content: Text(
            'Are you sure you want to cancel Order #${order.orderNumber}? This action cannot be undone.',
            style: GoogleFonts.hankenGrotesk(
              fontSize: 14,
              color: const Color(0xFF5E5E5E),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(
                'Keep Order',
                style: GoogleFonts.hankenGrotesk(
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF00626a),
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFBA1A1A),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: Text(
                'Yes, Cancel Order',
                style: GoogleFonts.hankenGrotesk(
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;
    if (!mounted) return;

    final auth = context.read<AuthNotifier>();
    final orderNotifier = context.read<OrderNotifier>();
    if (auth.token == null || auth.token!.isEmpty) return;

    setState(() => _isCancelling = true);

    try {
      await orderNotifier.cancelOrder(auth.token!, order.id, 'Customer cancelled from app');
      if (!mounted) return;
      setState(() => _isCancelling = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(LucideIcons.checkCircle, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Text(
                'Order #${order.orderNumber} cancelled successfully',
                style: GoogleFonts.hankenGrotesk(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          backgroundColor: const Color(0xFFBA1A1A),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );

      _loadOrderDetail();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isCancelling = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceAll('Exception: ', ''),
            style: GoogleFonts.hankenGrotesk(fontWeight: FontWeight.w600),
          ),
          backgroundColor: Colors.red.shade800,
        ),
      );
    }
  }

  Widget _timelineStep(String title, String time, bool isDone, bool isLast) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDone ? const Color(0xFF00626a) : Colors.white,
                border:
                    Border.all(color: const Color(0xFF00626a), width: 2),
              ),
              child: isDone
                  ? const Icon(LucideIcons.check,
                      color: Colors.white, size: 10)
                  : null,
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 36,
                color: isDone
                    ? const Color(0xFF00626a)
                    : const Color(0xFFBDC9CA),
              ),
          ],
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: GoogleFonts.hankenGrotesk(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: isDone
                          ? const Color(0xFF1a1c1c)
                          : const Color(0xFF5E5E5E))),
              const SizedBox(height: 2),
              Text(time,
                  style: GoogleFonts.hankenGrotesk(
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: isDone
                          ? const Color(0xFF0e7c86)
                          : const Color(0xFF6E797A))),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ],
    );
  }

  Widget _summaryRow(String label, String value, {bool isDiscount = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: GoogleFonts.hankenGrotesk(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF5E5E5E))),
        Text(value,
            style: GoogleFonts.hankenGrotesk(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isDiscount ? const Color(0xFF16A34A) : const Color(0xFF1a1c1c))),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(LucideIcons.arrowLeft, color: Color(0xFF1a1c1c)),
            onPressed: () => context.go('/orders'),
          ),
          title: Text('Order Details',
              style: GoogleFonts.hankenGrotesk(fontWeight: FontWeight.w900)),
        ),
        body: const Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00626a)),
          ),
        ),
      );
    }

    if (_errorMessage != null || _order == null) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(LucideIcons.arrowLeft, color: Color(0xFF1a1c1c)),
            onPressed: () => context.go('/orders'),
          ),
          title: Text('Order Details',
              style: GoogleFonts.hankenGrotesk(fontWeight: FontWeight.w900)),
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
                  _errorMessage ?? 'Order not found',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.hankenGrotesk(
                      color: const Color(0xFFBA1A1A),
                      fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _loadOrderDetail,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00626a),
                  ),
                  child: const Text('Try Again'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final order = _order!;

    // Status evaluation
    final isPending = order.status == OrderStatus.pending; // Not confirmed by backend yet
    final isCancelled = order.status == OrderStatus.cancelled;
    final isConfirmed = order.status == OrderStatus.confirmed || 
                        order.status == OrderStatus.outForDelivery || 
                        order.status == OrderStatus.delivered || 
                        order.status == OrderStatus.completed;
    final isOutForDelivery = order.status == OrderStatus.outForDelivery || 
                             order.status == OrderStatus.delivered || 
                             order.status == OrderStatus.completed;
    final isDelivered = order.status == OrderStatus.delivered || 
                        order.status == OrderStatus.completed;

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft, color: Color(0xFF1a1c1c)),
          onPressed: () => context.go('/orders'),
        ),
        title: Text('Track Order',
            style: GoogleFonts.hankenGrotesk(
                color: const Color(0xFF1a1c1c),
                fontWeight: FontWeight.w900,
                fontSize: 18)),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadOrderDetail,
          color: const Color(0xFF00626a),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              // Order ID & Status Header Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFEEEEEE)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Order ID: ${order.orderNumber.startsWith('#') ? order.orderNumber : '#${order.orderNumber}'}',
                            style: GoogleFonts.hankenGrotesk(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: const Color(0xFF1a1c1c)),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Delivery Slot: ${order.deliverySlot.date} | ${order.deliverySlot.timeRange}',
                            style: GoogleFonts.hankenGrotesk(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF5E5E5E)),
                          ),
                        ],
                      ),
                    ),
                    // Status Badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isCancelled
                            ? Colors.red.shade50
                            : (order.status == OrderStatus.completed
                                ? Colors.green.shade50
                                : (order.status == OrderStatus.delivered
                                    ? Colors.teal.shade50
                                    : (order.status == OrderStatus.outForDelivery
                                        ? Colors.indigo.shade50
                                        : (isPending
                                            ? Colors.amber.shade50
                                            : const Color(0xFF00626a).withValues(alpha: 0.1))))),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        isCancelled
                            ? 'Cancelled'
                            : (order.status == OrderStatus.completed
                                ? 'Completed'
                                : (order.status == OrderStatus.delivered
                                    ? 'Delivered'
                                    : (order.status == OrderStatus.outForDelivery
                                        ? 'Out for Delivery'
                                        : (isPending ? 'Pending Confirmation' : 'Confirmed')))),
                        style: GoogleFonts.hankenGrotesk(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: isCancelled
                              ? Colors.red.shade800
                              : (order.status == OrderStatus.completed
                                  ? Colors.green.shade800
                                  : (order.status == OrderStatus.delivered
                                      ? Colors.teal.shade800
                                      : (order.status == OrderStatus.outForDelivery
                                          ? Colors.indigo.shade800
                                          : (isPending ? Colors.amber.shade900 : const Color(0xFF00626a))))),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Live Cold-Chain Tracking Section
              Text('Live Cold-Chain Tracking',
                  style: GoogleFonts.hankenGrotesk(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF1a1c1c))),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFEEEEEE)),
                ),
                child: Column(
                  children: [
                    _timelineStep(
                      'Order Received',
                      isPending ? 'Awaiting Backend Confirmation' : 'Done',
                      true,
                      false,
                    ),
                    _timelineStep(
                      'Order Confirmed',
                      isConfirmed ? 'Done' : (isCancelled ? 'Cancelled' : 'Pending'),
                      isConfirmed,
                      false,
                    ),
                    _timelineStep(
                      isCancelled ? 'Order Cancelled' : 'Out for Delivery',
                      isCancelled
                          ? 'Cancelled'
                          : (isDelivered ? 'Done' : (isOutForDelivery ? 'In Progress' : 'Pending')),
                      isDelivered || isCancelled,
                      isCancelled,
                    ),
                    if (!isCancelled) ...[
                      _timelineStep(
                        'Delivered',
                        order.status == OrderStatus.completed
                            ? 'Done'
                            : (order.status == OrderStatus.delivered
                                ? 'Done'
                                : (order.status == OrderStatus.outForDelivery ? 'In Progress' : 'Pending')),
                        order.status == OrderStatus.delivered || order.status == OrderStatus.completed,
                        false,
                      ),
                      _timelineStep(
                        'Completed',
                        order.status == OrderStatus.completed
                            ? 'Done'
                            : (order.status == OrderStatus.delivered ? 'In Progress' : 'Pending'),
                        order.status == OrderStatus.completed,
                        true,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Bill Summary & Items
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Bill Summary & Items',
                      style: GoogleFonts.hankenGrotesk(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF1a1c1c))),
                  if (order.status != OrderStatus.cancelled)
                    InkWell(
                      onTap: _downloadBill,
                      child: Row(
                        children: [
                          const Icon(
                            LucideIcons.download,
                            size: 14,
                            color: Color(0xFF00626a),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Download Bill',
                            style: GoogleFonts.hankenGrotesk(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF00626a),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFEEEEEE)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Table Header
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                      decoration: const BoxDecoration(
                        color: Color(0xFF00626a),
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(8),
                          topRight: Radius.circular(8),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 40,
                            child: Text(
                              'Product (Item)',
                              style: GoogleFonts.hankenGrotesk(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 20,
                            child: Text(
                              'Unit Price',
                              textAlign: TextAlign.right,
                              style: GoogleFonts.hankenGrotesk(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 15,
                            child: Text(
                              'GST %',
                              textAlign: TextAlign.right,
                              style: GoogleFonts.hankenGrotesk(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 10,
                            child: Text(
                              'Qty',
                              textAlign: TextAlign.right,
                              style: GoogleFonts.hankenGrotesk(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 25,
                            child: Text(
                              'Selling Price',
                              textAlign: TextAlign.right,
                              style: GoogleFonts.hankenGrotesk(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Table Rows
                    ...order.items.map((item) {
                      final double unitPrice = item.unitPrice ?? item.product.price;
                      final double gst = item.gstPercent ?? (item.product.gstPercent?.toDouble() ?? 0.0);
                      final int qty = item.quantity;
                      final double sellingPrice = item.lineTotalWithGst ?? (item.product.price * qty);

                      final int discountPercent = item.discountPercent ?? 0;
                      final bool isMembership = item.isMembershipDiscount ?? false;

                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: Color(0xFFEEEEEE)),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 40,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.product.name,
                                    style: GoogleFonts.hankenGrotesk(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF1a1c1c),
                                    ),
                                  ),
                                  if (discountPercent > 0) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      isMembership
                                          ? '[Membership Disc: $discountPercent%]'
                                          : '[Promo Offer: $discountPercent% OFF]',
                                      style: GoogleFonts.hankenGrotesk(
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                        color: const Color(0xFF16A34A),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            Expanded(
                              flex: 20,
                              child: Text(
                                '₹${unitPrice.toStringAsFixed(2)}',
                                textAlign: TextAlign.right,
                                style: GoogleFonts.hankenGrotesk(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF1a1c1c),
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 15,
                              child: Text(
                                '${gst.toStringAsFixed(0)}%',
                                textAlign: TextAlign.right,
                                style: GoogleFonts.hankenGrotesk(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF1a1c1c),
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 10,
                              child: Text(
                                '$qty',
                                textAlign: TextAlign.right,
                                style: GoogleFonts.hankenGrotesk(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF1a1c1c),
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 25,
                              child: Text(
                                '₹${sellingPrice.toStringAsFixed(2)}',
                                textAlign: TextAlign.right,
                                style: GoogleFonts.hankenGrotesk(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF1a1c1c),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                    const SizedBox(height: 16),
                    Builder(
                      builder: (context) {
                        final Map<double, double> gstSummaryMap = {};
                        for (var item in order.items) {
                          final double gstRate = item.gstPercent ?? (item.product.gstPercent?.toDouble() ?? 0.0);
                          final int qty = item.quantity;
                          final double lineTotalWithGst = item.lineTotalWithGst ?? (item.product.price * qty);
                          final double unitPrice = item.unitPrice ?? item.product.price;
                          final double lineTotalBase = unitPrice * qty;
                          final double gstAmt = lineTotalWithGst - lineTotalBase;
                          if (gstRate > 0 && gstAmt > 0) {
                            gstSummaryMap[gstRate] = (gstSummaryMap[gstRate] ?? 0.0) + gstAmt;
                          }
                        }

                        final double deliveryFee = (order.total - (order.subtotal + order.taxes - order.discount)).clamp(0.0, double.infinity);

                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 1,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'GST Summary:',
                                    style: GoogleFonts.hankenGrotesk(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFF1a1c1c),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  if (gstSummaryMap.isEmpty)
                                    Text(
                                      'No GST applicable items',
                                      style: GoogleFonts.hankenGrotesk(
                                        fontSize: 10,
                                        color: const Color(0xFF5E5E5E),
                                      ),
                                    )
                                  else
                                    ...gstSummaryMap.entries.map((e) => Padding(
                                      padding: const EdgeInsets.only(bottom: 2.0),
                                      child: Text(
                                        'GST @ ${e.key.toStringAsFixed(0)}%: ₹${e.value.toStringAsFixed(2)}',
                                        style: GoogleFonts.hankenGrotesk(
                                          fontSize: 10,
                                          color: const Color(0xFF5E5E5E),
                                        ),
                                      ),
                                    )),
                                ],
                              ),
                            ),
                            Container(
                              height: 100,
                              width: 1,
                              color: const Color(0xFFEEEEEE),
                              margin: const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            Expanded(
                              flex: 1,
                              child: Column(
                                children: [
                                  _summaryRow('Subtotal', '₹${order.subtotal.toStringAsFixed(2)}'),
                                  const SizedBox(height: 4),
                                  _summaryRow('GST Total', '₹${order.taxes.toStringAsFixed(2)}'),
                                  if (deliveryFee > 0.01) ...[
                                    const SizedBox(height: 4),
                                    _summaryRow('Delivery Fee', '₹${deliveryFee.toStringAsFixed(2)}'),
                                  ],
                                  const Divider(height: 16, color: Color(0xFFEEEEEE)),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Grand Total',
                                        style: GoogleFonts.hankenGrotesk(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: const Color(0xFF00626a),
                                        ),
                                      ),
                                      Text(
                                        '₹${order.total.toStringAsFixed(2)}',
                                        style: GoogleFonts.hankenGrotesk(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          color: const Color(0xFF1a1c1c),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (order.discount > 0.01) ...[
                                    const SizedBox(height: 6),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'Total Savings',
                                          style: GoogleFonts.hankenGrotesk(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: const Color(0xFF5E5E5E),
                                          ),
                                        ),
                                        Text(
                                          '₹${order.discount.toStringAsFixed(2)}',
                                          style: GoogleFonts.hankenGrotesk(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: const Color(0xFF5E5E5E),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Delivery Address Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF00626a).withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: const Color(0xFF00626a).withValues(alpha: 0.12)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(LucideIcons.mapPin,
                        color: Color(0xFF00626a), size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Delivery Address',
                              style: GoogleFonts.hankenGrotesk(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF00626a))),
                          const SizedBox(height: 6),
                          Text(
                              '${order.address.name} | ${order.address.phone}',
                              style: GoogleFonts.hankenGrotesk(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF1a1c1c))),
                          const SizedBox(height: 2),
                          Text(
                              order.address.line1,
                              style: GoogleFonts.hankenGrotesk(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: const Color(0xFF5E5E5E))),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // CANCEL ORDER BUTTON (Visible if order is NOT confirmed by backend yet - i.e. status is Pending)
              if (isPending) ...[
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: _isCancelling ? null : _confirmAndCancelOrder,
                    icon: _isCancelling
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : const Icon(LucideIcons.xCircle, size: 18, color: Colors.white),
                    label: Text(
                      _isCancelling ? 'Cancelling Order...' : 'Cancel Order',
                      style: GoogleFonts.hankenGrotesk(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFBA1A1A),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Center(
                  child: Text(
                    'Order can be cancelled because it is not yet confirmed by the store.',
                    style: GoogleFonts.hankenGrotesk(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF5E5E5E),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
              ] else if (isCancelled) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(LucideIcons.alertCircle, color: Colors.red.shade800, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'This order was cancelled and is no longer active.',
                          style: GoogleFonts.hankenGrotesk(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.red.shade900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ],
          ),
        ),
        ),
      ),
    );
  }
}
