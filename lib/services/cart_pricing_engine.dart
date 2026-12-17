
import '../models/cart_item_model.dart';

class CartPricingSlab {
  final String label;
  final String pricingKey;
  final double qualifyingValue;

  const CartPricingSlab({
    required this.label,
    required this.pricingKey,
    required this.qualifyingValue,
  });

  factory CartPricingSlab.fromMap(Map<String, dynamic> map) {
    return CartPricingSlab(
      label: (map['label'] ?? map['name'] ?? '').toString(),
      pricingKey: (map['pricingKey'] ?? '').toString(),
      qualifyingValue: _number(map['qualifyingValue']),
    );
  }

  static double _number(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }
}

class CartPricingResult {
  final List<CartItemModel> items;

  final String permanentPricingKey;
  final String activePricingKey;

  final CartPricingSlab? activeSlab;
  final CartPricingSlab? nextSlab;

  final double qualificationSubtotal;
  final double currentSubtotal;
  final double savings;
  final double amountToNextSlab;
  final double nextTierProjectedSubtotal;
  final double nextTierSavings;

  const CartPricingResult({
    required this.items,
    required this.permanentPricingKey,
    required this.activePricingKey,
    required this.activeSlab,
    required this.nextSlab,
    required this.qualificationSubtotal,
    required this.currentSubtotal,
    required this.savings,
    required this.amountToNextSlab,
    required this.nextTierProjectedSubtotal,
    required this.nextTierSavings,
  });
}

class _PricingGroup {
  final List<Map<String, dynamic>> tiers;
  final List<int> itemIndexes = <int>[];

  int totalQuantity = 0;

  _PricingGroup(this.tiers);

  void add(int index, int quantity) {
    itemIndexes.add(index);
    totalQuantity += quantity;
  }
}

class CartPricingEngine {
  CartPricingEngine._();

  static final CartPricingEngine instance =
      CartPricingEngine._();

  // ---------------------------------------------------------
  // NUMBER CONVERSION
  // ---------------------------------------------------------

  double _number(dynamic value) {
    if (value is num) return value.toDouble();

    return double.tryParse(
          value?.toString() ?? '',
        ) ??
        0;
  }

  int _integer(dynamic value) {
    if (value is num) return value.toInt();

    return int.tryParse(
          value?.toString() ?? '',
        ) ??
        0;
  }

  // ---------------------------------------------------------
  // NORMALIZE TIER DATA
  // Supports both:
  // min_quantity / minQuantity
  // ---------------------------------------------------------

  List<Map<String, dynamic>> _getTiers(
    CartItemModel item,
    String pricingKey,
  ) {
    final raw = item.tieredPricing[pricingKey];

    if (raw is! List) {
      return [];
    }

    final tiers = <Map<String, dynamic>>[];

    for (final entry in raw) {
      if (entry is! Map) continue;

      final minQuantity = _integer(
        entry['min_quantity'] ??
            entry['minQuantity'],
      );

      final price = _number(entry['price']);

      tiers.add({
        'min_quantity': minQuantity,
        'price': price,
      });
    }

    tiers.sort(
      (a, b) => _integer(a['min_quantity'])
          .compareTo(_integer(b['min_quantity'])),
    );

    return tiers;
  }

  // ---------------------------------------------------------
  // SELECT PRICE FOR GROUPED QUANTITY
  // Highest min_quantity <= quantity.
  // max_quantity is intentionally ignored.
  // ---------------------------------------------------------

  double _getPriceForQuantity({
    required List<Map<String, dynamic>> tiers,
    required int quantity,
  }) {
    if (tiers.isEmpty) return 0;

    final sorted = [...tiers];

    sorted.sort(
      (a, b) => _integer(b['min_quantity'])
          .compareTo(_integer(a['min_quantity'])),
    );

    for (final tier in sorted) {
      final minimum = _integer(
        tier['min_quantity'],
      );

      if (quantity >= minimum) {
        return _number(tier['price']);
      }
    }

    // Match the website fallback behavior.
    return _number(sorted.last['price']);
  }

  // ---------------------------------------------------------
  // STABLE PRICING GROUP KEY
  // Identical tier arrays share aggregate quantity.
  // ---------------------------------------------------------

  String _pricingSignature(
    List<Map<String, dynamic>> tiers,
  ) {
    final sorted = [...tiers];

    sorted.sort(
      (a, b) => _integer(a['min_quantity'])
          .compareTo(_integer(b['min_quantity'])),
    );

    return sorted.map((tier) {
      return '${_integer(tier['min_quantity'])}:'
          '${_number(tier['price']).toStringAsFixed(4)}';
    }).join('|');
  }

  // ---------------------------------------------------------
  // REPRICE ALL CART ITEMS
  // ---------------------------------------------------------

