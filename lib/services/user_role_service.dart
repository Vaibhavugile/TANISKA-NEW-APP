
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class UserRoleService {
  UserRoleService._();

  static final UserRoleService instance = UserRoleService._();

  String _role = 'retailer';
  String _pricingKey = 'retail';
  String _label = 'Retail Customer';
  int _minOrderValue = 0;
  String _paymentMode = 'MANUAL';
  bool _canSeeBulkPricing = true;

  String get role => _role;
  String get pricingKey => _pricingKey;
  String get label => _label;
  int get minOrderValue => _minOrderValue;
  String get paymentMode => _paymentMode;
  bool get canSeeBulkPricing => _canSeeBulkPricing;

  static const Map<String, String> _aliases = {
    'retail': 'retailer',
    'retailer': 'retailer',
    'wholesale': 'wholesaler',
    'wholesaler': 'wholesaler',
    'distributor': 'distributor',
    'dealer': 'dealer',
    'vip': 'vip',
    'dropshipping': 'dropshipping',
  };

  static const Map<String, String> _defaultPricingKeys = {
    'retailer': 'retail',
    'wholesaler': 'wholesale',
    'distributor': 'distributor',
    'dealer': 'dealer',
    'vip': 'vip',
    'dropshipping': 'dropshipping',
  };

  static const Map<String, int> _defaultMinimums = {
    'retailer': 0,
    'wholesaler': 1000,
    'distributor': 30000,
    'dealer': 60000,
    'vip': 150000,
    'dropshipping': 5000,
  };

  static const Map<String, String> _defaultLabels = {
    'retailer': 'Retail Customer',
    'wholesaler': 'Wholesaler',
    'distributor': 'Distributor',
    'dealer': 'Dealer',
    'vip': 'VIP Customer',
    'dropshipping': 'Dropshipping',
  };

  String _normalizeRole(dynamic value) {
    final key = (value ?? 'retailer')
        .toString()
        .trim()
        .toLowerCase();

    return _aliases[key] ?? 'retailer';
  }

  Future<void> loadUserRole() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      _applyDefaults('retailer');
      return;
    }

    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('appUsers')
          .doc(user.uid)
          .get();

      final data = userDoc.data() ?? {};

      final permanentRole = _normalizeRole(data['role']);

      final configDoc = await FirebaseFirestore.instance
          .collection('appConfig')
          .doc('roles')
          .get();

      final roles = Map<String, dynamic>.from(
        configDoc.data()?['roles'] ?? {},
      );

      final roleConfig = Map<String, dynamic>.from(
        roles[permanentRole] ?? {},
      );

      _role = permanentRole;

      _pricingKey = (
        roleConfig['pricingKey'] ??
        _defaultPricingKeys[permanentRole]
      ).toString();

      _label = (
        roleConfig['label'] ??
        _defaultLabels[permanentRole]
      ).toString();

      _minOrderValue = _toInt(
        roleConfig['minOrderValue'],
        _defaultMinimums[permanentRole] ?? 0,
      );

      _paymentMode = (
        roleConfig['paymentMode'] ?? 'MANUAL'
      ).toString();

      _canSeeBulkPricing =
          roleConfig['canSeeBulkPricing'] is bool
              ? roleConfig['canSeeBulkPricing'] as bool
              : true;
    } catch (_) {
      _applyDefaults('retailer');
    }
  }

  void _applyDefaults(String role) {
    _role = role;
    _pricingKey = _defaultPricingKeys[role] ?? 'retail';
    _label = _defaultLabels[role] ?? 'Retail Customer';
    _minOrderValue = _defaultMinimums[role] ?? 0;
    _paymentMode = 'MANUAL';
    _canSeeBulkPricing = true;
  }

  int _toInt(dynamic value, int fallback) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }
}
