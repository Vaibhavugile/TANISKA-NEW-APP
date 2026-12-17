
import 'package:cloud_firestore/cloud_firestore.dart';

import 'cart_pricing_engine.dart';

class OrderPricingConfigService {
  OrderPricingConfigService._();

  static final OrderPricingConfigService instance =
      OrderPricingConfigService._();

  final FirebaseFirestore _firestore =
      FirebaseFirestore.instance;

  static const Map<String, List<Map<String, dynamic>>> _defaults = {
    'retailer': [
      {'label': 'Retail', 'pricingKey': 'retail', 'qualifyingValue': 0},
      {'label': 'Wholesale', 'pricingKey': 'wholesale', 'qualifyingValue': 4000},
      {'label': 'Distributor', 'pricingKey': 'distributor', 'qualifyingValue': 25000},
      {'label': 'Dealer', 'pricingKey': 'dealer', 'qualifyingValue': 40000},
      {'label': 'VIP', 'pricingKey': 'vip', 'qualifyingValue': 75000},
    ],
    'wholesaler': [
      {'label': 'Wholesale', 'pricingKey': 'wholesale', 'qualifyingValue': 0},
      {'label': 'Distributor', 'pricingKey': 'distributor', 'qualifyingValue': 25000},
      {'label': 'Dealer', 'pricingKey': 'dealer', 'qualifyingValue': 40000},
      {'label': 'VIP', 'pricingKey': 'vip', 'qualifyingValue': 75000},
    ],
    'distributor': [
      {'label': 'Distributor', 'pricingKey': 'distributor', 'qualifyingValue': 0},
      {'label': 'Dealer', 'pricingKey': 'dealer', 'qualifyingValue': 40000},
      {'label': 'VIP', 'pricingKey': 'vip', 'qualifyingValue': 75000},
    ],
    'dealer': [
      {'label': 'Dealer', 'pricingKey': 'dealer', 'qualifyingValue': 0},
      {'label': 'VIP', 'pricingKey': 'vip', 'qualifyingValue': 75000},
    ],
    'vip': [
      {'label': 'VIP', 'pricingKey': 'vip', 'qualifyingValue': 0},
    ],
    'dropshipping': [
      {'label': 'Dropshipping', 'pricingKey': 'dropshipping', 'qualifyingValue': 0},
    ],
  };

  Map<String, List<CartPricingSlab>> _loadedSlabs = {};
  bool _loaded = false;
  Future<void>? _loading;

  String normalizeRole(String role) {
    final value = role.trim().toLowerCase();

    switch (value) {
      case 'retail':
        return 'retailer';
      case 'wholesale':
        return 'wholesaler';
      default:
        return value;
    }
  }

  String permanentPricingKey(
    String role, {
    String? configuredPricingKey,
  }) {
    final configured = configuredPricingKey?.trim().toLowerCase() ?? '';

    if (configured.isNotEmpty) return configured;

    switch (normalizeRole(role)) {
      case 'retailer':
        return 'retail';
      case 'wholesaler':
        return 'wholesale';
      case 'distributor':
        return 'distributor';
      case 'dealer':
        return 'dealer';
      case 'vip':
        return 'vip';
      case 'dropshipping':
        return 'dropshipping';
      default:
        return 'retail';
    }
  }

  Future<void> loadSlabs({bool force = false}) {
    if (_loaded && !force) return Future.value();
    if (_loading != null && !force) return _loading!;

    _loading = _loadSlabsFromFirestore();

    return _loading!.whenComplete(() {
      _loading = null;
    });
  }

  Future<void> _loadSlabsFromFirestore() async {
    try {
      final snapshot = await _firestore
          .collection('appConfig')
          .doc('orderPricingSlabs')
          .get();

      if (!snapshot.exists) {
        _loadedSlabs = {};
        _loaded = true;
        return;
      }

      final document = snapshot.data() ?? {};

      final rawSlabs = document['slabs'] is Map
          ? Map<String, dynamic>.from(document['slabs'])
          : document;

      final parsed = <String, List<CartPricingSlab>>{};

      for (final entry in rawSlabs.entries) {
        if (entry.value is! List) continue;

        final valid = <CartPricingSlab>[];

        for (final item in entry.value) {
          if (item is! Map) continue;

          final map = Map<String, dynamic>.from(item);
          final key = map['pricingKey']?.toString().trim() ?? '';
          final threshold = _toDouble(map['qualifyingValue']);

          if (key.isEmpty || map['qualifyingValue'] == null) {
            continue;
          }

          valid.add(
            CartPricingSlab(
              label: (map['label'] ?? key).toString(),
              pricingKey: key,
              qualifyingValue: threshold,
            ),
          );
        }

        valid.sort(
          (a, b) => a.qualifyingValue.compareTo(b.qualifyingValue),
        );

        if (valid.isNotEmpty) {
          parsed[normalizeRole(entry.key)] = valid;
        }
      }

      _loadedSlabs = parsed;
      _loaded = true;
    } catch (e) {
      // Keep local defaults available if Firestore is unavailable.
      _loadedSlabs = {};
      _loaded = false;
    }
  }

  List<CartPricingSlab> getSlabs(String role) {
    final normalizedRole = normalizeRole(role);

    final remote = _loadedSlabs[normalizedRole];

    if (remote != null && remote.isNotEmpty) {
      return List<CartPricingSlab>.from(remote);
    }

    final configs =
        _defaults[normalizedRole] ?? _defaults['retailer']!;

    return configs
        .map((config) => CartPricingSlab.fromMap(config))
        .toList();
  }

  double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }
}
