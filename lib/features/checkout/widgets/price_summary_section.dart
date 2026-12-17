import 'package:flutter/material.dart';

class PriceSummarySection extends StatelessWidget {
  final double subtotal;
  final double shipping;
  final double discount;
  final double gst;

  const PriceSummarySection({
    super.key,
    required this.subtotal,
    required this.shipping,
    required this.discount,
    required this.gst,
  });

  static const Color _primary = Color(0xFFD81B78);
  static const Color _dark = Color(0xFF28202A);
  static const Color _muted = Color(0xFF817780);
  static const Color _green = Color(0xFF168653);

  @override
  Widget build(BuildContext context) {
    // Subtotal already contains the active order-slab prices.
    // Do not apply the slab discount again here.
    final total = subtotal + shipping + gst - discount;

    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF0E5EB)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF351326).withOpacity(.045),
            blurRadius: 17,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF0F6),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.receipt_long_rounded,
                  color: _primary,
                  size: 21,
                ),
              ),
              const SizedBox(width: 11),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Price details',
                      style: TextStyle(
                        color: _dark,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'A clear breakdown of your order',
                      style: TextStyle(
                        color: _muted,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _row(
            'Subtotal',
            '₹${subtotal.toStringAsFixed(2)}',
          ),
          const SizedBox(height: 13),
          _row(
            'Shipping',
            shipping == 0
                ? 'FREE'
                : '₹${shipping.toStringAsFixed(2)}',
            valueColor: shipping == 0 ? _green : _dark,
          ),
          const SizedBox(height: 13),
          _row(
            'Discount',
            '- ₹${discount.toStringAsFixed(2)}',
            valueColor: discount > 0 ? _green : _dark,
          ),
          const SizedBox(height: 13),
          _row(
            'GST',
            '₹${gst.toStringAsFixed(2)}',
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 17),
            child: Divider(
              height: 1,
              color: Color(0xFFF0E8ED),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF6FA),
              borderRadius: BorderRadius.circular(13),
            ),
            child: _row(
              'Grand total',
              '₹${total.toStringAsFixed(2)}',
              isTotal: true,
              valueColor: _primary,
            ),
          ),
          const SizedBox(height: 10),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.verified_user_outlined,
                size: 13,
                color: _green,
              ),
              SizedBox(width: 5),
              Text(
                'Your slab-adjusted prices are included',
                style: TextStyle(
                  color: _green,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _row(
    String title,
    String value, {
    Color? valueColor,
    bool isTotal = false,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: isTotal ? _dark : _muted,
              fontSize: isTotal ? 13 : 11,
              fontWeight: isTotal ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          textAlign: TextAlign.end,
          style: TextStyle(
            color: valueColor ?? _dark,
            fontSize: isTotal ? 17 : 12,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}
