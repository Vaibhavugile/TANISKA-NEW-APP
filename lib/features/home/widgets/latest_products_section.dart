import 'package:flutter/material.dart';

import '../../../models/home_product_model.dart';
import 'order_pricing_promo.dart';
import 'premium_product_card.dart';

class LatestProductsSection extends StatelessWidget {
  final Future<List<HomeProductModel>> future;
  final VoidCallback? onViewAll;

  const LatestProductsSection({
    super.key,
    required this.future,
    this.onViewAll,
  });

  static const Color _ink = Color(0xFF2B232B);
  static const Color _muted = Color(0xFF8B818A);
  static const Color _accent = Color(0xFFD81B78);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<HomeProductModel>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 42),
            child: Center(
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: _accent,
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Icon(Icons.cloud_off_outlined, size: 38, color: _muted),
                const SizedBox(height: 10),
                const Text(
                  'Could not load products',
                  style: TextStyle(
                    color: _ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Please pull down to refresh.',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                ),
              ],
            ),
          );
        }

        final products = snapshot.data ?? const <HomeProductModel>[];
        if (products.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 42),
            child: Column(
              children: [
                Icon(Icons.diamond_outlined, size: 42, color: Color(0xFFB9AEB5)),
                SizedBox(height: 12),
                Text(
                  'No products available',
                  style: TextStyle(
                    color: _ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          );
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final columns = width >= 900 ? 4 : width >= 620 ? 3 : 2;
            final horizontalPadding = width < 360 ? 14.0 : 18.0;
            final spacing = width < 360 ? 10.0 : 12.0;
            final cardExtent = columns == 2
                ? (width < 360 ? 350.0 : 366.0)
                : columns == 3
                    ? 390.0
                    : 410.0;

            return Padding(
              padding: EdgeInsets.fromLTRB(horizontalPadding, 0, horizontalPadding, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Latest Collection',
                              style: TextStyle(
                                color: _ink,
                                fontSize: 21,
                                height: 1.15,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -.45,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Fresh picks selected for you',
                              style: TextStyle(
                                color: _muted,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (onViewAll != null)
                        TextButton(
                          onPressed: onViewAll,
                          style: TextButton.styleFrom(
                            foregroundColor: _accent,
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'View all',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                              SizedBox(width: 3),
                              Icon(Icons.arrow_forward_rounded, size: 15),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const OrderPricingPromo(),
                  const SizedBox(height: 4),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    clipBehavior: Clip.none,
                    itemCount: products.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: spacing,
                      mainAxisSpacing: spacing,
                      mainAxisExtent: cardExtent,
                    ),
                    itemBuilder: (context, index) {
                      return PremiumProductCard(product: products[index]);
                    },
                  ),
                  const SizedBox(height: 18),
                  if (onViewAll != null)
                    Center(
                      child: OutlinedButton.icon(
                        onPressed: onViewAll,
                        icon: const Icon(Icons.grid_view_rounded, size: 16),
                        label: const Text('Explore all products'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _accent,
                          side: const BorderSide(color: Color(0xFFF0C7D9)),
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
