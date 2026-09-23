enum OrderStatus {
  pending,
  confirmed,
  outForDelivery,
  delivered,
  completed,
  cancelled,
}

enum PaymentMethod { upi, cash }

class FishermanStory {
  final String title;
  final String description;
  final List<String> tags;
  final String bgImage;

  const FishermanStory({
    required this.title,
    required this.description,
    required this.tags,
    required this.bgImage,
  });
}

class Product {
  final String id;
  final String name;
  final String? subName;
  final double price;
  final double? basePrice;
  final String weight;
  final String image;
  final String category;
  final bool inStock;
  final List<String>? sourcingDetails;
  final FishermanStory? fishermanStory;
  final double? netWeight;
  final double? grossWeight;
  final String? weightUnit;
  final bool? gstApplicable;
  final int? gstPercent;
  final String? brandId;

  const Product({
    required this.id,
    required this.name,
    this.subName,
    required this.price,
    this.basePrice,
    required this.weight,
    required this.image,
    required this.category,
    required this.inStock,
    this.sourcingDetails,
    this.fishermanStory,
    this.netWeight,
    this.grossWeight,
    this.weightUnit,
    this.gstApplicable,
    this.gstPercent,
    this.brandId,
  });
}

class CartItem {
  final Product product;
  int quantity;
  final double? unitPrice;
  final int? discountPercent;
  final bool? isMembershipDiscount;
  final double? lineTotalWithGst;
  final double? gstPercent;

  CartItem({
    required this.product,
    required this.quantity,
    this.unitPrice,
    this.discountPercent,
    this.isMembershipDiscount,
    this.lineTotalWithGst,
    this.gstPercent,
  });

  double get lineTotal => product.price * quantity;
}

class Address {
  final String name;
  final String line1;
  final String line2;
  final String phone;
  final String? landmark;

  const Address({
    required this.name,
    required this.line1,
    required this.line2,
    required this.phone,
    this.landmark,
  });
}

class DeliverySlot {
  final String date;
  final String timeRange;

  const DeliverySlot({required this.date, required this.timeRange});
}

class Order {
  final String id;
  final String orderNumber;
  final DateTime createdAt;
  final OrderStatus status;
  final List<CartItem> items;
  final double subtotal;
  final double taxes;
  final double total;
  final double discount;
  final PaymentMethod paymentMethod;
  final Address address;
  final DeliverySlot deliverySlot;
  final int itemCount;

  const Order({
    required this.id,
    required this.orderNumber,
    required this.createdAt,
    required this.status,
    required this.items,
    required this.subtotal,
    required this.taxes,
    required this.total,
    required this.discount,
    required this.paymentMethod,
    required this.address,
    required this.deliverySlot,
    required this.itemCount,
  });
}

class OnboardingSlide {
  final String icon;
  final String title;
  final String description;
  final String image;

  const OnboardingSlide({
    required this.icon,
    required this.title,
    required this.description,
    required this.image,
  });
}

class Brand {
  final String id;
  final String name;
  final String image;
  final String? description;

  const Brand({
    required this.id,
    required this.name,
    required this.image,
    this.description,
  });
}

class Category {
  final String id;
  final String name;
  final String itemCount;
  final String image;
  final String? brandId;
  final String? description;

  const Category({
    required this.id,
    required this.name,
    required this.itemCount,
    required this.image,
    this.brandId,
    this.description,
  });
}

class AppNotification {
  final String id;
  final String title;
  final String message;
  final DateTime timestamp;
  bool isRead;
  final NotificationType type;

  AppNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.timestamp,
    required this.isRead,
    required this.type,
  });
}

enum NotificationType { orderUpdate, promotion, system }

class Offer {
  final String id;
  final String title;
  final String subtitle;
  final String discount;
  final DateTime validUntil;
  final String? imageUrl;
  final String? applicableCategory;
  final String? targetType;
  final String? targetId;

  const Offer({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.discount,
    required this.validUntil,
    this.imageUrl,
    this.applicableCategory,
    this.targetType,
    this.targetId,
  });
}