  List<double> _calculateUnitPrices({
    required List<CartItemModel> items,
    required String pricingKey,
    String? fallbackPricingKey,
  }) {
    final prices = List<double>.filled(
      items.length,
      0,
    );

    final groups = <String, _PricingGroup>{};

    for (int i = 0; i < items.length; i++) {
      final item = items[i];

      var tiers = _getTiers(item, pricingKey);

      if (tiers.isEmpty &&
          fallbackPricingKey != null &&
          fallbackPricingKey != pricingKey) {
        tiers = _getTiers(
          item,
          fallbackPricingKey,
        );
      }

      if (tiers.isEmpty) {
        // Legacy or missing tier data.
        prices[i] = item.baseUnitPrice > 0
            ? item.baseUnitPrice
            : item.unitPrice;
        continue;
      }

      final signature = _pricingSignature(tiers);

      final group = groups.putIfAbsent(
        signature,
        () => _PricingGroup(tiers),
      );

      group.add(i, item.quantity);
    }

    for (final group in groups.values) {
      final unitPrice = _getPriceForQuantity(
        tiers: group.tiers,
        quantity: group.totalQuantity,
      );

      for (final index in group.itemIndexes) {
        prices[index] = unitPrice;
      }
    }

    return prices;
  }

  // ---------------------------------------------------------
  // SUBTOTAL
  // ---------------------------------------------------------

  double _subtotal({
    required List<CartItemModel> items,
    required List<double> prices,
  }) {
    double total = 0;

    for (int i = 0; i < items.length; i++) {
      total += prices[i] * items[i].quantity;
    }

    return total;
  }

  // ---------------------------------------------------------
  // MAIN CART PRICING CALCULATION
  // ---------------------------------------------------------

  CartPricingResult calculate({
    required List<CartItemModel> items,
    required String permanentPricingKey,
    required List<CartPricingSlab> slabs,
  }) {
    final sortedSlabs = [...slabs];

    sortedSlabs.sort(
      (a, b) => a.qualifyingValue.compareTo(
        b.qualifyingValue,
      ),
    );

    // STEP 1:
    // Calculate qualification subtotal at permanent role prices.

    final permanentPrices = _calculateUnitPrices(
      items: items,
      pricingKey: permanentPricingKey,
    );

    final qualificationSubtotal = _subtotal(
      items: items,
      prices: permanentPrices,
    );

    // STEP 2:
    // Find the highest eligible slab.

    CartPricingSlab? activeSlab;

    for (final slab in sortedSlabs) {
      if (qualificationSubtotal >= slab.qualifyingValue) {
        activeSlab = slab;
      }
    }

    // If no threshold is met, retain the first configured slab.
    activeSlab ??=
        sortedSlabs.isNotEmpty ? sortedSlabs.first : null;

    final activePricingKey =
        activeSlab?.pricingKey.isNotEmpty == true
            ? activeSlab!.pricingKey
            : permanentPricingKey;

    // STEP 3:
    // Find next slab.

    CartPricingSlab? nextSlab;

    for (final slab in sortedSlabs) {
      if (slab.qualifyingValue > qualificationSubtotal) {
        nextSlab = slab;
        break;
      }
    }

    // STEP 4:
    // Reprice entire cart using active slab.

    final activePrices = _calculateUnitPrices(
      items: items,
      pricingKey: activePricingKey,
      fallbackPricingKey: permanentPricingKey,
    );

    final currentSubtotal = _subtotal(
      items: items,
      prices: activePrices,
    );

    // STEP 5:
    // Calculate next slab projected savings.

    double nextTierProjectedSubtotal = currentSubtotal;
    double nextTierSavings = 0;

    if (nextSlab != null) {
      final nextPrices = _calculateUnitPrices(
        items: items,
        pricingKey: nextSlab.pricingKey,
        fallbackPricingKey: permanentPricingKey,
      );

      nextTierProjectedSubtotal = _subtotal(
        items: items,
        prices: nextPrices,
      );

      nextTierSavings = (
        currentSubtotal - nextTierProjectedSubtotal
      ).clamp(0, double.infinity).toDouble();
    }

    // STEP 6:
    // Return repriced cart items.

    final updatedItems = <CartItemModel>[];

    for (int i = 0; i < items.length; i++) {
      final item = items[i];

      updatedItems.add(
        item.copyWith(
          unitPrice: activePrices[i],
          totalPrice: activePrices[i] * item.quantity,
          pricingKey: permanentPricingKey,
          activePricingKey: activePricingKey,
          updatedAt: item.updatedAt,
        ),
      );
    }

    return CartPricingResult(
      items: updatedItems,
      permanentPricingKey: permanentPricingKey,
      activePricingKey: activePricingKey,
      activeSlab: activeSlab,
      nextSlab: nextSlab,
      qualificationSubtotal: qualificationSubtotal,
      currentSubtotal: currentSubtotal,
      savings: (
        qualificationSubtotal - currentSubtotal
      ).clamp(0, double.infinity).toDouble(),
      amountToNextSlab: nextSlab == null
          ? 0
          : (
              nextSlab.qualifyingValue -
              qualificationSubtotal
            ).clamp(0, double.infinity).toDouble(),
      nextTierProjectedSubtotal:
          nextTierProjectedSubtotal,
      nextTierSavings: nextTierSavings,
    );
  }
}
