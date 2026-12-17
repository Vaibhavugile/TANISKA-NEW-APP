import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../providers/cart_provider.dart';
import '../../cart/screens/cart_screen.dart';

/// A compact, persistent order-pricing summary for product browsing screens.
///
/// The bar listens to CartProvider, so totals, savings and slab progress update
/// automatically whenever cart quantities or order pricing change.
class StickyOrderPricingBar extends StatelessWidget {
  const StickyOrderPricingBar({super.key});

  static const Color _ink = Color(0xFF241B22);
  static const Color _accent = Color(0xFFE91E63);
  static const Color _muted = Color(0xFF827780);

  String _money(double value) {
    return '₹${value.toStringAsFixed(0)}';
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<CartProvider>(
      builder: (context, cart, _) {
        if (cart.isLoading || !cart.hasItems) {
          return const SizedBox.shrink();
        }

        final pricing = cart.orderPricing;
        final activeSlab = pricing?.activeSlab;
        final nextSlab = pricing?.nextSlab;

        final currentValue = cart.totalPrice;
        final qualificationValue = cart.qualificationSubtotal;
        final savings = cart.savings;
        final remaining = cart.amountToNextSlab;

        final nextThreshold = nextSlab?.qualifyingValue ??
            (qualificationValue + remaining);

        final progress = nextSlab == null || nextThreshold <= 0
            ? 1.0
            : (qualificationValue / nextThreshold).clamp(0.0, 1.0);

        final rawActiveLabel = activeSlab?.label.trim() ?? '';
        final activeLabel =
            rawActiveLabel.isEmpty ? 'Current price' : rawActiveLabel;

        final nextLabel = nextSlab?.label ?? 'Next price slab';

        return Material(
          color: Colors.white,
          elevation: 14,
          shadowColor: Colors.black.withOpacity(0.12),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 11, 16, 11),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: _accent.withOpacity(0.09),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.local_offer_rounded,
                          color: _accent,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              activeLabel.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _muted,
                                fontSize: 9,
                                letterSpacing: 1.0,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Text(
                                  _money(currentValue),
                                  style: const TextStyle(
                                    color: _ink,
                                    fontSize: 17,
                                    height: 1,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                if (savings > 0) ...[
                                  const SizedBox(width: 7),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE8F5E9),
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    child: Text(
                                      'SAVE ${_money(savings)}',
                                      style: const TextStyle(
                                        color: Color(0xFF21834A),
                                        fontSize: 9,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 40,
                        child: FilledButton(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const CartScreen(),
                              ),
                            );
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: _ink,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 15,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 0,
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'VIEW CART',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: .5,
                                ),
                              ),
                              SizedBox(width: 5),
                              Icon(Icons.arrow_forward_rounded, size: 15),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (nextSlab != null) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Add ${_money(remaining)} to unlock $nextLabel',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _ink,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${(progress * 100).round()}%',
                          style: const TextStyle(
                            color: _accent,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 5,
                        backgroundColor: const Color(0xFFF1E9EE),
                        valueColor:
                            const AlwaysStoppedAnimation<Color>(_accent),
                      ),
                    ),
                    if (cart.nextTierSavings > 0) ...[
                      const SizedBox(height: 5),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Reach the next slab and save up to ${_money(cart.nextTierSavings)} more',
                          style: const TextStyle(
                            color: Color(0xFF21834A),
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ] else ...[
                    const SizedBox(height: 7),
                    const Row(
                      children: [
                        Icon(
                          Icons.verified_rounded,
                          color: Color(0xFF21834A),
                          size: 14,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'You have unlocked the highest available order slab',
                          style: TextStyle(
                            color: Color(0xFF21834A),
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
