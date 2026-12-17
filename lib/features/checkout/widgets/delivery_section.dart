
import 'package:flutter/material.dart';

enum DeliveryType {
  standard,
  express,
}

class DeliverySection extends StatelessWidget {
  final DeliveryType selected;
  final ValueChanged<DeliveryType> onChanged;

  const DeliverySection({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  static const Color primary = Color(0xffE91E63);
  static const Color ink = Color(0xff29232B);
  static const Color muted = Color(0xff89818A);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xffF1E9ED)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.025),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.local_shipping_outlined,
                color: primary,
                size: 20,
              ),
              SizedBox(width: 9),
              Text(
                'Delivery Method',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: ink,
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          _DeliveryTile(
            icon: Icons.local_shipping_rounded,
            title: 'Standard Delivery',
            subtitle: 'Estimated: Fri, 31 Jul - Sun, 2 Aug',
            badge: 'Recommended',
            badgeColor: Colors.green,
            price: 'FREE',
            selected: selected == DeliveryType.standard,
            onTap: () => onChanged(DeliveryType.standard),
          ),

          const SizedBox(height: 10),

          _DeliveryTile(
            icon: Icons.bolt_rounded,
            title: 'Express Delivery',
            subtitle: 'Estimated: Tomorrow',
            badge: 'Fastest',
            badgeColor: Colors.orange,
            price: '₹150',
            selected: selected == DeliveryType.express,
            onTap: () => onChanged(DeliveryType.express),
          ),
        ],
      ),
    );
  }
}

class _DeliveryTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String badge;
  final Color badgeColor;
  final String price;
  final bool selected;
  final VoidCallback onTap;

  const _DeliveryTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.badgeColor,
    required this.price,
    required this.selected,
    required this.onTap,
  });

  static const Color primary = Color(0xffE91E63);
  static const Color ink = Color(0xff29232B);
  static const Color muted = Color(0xff89818A);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(
            horizontal: 11,
            vertical: 12,
          ),
          decoration: BoxDecoration(
            color: selected
                ? const Color(0xffFFF3F7)
                : const Color(0xffFCFCFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? primary
                  : const Color(0xffEAE6E9),
              width: selected ? 1.3 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                color: selected ? primary : Colors.grey.shade400,
                size: 19,
              ),

              const SizedBox(width: 10),

              Container(
                width: 37,
                height: 37,
                decoration: BoxDecoration(
                  color: primary.withOpacity(.09),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  icon,
                  color: primary,
                  size: 20,
                ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            color: ink,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: badgeColor.withOpacity(.10),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            badge,
                            style: TextStyle(
                              color: badgeColor,
                              fontSize: 8,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 5),

                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: muted,
                        fontSize: 11,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 7),

              Text(
                price,
                style: const TextStyle(
                  color: primary,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
