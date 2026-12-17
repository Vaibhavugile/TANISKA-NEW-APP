import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../services/order_service.dart';
import '../../../services/address_service.dart';
import '../../../providers/cart_provider.dart';
import '../../../models/address_model.dart';

import '../widgets/address_section.dart';
import '../widgets/delivery_section.dart';
import '../widgets/order_summary_section.dart';
import '../widgets/price_summary_section.dart';
import '../widgets/coupon_section.dart';
import '../widgets/order_notes_section.dart';

import '../../address/screens/address_list_screen.dart';
import '../../orders/screens/order_success_screen.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  DeliveryType _delivery = DeliveryType.standard;
  AddressModel? _selectedAddress;
  bool _placingOrder = false;

  final TextEditingController _orderNotesController =
      TextEditingController();

  static const Color _primary = Color(0xffE91E63);
  static const Color _ink = Color(0xff29232B);
  static const Color _muted = Color(0xff89818A);
  static const Color _green = Color(0xff168653);

  // =========================================================
  // ADDRESS
  // =========================================================

  Future<void> _selectAddress() async {
    final AddressModel? address =
        await Navigator.push<AddressModel>(
      context,
      MaterialPageRoute(
        builder: (_) => const AddressListScreen(
          selectMode: true,
        ),
      ),
    );

    if (address == null || !mounted) return;

    setState(() {
      _selectedAddress = address;
    });
  }

  @override
  void initState() {
    super.initState();
    _loadDefaultAddress();
  }

  Future<void> _loadDefaultAddress() async {
    try {
      final address =
          await AddressService.instance.getDefaultAddress();

      if (!mounted) return;

      setState(() {
        _selectedAddress = address;
      });
    } catch (e) {
      debugPrint('Error loading default address: $e');
    }
  }

  // =========================================================
  // SHIPPING
  // =========================================================

  double get _shippingFee {
    return _delivery == DeliveryType.express ? 150.0 : 0.0;
  }

  // =========================================================
  // BUILD ORDER DATA
  // =========================================================

  Map<String, dynamic> _buildOrderData() {
    final cart = Provider.of<CartProvider>(
      context,
      listen: false,
    );

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('Please login to place your order.');
    }

    if (_selectedAddress == null) {
      throw Exception('Please select a delivery address.');
    }

    if (cart.isEmpty) {
      throw Exception('Your cart is empty.');
    }

    final subtotal = cart.totalPrice;
    final shipping = _shippingFee;
    const gst = 0.0;
    const discount = 0.0;

    final totalAmount = subtotal + shipping + gst - discount;
    final pricing = cart.orderPricing;

    return {
      'customerId': user.uid,
      'orderSource': 'Flutter App',
      'createdFrom': 'Mobile App',

      'status': 'Placed',
      'paymentMethod': 'Pending',
      'paymentStatus': 'Pending',
      'deliveryMethod': _delivery.name,
      'notes': _orderNotesController.text.trim(),

      'billingInfo': {
        'fullName': _selectedAddress!.fullName,
        'phoneNumber': _selectedAddress!.phone,
        'email': user.email ?? '',
        'addressLine1': _selectedAddress!.addressLine1,
        'addressLine2': _selectedAddress!.addressLine2,
        'city': _selectedAddress!.city,
        'state': _selectedAddress!.state,
        'country': _selectedAddress!.country,
        'pincode': _selectedAddress!.pincode,
      },

      'shippingInfo': {
        'fullName': _selectedAddress!.fullName,
        'phoneNumber': _selectedAddress!.phone,
        'email': user.email ?? '',
        'addressLine1': _selectedAddress!.addressLine1,
        'addressLine2': _selectedAddress!.addressLine2,
        'city': _selectedAddress!.city,
        'state': _selectedAddress!.state,
        'country': _selectedAddress!.country,
        'pincode': _selectedAddress!.pincode,
      },

      'items': cart.items.map((item) {
        return {
          'collectionId': item.collectionId,
          'subcollectionId': item.subCollectionId,
          'productId': item.productId,
          'productName': item.productName,
          'productCode': item.productCode,
          'image': item.image,
          'quantity': item.quantity,
          'priceAtTimeOfOrder': item.unitPrice,
          'totalPrice': item.totalPrice,
          'source': item.source,
          'variation': item.variation?.toMap(),
          'pricingKey': item.activePricingKey,
          'basePricingKey': item.pricingKey,
        };
      }).toList(),

      'subtotal': subtotal,
      'qualificationSubtotal': cart.qualificationSubtotal,
      'permanentPricingKey': cart.permanentPricingKey,
      'activePricingKey': cart.activePricingKey,

      'activeOrderSlab': pricing?.activeSlab == null
          ? null
          : {
              'label': pricing!.activeSlab!.label,
              'pricingKey': pricing.activeSlab!.pricingKey,
              'qualifyingValue':
                  pricing.activeSlab!.qualifyingValue,
            },

      'orderSlabSavings': cart.savings,

      'shippingFee': shipping,
      'gst': gst,
      'discount': discount,
      'totalAmount': totalAmount,
    };
  }

  // =========================================================
  // COMPACT ORDER PRICING STRIP
  // =========================================================

  Widget _buildOrderPricingCard(CartProvider cart) {
    final pricing = cart.orderPricing;
    if (pricing == null) return const SizedBox.shrink();

    final activeSlab = pricing.activeSlab;
    final nextSlab = pricing.nextSlab;

    final progress =
        nextSlab == null || nextSlab.qualifyingValue <= 0
            ? 1.0
            : (pricing.qualificationSubtotal /
                    nextSlab.qualifyingValue)
                .clamp(0.0, 1.0)
                .toDouble();

    String money(double value) =>
        '₹${value.toStringAsFixed(0)}';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: const Color(0xffF0E5EA),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'CURRENT PRICE TIER',
                      style: TextStyle(
                        fontSize: 9,
                        color: Colors.black54,
                        fontWeight: FontWeight.w700,
                        letterSpacing: .35,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            activeSlab?.label ?? 'Current',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _primary,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            money(pricing.currentSubtotal),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _ink,
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                width: 1,
                height: 34,
                color: const Color(0xffEFE7EB),
                margin: const EdgeInsets.symmetric(horizontal: 10),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nextSlab == null ? 'BEST TIER' : 'NEXT UNLOCK',
                      style: const TextStyle(
                        fontSize: 9,
                        color: Colors.black54,
                        fontWeight: FontWeight.w700,
                        letterSpacing: .35,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (nextSlab != null)
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              nextSlab.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _primary,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              '${money(pricing.amountToNextSlab)} left',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _ink,
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      const Text(
                        'Highest unlocked',
                        style: TextStyle(
                          color: _green,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              backgroundColor: const Color(0xffF8E8EF),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(_primary),
            ),
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              Expanded(
                child: Text(
                  nextSlab == null
                      ? 'Best available pricing unlocked'
                      : '${money(pricing.qualificationSubtotal)} / ${money(nextSlab.qualifyingValue)} qualifying value',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 9,
                    color: Colors.black54,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Text(
                nextSlab != null
                    ? 'Save ${money(pricing.nextTierSavings)} more'
                    : 'Saved ${money(pricing.savings)}',
                style: const TextStyle(
                  color: _green,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // =========================================================
  // PLACE ORDER
  // =========================================================

  Future<void> _placeOrder() async {
    if (_selectedAddress == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select an address.'),
        ),
      );
      return;
    }

    final cart = Provider.of<CartProvider>(
      context,
      listen: false,
    );

    if (cart.isLoading) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please wait while cart pricing loads.'),
        ),
      );
      return;
    }

    if (cart.isEmpty) return;

    try {
      setState(() {
        _placingOrder = true;
      });

      final orderData = _buildOrderData();

      final response = await OrderService.instance.placeOrder(
        orderData: orderData,
      );

      debugPrint('Order Response: $response');

      await cart.clearCart();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Order placed successfully.'),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => OrderSuccessScreen(
            orderId: response['orderId']?.toString() ?? '',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _placingOrder = false;
        });
      }
    }
  }

  // =========================================================
  // DISPOSE
  // =========================================================

  @override
  void dispose() {
    _orderNotesController.dispose();
    super.dispose();
  }

  // =========================================================
  // UI
  // =========================================================

  @override
  Widget build(BuildContext context) {
    final cart = Provider.of<CartProvider>(context);

    final subtotal = cart.totalPrice;
    final shipping = _shippingFee;

    const discount = 0.0;
    const double gst = 0.0;

    final totalPayable =
        subtotal + shipping + gst - discount;

    return Scaffold(
      backgroundColor: const Color(0xffF8F9FB),
      body: SafeArea(
        child: Column(
          children: [
            // COMPACT HEADER
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: BoxDecoration(
                color: const Color(0xffFFF5F8),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(20),
                  bottomRight: Radius.circular(20),
                ),
                boxShadow: [
                  BoxShadow(
                    color: _primary.withOpacity(.045),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xffF4D5E2),
                        ),
                      ),
                      child: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 16,
                        color: _primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Checkout',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: Color(0xff222222),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${cart.totalItems} item${cart.totalItems == 1 ? "" : "s"}',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Icon(
                          Icons.lock_outline,
                          size: 12,
                          color: Colors.green,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Secure',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Colors.green,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // CHECKOUT CONTENT
            Expanded(
              child: cart.isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: _primary,
                      ),
                    )
                  : cart.error != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              cart.error!,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(
                            16,
                            12,
                            16,
                            12,
                          ),
                          children: [
                            AddressSection(
                              hasAddress: _selectedAddress != null,
                              name: _selectedAddress?.fullName ?? '',
                              phone: _selectedAddress?.phone ?? '',
                              address:
                                  _selectedAddress?.fullAddress ?? '',
                              onAdd: _selectAddress,
                              onChange: _selectAddress,
                            ),

                            const SizedBox(height: 12),

                            DeliverySection(
                              selected: _delivery,
                              onChanged: (value) {
                                setState(() {
                                  _delivery = value;
                                });
                              },
                            ),

                            const SizedBox(height: 12),

                            OrderSummarySection(
                              items: cart.items,
                            ),

                            const SizedBox(height: 12),

                            CouponSection(
                              appliedCoupon: null,
                              onApply: () {
                                // Coupon integration can be added here.
                              },
                            ),

                            const SizedBox(height: 12),

                            OrderNotesSection(
                              controller: _orderNotesController,
                            ),

                            const SizedBox(height: 12),

                            _buildOrderPricingCard(cart),

                            const SizedBox(height: 12),

                            PriceSummarySection(
                              subtotal: subtotal,
                              shipping: shipping,
                              discount: discount,
                              gst: gst,
                            ),

                            const SizedBox(height: 100),
                          ],
                        ),
            ),
          ],
        ),
      ),

      // COMPACT FIXED TOTAL BAR
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 11, 16, 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(.055),
              blurRadius: 14,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total Payable',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '₹${totalPayable.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w900,
                            color: _primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          elevation: 0,
                          backgroundColor: _primary,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor:
                              _primary.withOpacity(.45),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: cart.isEmpty ||
                                cart.isLoading ||
                                cart.error != null ||
                                _selectedAddress == null ||
                                _placingOrder
                            ? null
                            : _placeOrder,
                        child: _placingOrder
                            ? const Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 17,
                                    height: 17,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'Placing...',
                                    style: TextStyle(fontSize: 13),
                                  ),
                                ],
                              )
                            : const Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.center,
                                children: [
                                  Text(
                                    'Place Order',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  SizedBox(width: 7),
                                  Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 18,
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.lock,
                    size: 13,
                    color: Colors.green.shade700,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '100% Secure Checkout',
                    style: TextStyle(
                      color: Colors.green.shade700,
                      fontWeight: FontWeight.w600,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
