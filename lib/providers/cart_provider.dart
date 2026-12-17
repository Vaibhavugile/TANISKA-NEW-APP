
import 'dart:async';

import 'package:flutter/material.dart';

import '../models/cart_item_model.dart';
import '../services/cart_service.dart';
import '../services/cart_pricing_engine.dart';

class CartProvider extends ChangeNotifier {
  final CartService _cartService = CartService.instance;

  StreamSubscription<CartPricingResult>? _subscription;

  List<CartItemModel> _items = [];

  CartPricingResult? _orderPricing;

  bool _loading = true;
  String? _error;

  // =========================================================
  // GETTERS
  // =========================================================

  List<CartItemModel> get items => _items;

  CartPricingResult? get orderPricing => _orderPricing;

  bool get isLoading => _loading;

  String? get error => _error;

  int get totalItems => _items.fold(
        0,
        (sum, item) => sum + item.quantity,
      );

  /// Final cart total after applying the active order slab.
  double get totalPrice =>
      _orderPricing?.currentSubtotal ??
      _items.fold(
        0.0,
        (sum, item) => sum + item.totalPrice,
      );

  /// Cart value calculated using the customer's permanent role.
  double get qualificationSubtotal =>
      _orderPricing?.qualificationSubtotal ?? totalPrice;

  /// Savings from the active order slab.
  double get savings => _orderPricing?.savings ?? 0.0;

  /// Amount remaining to qualify for the next slab.
  double get amountToNextSlab =>
      _orderPricing?.amountToNextSlab ?? 0.0;

  /// Projected total if the next slab is reached.
  double get nextTierProjectedSubtotal =>
      _orderPricing?.nextTierProjectedSubtotal ?? totalPrice;

  /// Projected savings at the next slab.
  double get nextTierSavings =>
      _orderPricing?.nextTierSavings ?? 0.0;

  String? get activePricingKey =>
      _orderPricing?.activePricingKey;

  String? get permanentPricingKey =>
      _orderPricing?.permanentPricingKey;

  bool get hasNextSlab => _orderPricing?.nextSlab != null;

  bool get isEmpty => _items.isEmpty;

  bool get hasItems => _items.isNotEmpty;

  // =========================================================
  // CONSTRUCTOR
  // =========================================================

  CartProvider() {
    _listenCart();
  }

  // =========================================================
  // CART LISTENER
  // =========================================================

  void _listenCart() {
    _loading = true;
    _error = null;
    notifyListeners();

    _subscription = _cartService.orderPricingStream().listen(
      (pricing) {
        _orderPricing = pricing;

        // Use the repriced items from the pricing engine.
        _items = pricing.items;

        _loading = false;
        _error = null;

        notifyListeners();
      },
      onError: (e) {
        _loading = false;
        _error = e.toString();
        notifyListeners();
      },
    );
  }

  // =========================================================
  // REFRESH
  // =========================================================

  Future<void> refresh() async {
    await _subscription?.cancel();

    _subscription = null;

    _listenCart();
  }

  // =========================================================
  // CLEAR CART
  // =========================================================

  Future<void> clearCart() async {
    await _cartService.clearCart();
  }

  // =========================================================
  // REMOVE ITEM
  // =========================================================

  Future<void> removeItem(String id) async {
    await _cartService.removeItem(id);
  }

  // =========================================================
  // QUANTITY HELPERS
  // =========================================================

  Future<void> increaseQuantity({
    required CartItemModel item,
  }) async {
    await _cartService.increaseQuantity(
      item: item,
    );
  }

  Future<void> decreaseQuantity({
    required CartItemModel item,
  }) async {
    await _cartService.decreaseQuantity(
      item: item,
    );
  }

  Future<void> updateQuantity({
    required CartItemModel item,
    required int quantity,
  }) async {
    await _cartService.updateQuantity(
      item: item,
      quantity: quantity,
    );
  }

  // =========================================================
  // FIND CART ITEM
  // =========================================================

  CartItemModel? findItem(
    String collectionId,
    String productId,
    String subCollectionId,
    String variationKey,
  ) {
    try {
      return _items.firstWhere(
        (item) =>
            item.collectionId == collectionId &&
            item.productId == productId &&
            item.subCollectionId == subCollectionId &&
            item.variationKey == variationKey,
      );
    } catch (_) {
      return null;
    }
  }

  // =========================================================
  // CHECK IF ITEM EXISTS
  // =========================================================

  bool isInCart({
    required String collectionId,
    required String productId,
    required String subCollectionId,
    required String variationKey,
  }) {
    return findItem(
          collectionId,
          productId,
          subCollectionId,
          variationKey,
        ) !=
        null;
  }

  // =========================================================
  // DISPOSE
  // =========================================================

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
