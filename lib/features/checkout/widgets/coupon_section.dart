
import 'package:flutter/material.dart';

class CouponSection extends StatelessWidget {
  final String? appliedCoupon;
  final VoidCallback onApply;

  const CouponSection({
    super.key,
    this.appliedCoupon,
    required this.onApply,
  });

  static const Color primary = Color(0xffE91E63);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xffF1E9ED)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.local_offer_outlined,
                color: primary,
                size: 20,
              ),
              SizedBox(width: 9),
              Text(
                'Coupons & Offers',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Color(0xff29232B),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onApply,
              borderRadius: BorderRadius.circular(13),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: const Color(0xffEEE8EC),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: primary.withOpacity(.09),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.sell_outlined,
                        color: primary,
                        size: 18,
                      ),
                    ),

                    const SizedBox(width: 10),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            appliedCoupon ?? 'Apply Coupon',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: Color(0xff29232B),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            appliedCoupon == null
                                ? 'View available offers'
                                : 'Coupon applied successfully',
                            style: const TextStyle(
                              color: Color(0xff89818A),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 14,
                      color: Colors.grey,
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 11),

          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 11,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: const Color(0xffEFF9F2),
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.local_shipping_outlined,
                  color: Color(0xff21834A),
                  size: 17,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Free shipping on orders above ₹999',
                    style: TextStyle(
                      color: Color(0xff21834A),
                      fontSize: 11,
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
}
