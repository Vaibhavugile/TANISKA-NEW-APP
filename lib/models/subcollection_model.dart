
import 'package:cloud_firestore/cloud_firestore.dart';

/// Individual quantity-based price tier.
class PriceRange {
  final int minQuantity;
  final int maxQuantity;
  final double price;

  const PriceRange({
    required this.minQuantity,
    required this.maxQuantity,
    required this.price,
  });

  factory PriceRange.fromMap(Map<String, dynamic> data) {
    return PriceRange(
      minQuantity: _toInt(
        data['min_quantity'] ?? data['minQuantity'],
        fallback: 1,
      ),
      maxQuantity: _toInt(
        data['max_quantity'] ?? data['maxQuantity'],
        fallback: 999999,
      ),
      price: _toDouble(data['price']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'min_quantity': minQuantity,
      'max_quantity': maxQuantity,
      'price': price,
    };
  }

  static int _toInt(dynamic value, {int fallback = 0}) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  static double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }
}

/// Pricing configuration for different customer roles.
class TieredPricing {
  final Map<String, List<PriceRange>> tiers;

  const TieredPricing({
    required this.tiers,
  });

  factory TieredPricing.fromMap(Map<String, dynamic>? data) {
    if (data == null) {
      return const TieredPricing(tiers: {});
    }

    final result = <String, List<PriceRange>>{};

    data.forEach((role, value) {
      if (value is List) {
        result[role] = value
            .whereType<Map>()
            .map(
              (tier) => PriceRange.fromMap(
                Map<String, dynamic>.from(tier),
              ),
            )
            .toList()
          ..sort(
            (a, b) => a.minQuantity.compareTo(b.minQuantity),
          );
      }
    });

    return TieredPricing(tiers: result);
  }

  List<PriceRange> getPriceList(String role) {
    return List<PriceRange>.from(tiers[role] ?? []);
  }

  Map<String, dynamic> toMap() {
    return tiers.map(
      (role, ranges) => MapEntry(
        role,
        ranges.map((range) => range.toMap()).toList(),
      ),
    );
  }
}

/// Subcollection model loaded from Firestore.
class SubCollectionModel {
  final String id;
  final String name;
  final String description;
  final String image;

  final double purchaseRate;
  final double price;
  final double retailPrice;
  final double salePrice;

  final TieredPricing pricing;

  const SubCollectionModel({
    required this.id,
    required this.name,
    required this.description,
    required this.image,
    required this.purchaseRate,
    required this.price,
    required this.retailPrice,
    required this.salePrice,
    required this.pricing,
  });

  factory SubCollectionModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};

    return SubCollectionModel(
      id: doc.id,
      name: (data['name'] ?? '').toString(),
      description: (data['description'] ?? '').toString(),
      image: (data['image'] ?? '').toString(),
      purchaseRate: _toDouble(
        data['purchaseRate'] ?? data['purchasePrice'],
      ),
      price: _toDouble(data['price']),
      retailPrice: _toDouble(data['retailPrice']),
      salePrice: _toDouble(data['salePrice']),
      pricing: TieredPricing.fromMap(
        data['tieredPricing'] is Map
            ? Map<String, dynamic>.from(data['tieredPricing'])
            : null,
      ),
    );
  }

  /// Purchase rate.
  double get purchaseRateValue => purchaseRate;

  /// Get price for the requested role and quantity.
  double getPrice({
    required String role,
    int quantity = 1,
  }) {
    final priceList = [...pricing.getPriceList(role)]
      ..sort((a, b) => a.minQuantity.compareTo(b.minQuantity));

    if (priceList.isEmpty) return 0;

    final qty = quantity < 1 ? 1 : quantity;

    PriceRange selected = priceList.first;

    for (final tier in priceList) {
      if (qty >= tier.minQuantity) {
        selected = tier;
      } else {
        break;
      }
    }

    return selected.price;
  }

  /// All available quantity tiers for a pricing key.
  List<PriceRange> getPriceTiers(String role) {
    final tiers = [...pricing.getPriceList(role)];

    tiers.sort(
      (a, b) => a.minQuantity.compareTo(b.minQuantity),
    );

    return tiers;
  }

  /// The next quantity tier after the selected quantity.
  PriceRange? getNextPriceTier({
    required String role,
    required int quantity,
  }) {
    final tiers = getPriceTiers(role);

    for (final tier in tiers) {
      if (tier.minQuantity > quantity) return tier;
    }

    return null;
  }

  static double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }
}
