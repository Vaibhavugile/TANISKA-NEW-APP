
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../providers/cart_provider.dart';

import '../widgets/cart_bottom_bar.dart';
import '../widgets/cart_item_card.dart';
import '../widgets/empty_cart.dart';

import '../../checkout/screens/checkout_screen.dart';
import '../../home/home_screen.dart';
import '../../home/widgets/price_change_celebration.dart';

class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  static const Color primary = Color(0xffD81B78);
  static const Color background = Color(0xffFFF8FB);
  static const Color dark = Color(0xff28202A);
  static const Color green = Color(0xff159957);

  @override
  Widget build(BuildContext context) {
    return Consumer<CartProvider>(
      builder: (context, cart, child) {
        return Scaffold(
          backgroundColor: background,
          body: Stack(
            children: [
              // Background decorations
              Positioned(
                top: -120,
                right: -100,
                child: Container(
                  width: 260,
                  height: 260,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xffF8BBD0)
                        .withOpacity(.25),
                  ),
                ),
              ),

              Positioned(
                bottom: -140,
                left: -120,
                child: Container(
                  width: 300,
                  height: 300,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xffFCE4EC)
                        .withOpacity(.9),
                  ),
                ),
              ),

              SafeArea(
                child: Column(
                  children: [
                    _buildHeader(context, cart),

                    Expanded(
                      child: Builder(
                        builder: (_) {
                          if (cart.isLoading) {
                            return const Center(
                              child: CircularProgressIndicator(
                                color: primary,
                              ),
                            );
                          }

                          if (cart.error != null) {
                            return Center(
                              child: Padding(
                                padding:
                                    const EdgeInsets.all(24),
                                child: Text(
                                  cart.error!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.red,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            );
                          }

                          if (cart.isEmpty) {
                            return const EmptyCart();
                          }

                          return RefreshIndicator(
                            color: primary,
                            onRefresh: cart.refresh,
                            child: ListView.builder(
                              physics:
                                  const BouncingScrollPhysics(),
                              padding:
                                  const EdgeInsets.only(
                                bottom: 140,
                                top: 6,
                              ),
                              itemCount:
                                  cart.items.length + 1,
                              itemBuilder: (_, index) {
                                if (index == 0) {
                                  return _buildOrderPricingCard(
                                    cart,
                                  );
                                }

                                return CartItemCard(
                                  item: cart.items[index - 1],
                                );
                              },
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              // Show the pricing-upgrade celebration above the cart.
              const PriceChangeCelebration(),
            ],
          ),

          bottomNavigationBar: cart.hasItems
              ? CartBottomBar(
                  totalItems: cart.totalItems,
                  totalPrice: cart.totalPrice,
                  onCheckout: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            const CheckoutScreen(),
                      ),
                    );
                  },
                )
              : null,
        );
      },
    );
  }

  // =========================================================
  // HEADER
  // =========================================================

  Widget _buildHeader(
    BuildContext context,
    CartProvider cart,
  ) {
    return Container(
      margin: const EdgeInsets.fromLTRB(
        12,
        8,
        12,
        8,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(.94),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white,
        ),
        boxShadow: [
          BoxShadow(
            color: primary.withOpacity(.07),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(
                  builder: (_) => const HomeScreen(),
                ),
                (route) => false,
              );
            },
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xffFCE4EC),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: primary,
                size: 17,
              ),
            ),
          ),

          const SizedBox(width: 11),

          Expanded(
            child: Row(
              children: [
                const Text(
                  'My Cart',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Color(0xff222222),
                    height: 1,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xffFCE4EC),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${cart.totalItems}',
                    style: const TextStyle(
                      color: primary,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (cart.hasItems)
            InkWell(
              borderRadius: BorderRadius.circular(11),
              onTap: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(18),
                    ),
                    title: const Text('Clear Cart?'),
                    content: const Text(
                      'Remove all items from your cart?',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () =>
                            Navigator.pop(context, false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: primary,
                        ),
                        onPressed: () =>
                            Navigator.pop(context, true),
                        child: const Text('Clear'),
                      ),
                    ],
                  ),
                );

                if (confirm == true) {
                  await cart.clearCart();
                }
              },
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xffFFF1F5),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.delete_sweep_outlined,
                  color: primary,
                  size: 20,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // =========================================================
  // ORDER PRICING SUMMARY
  // =========================================================

  Widget _buildOrderPricingCard(CartProvider cart) {
    final pricing = cart.orderPricing;

    if (pricing == null) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: primary,
          ),
        ),
      );
    }

    final nextSlab = pricing.nextSlab;
    final activeSlab = pricing.activeSlab;

    final progress = nextSlab == null
        ? 1.0
        : nextSlab.qualifyingValue <= 0
            ? 1.0
            : (pricing.qualificationSubtotal /
                    nextSlab.qualifyingValue)
                .clamp(0.0, 1.0)
                .toDouble();

    return Container(
      margin: const EdgeInsets.fromLTRB(
        14,
        8,
        14,
        12,
      ),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xffF3D5E3),
        ),
        boxShadow: [
          BoxShadow(
            color: primary.withOpacity(.06),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xffFCE4EC),
                  borderRadius:
                      BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.workspace_premium_rounded,
                  color: primary,
                  size: 21,
                ),
              ),

              const SizedBox(width: 10),

              const Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Order benefits',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: dark,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Your current pricing level',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),

              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xffFFF0F6),
                  borderRadius:
                      BorderRadius.circular(20),
                ),
                child: Text(
                  activeSlab?.label ?? 'Current slab',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: primary,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Qualification subtotal
          _pricingRow(
            'Qualification subtotal',
            pricing.qualificationSubtotal,
          ),

          const SizedBox(height: 10),

          // Actual repriced subtotal
          _pricingRow(
            'Your current order total',
            pricing.currentSubtotal,
            isBold: true,
          ),

          const SizedBox(height: 12),

          // Savings
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xffF0FAF4),
              borderRadius:
                  BorderRadius.circular(13),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.savings_outlined,
                  color: green,
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'You save with this slab',
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(0xff315B42),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  '₹${pricing.savings.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: green,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 17),

          // Next slab
          if (nextSlab != null) ...[
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Next pricing slab',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: dark,
                    ),
                  ),
                ),
                Text(
                  nextSlab.label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: primary,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 9),

            ClipRRect(
              borderRadius:
                  BorderRadius.circular(20),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                backgroundColor:
                    const Color(0xffFCE4EC),
                valueColor:
                    const AlwaysStoppedAnimation(
                  primary,
                ),
              ),
            ),

            const SizedBox(height: 9),

            Text(
              'Add ₹${pricing.amountToNextSlab.toStringAsFixed(2)} more to reach this slab.',
              style: const TextStyle(
                fontSize: 11,
                color: Colors.black54,
                fontWeight: FontWeight.w500,
              ),
            ),

            const SizedBox(height: 14),

            const Divider(
              height: 1,
              color: Color(0xffF1E8ED),
            ),

            const SizedBox(height: 12),

            _pricingRow(
              'Projected total at next slab',
              pricing.nextTierProjectedSubtotal,
            ),

            const SizedBox(height: 8),

            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Additional projected savings',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.black54,
                    ),
                  ),
                ),
                Text(
                  '₹${pricing.nextTierSavings.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: green,
                  ),
                ),
              ],
            ),
          ] else
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xffF0FAF4),
                borderRadius:
                    BorderRadius.circular(12),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.check_circle_rounded,
                    color: green,
                    size: 19,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'You have reached the highest available pricing slab!',
                      style: TextStyle(
                        fontSize: 12,
                        color: green,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // =========================================================
  // PRICING ROW
  // =========================================================

  Widget _pricingRow(
    String label,
    double amount, {
    bool isBold = false,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Colors.black54,
              fontWeight:
                  isBold ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        Text(
          '₹${amount.toStringAsFixed(2)}',
          style: TextStyle(
            fontSize: isBold ? 14 : 12,
            color: dark,
            fontWeight:
                isBold ? FontWeight.w900 : FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
