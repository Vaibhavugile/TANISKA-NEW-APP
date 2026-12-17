
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../providers/cart_provider.dart';
import '../../../services/cart_pricing_engine.dart';

class OrderPricingPromo extends StatelessWidget {
  const OrderPricingPromo({super.key});

  static const Color _pink = Color(0xffD81B78);
  static const Color _ink = Color(0xff28202A);
  static const Color _muted = Color(0xff89818A);
  static const Color _green = Color(0xff168A50);

  String _money(double value) {
    return '₹${value.toStringAsFixed(0)}';
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<CartProvider>(
      builder: (context, cart, _) {
        final CartPricingResult? pricing = cart.orderPricing;

        if (pricing == null || cart.isLoading) {
          return const SizedBox.shrink();
        }

        final active = pricing.activeSlab;
        final next = pricing.nextSlab;

        final currentValue = pricing.currentSubtotal;
        final qualificationValue = pricing.qualificationSubtotal;
        final remaining = pricing.amountToNextSlab;

        final progress = next == null || next.qualifyingValue <= 0
            ? 1.0
            : (qualificationValue / next.qualifyingValue)
                .clamp(0.0, 1.0)
                .toDouble();

        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: Container(
            key: ValueKey(
              '${pricing.activePricingKey}_${next?.pricingKey}_${qualificationValue.toStringAsFixed(0)}',
            ),
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(14, 5, 14, 12),
            padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.88),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: const Color(0xffF2E1E9),
                width: 0.8,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    // CURRENT TIER
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'YOUR CURRENT PRICE',
                            style: TextStyle(
                              fontSize: 8,
                              letterSpacing: 0.55,
                              color: _muted,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  active?.label ?? 'Current tier',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: _pink,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                _money(currentValue),
                                style: const TextStyle(
                                  color: _ink,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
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
                      color: const Color(0xffF0E8ED),
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                    ),

                    // NEXT TIER
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            next == null ? 'BEST PRICE UNLOCKED' : 'NEXT UNLOCK',
                            style: const TextStyle(
                              fontSize: 8,
                              letterSpacing: 0.45,
                              color: _muted,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          if (next != null)
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    next.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: _pink,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    '${_money(remaining)} left',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: _ink,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          else
                            const Text(
                              'Highest slab reached',
                              style: TextStyle(
                                color: _green,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                // PROGRESS
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 5,
                    backgroundColor: const Color(0xffF5E8EF),
                    valueColor: const AlwaysStoppedAnimation<Color>(_pink),
                  ),
                ),

                const SizedBox(height: 7),

                Row(
                  children: [
                    Expanded(
                      child: Text(
                        next == null
                            ? 'You have unlocked your best available pricing.'
                            : '${_money(qualificationValue)} / ${_money(next.qualifyingValue)} qualifying order value',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _muted,
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),

                    if (next != null && pricing.nextTierSavings > 0)
                      Flexible(
                        child: Text(
                          'Save ${_money(pricing.nextTierSavings)} more',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                            color: _green,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      )
                    else if (pricing.savings > 0)
                      Text(
                        'Saving ${_money(pricing.savings)}',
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
          ),
        );
      },
    );
  }
}
