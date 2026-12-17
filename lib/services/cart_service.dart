
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/cart_item_model.dart';
import '../models/home_product_model.dart';
import '../models/variation_model.dart';
import '../models/product_model.dart';
import '../services/user_role_service.dart';
import '../services/cart_pricing_engine.dart';
import '../services/order_pricing_config_service.dart';

class CartService {
  CartService._();

  static final CartService instance = CartService._();

  final FirebaseFirestore _firestore =
      FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<void>? _pricingConfigFuture;

  // =========================================================
  // LOAD PRICING CONFIGURATION
  // =========================================================

  Future<void> _ensurePricingConfigLoaded() {
    return _pricingConfigFuture ??= _loadPricingConfig();
  }

  Future<void> _loadPricingConfig() async {
    try {
      await UserRoleService.instance.loadUserRole();
      await OrderPricingConfigService.instance.loadSlabs();
    } catch (_) {
      // Allow retry if configuration loading fails.
      _pricingConfigFuture = null;
      rethrow;
    }
  }

  // =========================================================
  // AUTHENTICATION
  // =========================================================

  User get _user {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('User not logged in.');
    }

    return user;
  }

  CollectionReference<Map<String, dynamic>>
      get _cartCollection {
    return _firestore
        .collection('appUsers')
        .doc(_user.uid)
        .collection('cart');
  }

  // =========================================================
  // PRICING KEYS
  // =========================================================

  String get _permanentPricingKey {
    return OrderPricingConfigService.instance.permanentPricingKey(
      UserRoleService.instance.role,
      configuredPricingKey: UserRoleService.instance.pricingKey,
    );
  }

  List<CartPricingSlab> get _orderPricingSlabs {
    return OrderPricingConfigService.instance
        .getSlabs(UserRoleService.instance.role);
  }

  // =========================================================
  // GET TIERED PRICING
  // =========================================================

  Map<String, dynamic> _getTieredPricing(
    HomeProductModel product,
  ) {
    const pricingKeys = [
      'retail',
      'wholesale',
      'distributor',
      'dealer',
      'vip',
      'dropshipping',
    ];

    final result = <String, dynamic>{};

    for (final key in pricingKeys) {
      final tiers =
          product.subCollection.getPriceTiers(key);

      result[key] = tiers.map((tier) {
        return {
          'min_quantity': tier.minQuantity,
          'price': tier.price,
        };
      }).toList();
    }

    return result;
  }

  // =========================================================
  // FIND EXISTING CART ITEM
  // =========================================================

  Future<CartItemModel?> _findExistingItem({
    required String collectionId,
    required String productId,
    required String subCollectionId,
    VariationModel? variation,
  }) async {
    final snapshot = await _cartCollection
        .where('collectionId', isEqualTo: collectionId)
        .where('productId', isEqualTo: productId)
        .where('subCollectionId', isEqualTo: subCollectionId)
        .get();

    final variantKey = variation == null
        ? ''
        : '${variation.color}_${variation.size}';

    for (final doc in snapshot.docs) {
      final item = CartItemModel.fromMap(
        doc.id,
        doc.data(),
      );

      if (item.variationKey == variantKey) {
        return item;
      }
    }

    return null;
  }

  // =========================================================
  // STOCK VALIDATION
  // =========================================================

  void _validateStock({
    required HomeProductModel product,
    required VariationModel? variation,
    required int quantity,
  }) {
    if (quantity <= 0) {
      throw Exception('Invalid quantity.');
    }

    if (variation != null) {
      if (quantity > variation.quantity) {
        throw Exception(
          'Only ${variation.quantity} item(s) available.',
        );
      }

      return;
    }

    if (quantity > product.product.totalStock) {
      throw Exception(
        'Only ${product.product.totalStock} item(s) available.',
      );
    }
  }

  // =========================================================
  // RECALCULATE AND PERSIST ENTIRE CART
  // =========================================================

  Future<CartPricingResult>
      _recalculateAndPersistCart() async {
    await _ensurePricingConfigLoaded();

    final snapshot = await _cartCollection.get();

    final items = snapshot.docs.map((doc) {
      return CartItemModel.fromMap(
        doc.id,
        doc.data(),
      );
    }).toList();

    final result = CartPricingEngine.instance.calculate(
      items: items,
      permanentPricingKey: _permanentPricingKey,
      slabs: _orderPricingSlabs,
    );

    if (result.items.isEmpty) {
      return result;
    }

    // Firestore supports a maximum of 500 writes per batch.
    // Use 450 to stay safely below that limit.
    for (var start = 0;
        start < result.items.length;
        start += 450) {
      final batch = _firestore.batch();

      final end = (start + 450)
          .clamp(0, result.items.length);

      for (var i = start; i < end; i++) {
        final item = result.items[i];

        batch.update(
          _cartCollection.doc(item.id),
          {
            'unitPrice': item.unitPrice,
            'totalPrice': item.totalPrice,
            'pricingKey': item.pricingKey,
            'activePricingKey': item.activePricingKey,
            'updatedAt': Timestamp.now(),
          },
        );
      }

      await batch.commit();
    }

    return result;
  }

  // =========================================================
  // PUBLIC PRICING SUMMARY
  // =========================================================

  Future<CartPricingResult> getOrderPricing() {
    return _recalculateAndPersistCart();
  }

  // =========================================================
  // ORDER PRICING STREAM
  // =========================================================

  Stream<CartPricingResult> orderPricingStream() async* {
    await _ensurePricingConfigLoaded();

    // Recalculate and persist existing cart prices when the
    // pricing stream starts.
    await _recalculateAndPersistCart();

    // Listen for cart changes and recalculate the full cart.
    yield* cartStream().map((items) {
      return CartPricingEngine.instance.calculate(
        items: items,
        permanentPricingKey: _permanentPricingKey,
        slabs: _orderPricingSlabs,
      );
    });
  }

  // =========================================================
  // ADD TO CART
  // =========================================================

  Future<void> addToCart({
    required HomeProductModel product,
    VariationModel? variation,
    int quantity = 1,
  }) async {
    await _ensurePricingConfigLoaded();

    _validateStock(
      product: product,
      variation: variation,
      quantity: quantity,
    );

    final role = UserRoleService.instance.role;
    final pricingKey = _permanentPricingKey;
    final tieredPricing = _getTieredPricing(product);

    final existingItem = await _findExistingItem(
      collectionId: product.collectionId,
      productId: product.product.id,
      subCollectionId: product.subCollection.id,
      variation: variation,
    );

    // Update existing cart item.
    if (existingItem != null) {
      final newQuantity =
          existingItem.quantity + quantity;

      _validateStock(
        product: product,
        variation: variation,
        quantity: newQuantity,
      );

      await _cartCollection.doc(existingItem.id).update({
        'quantity': newQuantity,
        'tieredPricing': tieredPricing,
        'userRole': role,
        'pricingKey': pricingKey,
        'updatedAt': Timestamp.now(),
      });

      await _recalculateAndPersistCart();

      return;
    }

    // Create new cart item.
    final now = Timestamp.now();
    final doc = _cartCollection.doc();

    final initialPrice = product.getPrice(
      role: pricingKey,
      quantity: quantity,
    );

    final item = CartItemModel(
      id: doc.id,
      productId: product.product.id,
      collectionId: product.collectionId,
      subCollectionId: product.subCollection.id,
      source: product.source,
      productName: product.product.productName,
      productCode: product.product.productCode,
      image: product.product.image,
      variation: variation,
      quantity: quantity,
      unitPrice: initialPrice,
      totalPrice: initialPrice * quantity,
      userRole: role,
      pricingKey: pricingKey,
      activePricingKey: pricingKey,
      baseUnitPrice: initialPrice,
      tieredPricing: tieredPricing,
      createdAt: now,
      updatedAt: now,
    );

    await doc.set(item.toMap());

    await _recalculateAndPersistCart();
  }

  // =========================================================
  // GET CURRENT STOCK
  // =========================================================

  Future<int> getCurrentStock({
    required CartItemModel item,
  }) async {
    final productRef = _firestore
        .collection('collections')
        .doc(item.collectionId)
        .collection('subcollections')
        .doc(item.subCollectionId)
        .collection(item.source)
        .doc(item.productId);

    final productDoc = await productRef.get();

    if (!productDoc.exists) {
      throw Exception('Product is no longer available.');
    }

    final product =
        ProductModel.fromFirestore(productDoc);

    if (item.variation == null) {
      return product.quantity;
    }

    final selectedColor =
        item.variation!.color.trim();

    final selectedSize =
        item.variation!.size.trim();

    final matchingVariations =
        product.variations.where((variation) {
      return variation.color.trim() == selectedColor &&
          variation.size.trim() == selectedSize;
    });

    if (matchingVariations.isEmpty) {
      throw Exception(
        'Selected variation is no longer available.',
      );
    }

    return matchingVariations.first.quantity;
  }

  // =========================================================
  // UPDATE QUANTITY
  // =========================================================

  Future<void> updateQuantity({
    required CartItemModel item,
    required int quantity,
  }) async {
    if (quantity < 1) {
      throw Exception('Quantity must be at least 1.');
    }

    final currentStock =
        await getCurrentStock(item: item);

    if (currentStock <= 0) {
      throw Exception(
        'This product is currently out of stock.',
      );
    }

    if (quantity > currentStock) {
      throw Exception(
        'Only $currentStock item(s) available.',
      );
    }

    await _cartCollection.doc(item.id).update({
      'quantity': quantity,
      'updatedAt': Timestamp.now(),
    });

    // Recalculate all cart items because changing quantity
    // can affect product quantity tiers and order slabs.
    await _recalculateAndPersistCart();
  }

  // =========================================================
  // INCREASE QUANTITY
  // =========================================================

  Future<void> increaseQuantity({
    required CartItemModel item,
  }) async {
    await updateQuantity(
      item: item,
      quantity: item.quantity + 1,
    );
  }

  // =========================================================
  // DECREASE QUANTITY
  // =========================================================

  Future<void> decreaseQuantity({
    required CartItemModel item,
  }) async {
    await updateQuantity(
      item: item,
      quantity: item.quantity - 1,
    );
  }

  // =========================================================
  // REMOVE ITEM
  // =========================================================

  Future<void> removeItem(String cartItemId) async {
    await _cartCollection.doc(cartItemId).delete();

    await _recalculateAndPersistCart();
  }

  // =========================================================
  // CLEAR CART
  // =========================================================

  Future<void> clearCart() async {
    final snapshot = await _cartCollection.get();

    for (var start = 0;
        start < snapshot.docs.length;
        start += 450) {
      final batch = _firestore.batch();

      final end = (start + 450)
          .clamp(0, snapshot.docs.length);

      for (var i = start; i < end; i++) {
        batch.delete(snapshot.docs[i].reference);
      }

      await batch.commit();
    }
  }

  // =========================================================
  // CART STREAM
  // =========================================================

  Stream<List<CartItemModel>> cartStream() {
    return _cartCollection
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return CartItemModel.fromMap(
          doc.id,
          doc.data(),
        );
      }).toList();
    });
  }

  // =========================================================
  // CART COUNT STREAM
  // =========================================================

  Stream<int> cartCount() {
    return cartStream().map((items) {
      return items.fold<int>(
        0,
        (sum, item) => sum + item.quantity,
      );
    });
  }

  // =========================================================
  // CART TOTAL STREAM
  // =========================================================

  Stream<double> cartTotal() {
    return cartStream().map((items) {
      return items.fold<double>(
        0,
        (sum, item) => sum + item.totalPrice,
      );
    });
  }

  // =========================================================
  // GET CART COUNT
  // =========================================================

  Future<int> getCartCount() async {
    final snapshot = await _cartCollection.get();

    return snapshot.docs.fold<int>(0, (sum, doc) {
      final value = doc.data()['quantity'];

      return sum +
          (value is num ? value.toInt() : 0);
    });
  }

  // =========================================================
  // GET CART TOTAL
  // =========================================================

  Future<double> getCartTotal() async {
    final snapshot = await _cartCollection.get();

    return snapshot.docs.fold<double>(0, (sum, doc) {
      final value = doc.data()['totalPrice'];

      return sum +
          (value is num ? value.toDouble() : 0);
    });
  }

  // =========================================================
  // GET CART ITEM
  // =========================================================

  Future<CartItemModel?> getCartItem({
    required String collectionId,
    required String productId,
    required String subCollectionId,
    VariationModel? variation,
  }) {
    return _findExistingItem(
      collectionId: collectionId,
      productId: productId,
      subCollectionId: subCollectionId,
      variation: variation,
    );
  }

  // =========================================================
  // CHECK IF ITEM EXISTS
  // =========================================================

  Future<bool> isInCart({
    required String collectionId,
    required String productId,
    required String subCollectionId,
    VariationModel? variation,
  }) async {
    final item = await _findExistingItem(
      collectionId: collectionId,
      productId: productId,
      subCollectionId: subCollectionId,
      variation: variation,
    );

    return item != null;
  }
}
