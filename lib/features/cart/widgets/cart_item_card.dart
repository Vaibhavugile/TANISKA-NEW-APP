import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../models/cart_item_model.dart';
import '../../../providers/cart_provider.dart';
import 'quantity_selector.dart';

class CartItemCard extends StatelessWidget {
  final CartItemModel item;

  const CartItemCard({
    super.key,
    required this.item,
  });

  static const Color _primary = Color(0xFFD81B78);
  static const Color _dark = Color(0xFF28202A);
  static const Color _muted = Color(0xFF77717A);
  static const Color _softPink = Color(0xFFFFF1F6);

  @override
  Widget build(BuildContext context) {
    final cart = context.read<CartProvider>();
    final lineTotal = item.unitPrice * item.quantity;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFF0E7EC)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3D1830).withOpacity(.045),
            blurRadius: 13,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _buildProductImage(),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  item.productName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _dark,
                    fontSize: 13,
                    height: 1.25,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (item.productCode.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    'Code: ${item.productCode}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _muted,
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                if (item.variation != null &&
                    (item.variation!.color.isNotEmpty ||
                        item.variation!.size.isNotEmpty)) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    children: [
                      if (item.variation?.color.isNotEmpty == true)
                        _miniTag(
                          icon: Icons.palette_outlined,
                          label: item.variation!.color,
                        ),
                      if (item.variation?.size.isNotEmpty == true)
                        _miniTag(
                          icon: Icons.straighten_rounded,
                          label: item.variation!.size,
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 9),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'UNIT PRICE',
                            style: TextStyle(
                              color: _muted,
                              fontSize: 8,
                              letterSpacing: .7,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '₹${item.unitPrice.toStringAsFixed(2)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _primary,
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Item total  ₹${lineTotal.toStringAsFixed(2)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _dark,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    QuantitySelector(
                      quantity: item.quantity,
                      onIncrease: () => _changeQuantity(
                        context: context,
                        action: () => cart.increaseQuantity(item: item),
                      ),
                      onDecrease: () => _changeQuantity(
                        context: context,
                        action: () => cart.decreaseQuantity(item: item),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 3),
          SizedBox(
            width: 32,
            height: 34,
            child: IconButton(
              padding: EdgeInsets.zero,
              tooltip: 'Remove item',
              splashRadius: 18,
              onPressed: () => _removeItem(context, cart),
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: Color(0xFF9B8F97),
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductImage() {
    return Container(
      width: 76,
      height: 84,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF9FB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF5EAF0)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          item.image,
          fit: BoxFit.contain,
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return const Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 1.8,
                  color: _primary,
                ),
              ),
            );
          },
          errorBuilder: (_, __, ___) => const Center(
            child: Icon(
              Icons.image_not_supported_outlined,
              color: Color(0xFFBDB5BA),
              size: 25,
            ),
          ),
        ),
      ),
    );
  }

  static Widget _miniTag({
    required IconData icon,
    required String label,
  }) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 110),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: _softPink,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: _primary),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFFC2185B),
                fontSize: 9,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _changeQuantity({
    required BuildContext context,
    required Future<void> Function() action,
  }) async {
    try {
      await action();
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString()),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _removeItem(
    BuildContext context,
    CartProvider cart,
  ) async {
    try {
      await cart.removeItem(item.id);
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString()),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}
