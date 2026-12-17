import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../providers/cart_provider.dart';

/// Full-screen celebration shown only when the active order-pricing slab
/// moves upward after the initial cart pricing result has loaded.
class PriceChangeCelebration extends StatefulWidget {
  const PriceChangeCelebration({super.key});

  @override
  State<PriceChangeCelebration> createState() =>
      _PriceChangeCelebrationState();
}

class _PriceChangeCelebrationState extends State<PriceChangeCelebration>
    with TickerProviderStateMixin {
  String? _previousPricingKey;
  bool _hasReceivedInitialPricing = false;
  bool _visible = false;
  String _unlockedLabel = '';
  double _newSubtotal = 0;
  double _savings = 0;

  late final AnimationController _entranceController;
  late final AnimationController _sparkleController;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );

    _sparkleController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )..repeat();

    _scaleAnimation = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.elasticOut,
    );

    _fadeAnimation = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOut,
    );
  }

  void _onPricingChanged(CartProvider cart) {
    if (cart.isLoading || cart.isEmpty) return;

    final key = cart.activePricingKey;
    if (key == null || key.isEmpty) return;

    if (!_hasReceivedInitialPricing) {
      _hasReceivedInitialPricing = true;
      _previousPricingKey = key;
      return;
    }

    if (key == _previousPricingKey) return;

    final previousKey = _previousPricingKey;
    _previousPricingKey = key;

    // A change from the initial role to a different role is an upgrade;
    // a later change back to the permanent role is a downgrade and is silent.
    if (previousKey == null || key == cart.permanentPricingKey) return;

    final pricing = cart.orderPricing;
    final label = pricing?.activeSlab?.label.trim() ?? '';
    if (label.isEmpty) return;

    setState(() {
      _unlockedLabel = label;
      _newSubtotal = cart.totalPrice;
      _savings = cart.savings;
      _visible = true;
    });

    _entranceController
      ..reset()
      ..forward();
  }

  void _dismiss() {
    _entranceController.reverse().then((_) {
      if (mounted) setState(() => _visible = false);
    });
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _sparkleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Consumer<CartProvider>(
        builder: (context, cart, child) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _onPricingChanged(cart);
          });

          if (!_visible) return const SizedBox.shrink();

          return Material(
            color: Colors.black.withValues(alpha: 0.72),
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: AnimatedBuilder(
                      animation: _sparkleController,
                      builder: (context, _) => CustomPaint(
                        painter: _CelebrationPainter(
                          progress: _sparkleController.value,
                        ),
                      ),
                    ),
                  ),
                  ScaleTransition(
                    scale: _scaleAnimation,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 26),
                      child: Container(
                        width: 440,
                        padding: const EdgeInsets.fromLTRB(26, 34, 26, 28),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(30),
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xff292018),
                              Color(0xff15120F),
                              Color(0xff302319),
                            ],
                          ),
                          border: Border.all(
                            color: const Color(0xffD8B36A).withValues(alpha: .7),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xffD8B36A)
                                  .withValues(alpha: .22),
                              blurRadius: 55,
                              spreadRadius: 3,
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 76,
                              height: 76,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: const Color(0xffD8B36A)
                                    .withValues(alpha: .14),
                                border: Border.all(
                                  color: const Color(0xffE8C77F),
                                  width: 1.4,
                                ),
                              ),
                              child: const Icon(
                                Icons.workspace_premium_rounded,
                                color: Color(0xffF3D99B),
                                size: 39,
                              ),
                            ),
                            const SizedBox(height: 22),
                            const Text(
                              'A BETTER PRICE, UNLOCKED',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Color(0xffE8C77F),
                                fontSize: 11,
                                letterSpacing: 2.1,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'Congratulations!',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -.6,
                              ),
                            ),
                            const SizedBox(height: 9),
                            Text(
                              'You have unlocked $_unlockedLabel pricing.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xffE8DED0),
                                fontSize: 15,
                                height: 1.5,
                              ),
                            ),
                            const SizedBox(height: 25),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 17,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: .06),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: .10),
                                ),
                              ),
                              child: Column(
                                children: [
                                  const Text(
                                    'YOUR UPDATED ORDER VALUE',
                                    style: TextStyle(
                                      color: Color(0xffBFB3A2),
                                      fontSize: 10,
                                      letterSpacing: 1.3,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 7),
                                  Text(
                                    _money(_newSubtotal),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 30,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  if (_savings > 0) ...[
                                    const SizedBox(height: 10),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xff1D6A4B)
                                            .withValues(alpha: .35),
                                        borderRadius: BorderRadius.circular(30),
                                      ),
                                      child: Text(
                                        'You save ${_money(_savings)}',
                                        style: const TextStyle(
                                          color: Color(0xff9AE2BC),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 24),
                            SizedBox(
                              width: double.infinity,
                              height: 52,
                              child: ElevatedButton(
                                onPressed: _dismiss,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xffD8B36A),
                                  foregroundColor: const Color(0xff21180D),
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(15),
                                  ),
                                ),
                                child: const Text(
                                  'Continue Shopping',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 18,
                    right: 18,
                    child: SafeArea(
                      child: IconButton(
                        onPressed: _dismiss,
                        icon: const Icon(Icons.close_rounded),
                        color: Colors.white70,
                        tooltip: 'Close celebration',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  String _money(double value) =>
      '₹${value.toStringAsFixed(2).replaceAllMapped(
            RegExp(r'(\d)(?=(\d{3})+\.)'),
            (match) => '${match[1]},',
          )}';
}

class _CelebrationPainter extends CustomPainter {
  final double progress;

  const _CelebrationPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(19);
    final paint = Paint()..style = PaintingStyle.fill;

    const colors = [
      Color(0xffE8C77F),
      Color(0xffF7E7BD),
      Color(0xffC99A4A),
      Color(0xffFFFFFF),
    ];

    for (var i = 0; i < 42; i++) {
      final x = random.nextDouble() * size.width;
      final startY = random.nextDouble() * size.height;
      final y = (startY + progress * size.height * 0.75) % size.height;
      final radius = 1.2 + random.nextDouble() * 2.4;
      paint.color = colors[i % colors.length].withValues(
        alpha: .25 + (math.sin(progress * math.pi * 2 + i) + 1) * .25,
      );
      canvas.drawCircle(Offset(x, y), radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _CelebrationPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
