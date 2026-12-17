
import 'package:cloud_firestore/cloud_firestore.dart';

import 'variation_model.dart';

class CartItemModel {
  // Document ID
  final String id;

  // Product identifiers
  final String productId;
  final String collectionId;
  final String subCollectionId;
  final String source;

  // Product information
  final String productName;
  final String productCode;
  final String image;

  // Selected variation
  final VariationModel? variation;

  // Quantity and prices
  final int quantity;
  final double unitPrice;
  final double totalPrice;

  // Customer's permanent role and pricing key
  final String userRole;
  final String pricingKey;

  // Currently applied order slab pricing key
  final String activePricingKey;

  // Permanent-role unit price before order slab pricing
  final double baseUnitPrice;

  // Complete pricing tiers copied from the subcollection
  final Map<String, dynamic> tieredPricing;

  // Timestamps
  final Timestamp createdAt;
  final Timestamp updatedAt;

  CartItemModel({
    required this.id,
    required this.productId,
    required this.collectionId,
    required this.subCollectionId,
    required this.source,
    required this.productName,
    required this.productCode,
    required this.image,
    this.variation,
    required this.quantity,
    required this.unitPrice,
    required this.totalPrice,
    required this.userRole,
    this.pricingKey = 'retail',
    this.activePricingKey = 'retail',
    this.baseUnitPrice = 0,
    this.tieredPricing = const {},
    required this.createdAt,
    required this.updatedAt,
  });

  static double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  static int _toInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  factory CartItemModel.fromMap(
    String id,
    Map<String, dynamic> map,
  ) {
    final rawVariation = map['variation'];
    final rawPricing = map['tieredPricing'];

    return CartItemModel(
      id: id,
      productId: map['productId']?.toString() ?? '',
      collectionId: map['collectionId']?.toString() ?? '',
      subCollectionId: map['subCollectionId']?.toString() ?? '',
      source: map['source']?.toString() ?? '',
      productName: map['productName']?.toString() ?? '',
      productCode: map['productCode']?.toString() ?? '',
      image: map['image']?.toString() ?? '',

      variation: rawVariation is Map
          ? VariationModel.fromMap(
              Map<String, dynamic>.from(rawVariation),
            )
          : null,

      quantity: _toInt(map['quantity']),
      unitPrice: _toDouble(map['unitPrice']),
      totalPrice: _toDouble(map['totalPrice']),

      userRole: map['userRole']?.toString() ?? 'retailer',
      pricingKey: map['pricingKey']?.toString() ?? 'retail',
      activePricingKey:
          map['activePricingKey']?.toString() ??
              map['pricingKey']?.toString() ??
              'retail',

      baseUnitPrice: _toDouble(map['baseUnitPrice']),

      tieredPricing: rawPricing is Map
          ? Map<String, dynamic>.from(rawPricing)
          : const {},

      createdAt: map['createdAt'] is Timestamp
          ? map['createdAt'] as Timestamp
          : Timestamp.now(),

      updatedAt: map['updatedAt'] is Timestamp
          ? map['updatedAt'] as Timestamp
          : Timestamp.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'productId': productId,
      'collectionId': collectionId,
      'subCollectionId': subCollectionId,
      'source': source,
      'productName': productName,
      'productCode': productCode,
      'image': image,
      'variation': variation?.toMap(),
      'quantity': quantity,
      'unitPrice': unitPrice,
      'totalPrice': totalPrice,
      'userRole': userRole,
      'pricingKey': pricingKey,
      'activePricingKey': activePricingKey,
      'baseUnitPrice': baseUnitPrice,
      'tieredPricing': tieredPricing,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
  }

  String get variationKey {
    if (variation == null) return '';
    return '${variation!.color}_${variation!.size}';
  }

  bool isSameVariant(VariationModel? other) {
    if (variation == null && other == null) return true;
    if (variation == null || other == null) return false;

    return variation!.color == other.color &&
        variation!.size == other.size;
  }

  CartItemModel copyWith({
    String? collectionId,
    String? source,
    VariationModel? variation,
    int? quantity,
    double? unitPrice,
    double? totalPrice,
    String? userRole,
    String? pricingKey,
    String? activePricingKey,
    double? baseUnitPrice,
    Map<String, dynamic>? tieredPricing,
    Timestamp? updatedAt,
  }) {
    return CartItemModel(
      id: id,
      productId: productId,
      collectionId: collectionId ?? this.collectionId,
      subCollectionId: subCollectionId,
      source: source ?? this.source,
      productName: productName,
      productCode: productCode,
      image: image,
      variation: variation ?? this.variation,
      quantity: quantity ?? this.quantity,
      unitPrice: unitPrice ?? this.unitPrice,
      totalPrice: totalPrice ?? this.totalPrice,
      userRole: userRole ?? this.userRole,
      pricingKey: pricingKey ?? this.pricingKey,
      activePricingKey:
          activePricingKey ?? this.activePricingKey,
      baseUnitPrice: baseUnitPrice ?? this.baseUnitPrice,
      tieredPricing: tieredPricing ?? this.tieredPricing,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
