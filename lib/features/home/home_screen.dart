import 'package:flutter/material.dart';

import '../../../models/category_model.dart';
import '../../../models/home_product_model.dart';
import '../../../services/latest_products_service.dart';
import '../../../services/user_role_service.dart';
import '../products/screens/all_products_screen.dart';
import '../splash/widgets/luxury_background.dart';
import 'widgets/category_section.dart';
import 'widgets/latest_products_section.dart';
import 'widgets/price_change_celebration.dart';
import 'widgets/sticky_order_pricing_bar.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<List<HomeProductModel>> _latestProductsFuture;
  CategoryModel? _selectedCategory;

  @override
  void initState() {
    super.initState();
    _loadProducts();
    _initialize();
  }

  Future<void> _initialize() async {
    await UserRoleService.instance.loadUserRole();
    if (!mounted) return;
    setState(_loadProducts);
  }

  void _loadProducts() {
    _latestProductsFuture = LatestProductsService().getLatestProducts(
      categoryId: _selectedCategory?.id,
    );
  }

  Future<void> _refresh() async {
    setState(_loadProducts);
    await _latestProductsFuture;
  }

  void _onCategorySelected(CategoryModel? category) {
    setState(() {
      _selectedCategory = category;
      _loadProducts();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBFD),
      body: Stack(
        children: [
          LuxuryBackground(
            child: SafeArea(
              bottom: false,
              child: RefreshIndicator(
                color: const Color(0xFFD81B78),
                onRefresh: _refresh,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  slivers: [
                    const SliverToBoxAdapter(
                      child: SizedBox(height: 10),
                    ),
                    SliverToBoxAdapter(
                      child: CategorySection(
                        onCategorySelected: _onCategorySelected,
                      ),
                    ),
                    const SliverToBoxAdapter(
                      child: SizedBox(height: 22),
                    ),
                    SliverToBoxAdapter(
                      child: LatestProductsSection(
                        future: _latestProductsFuture,
                        onViewAll: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const AllProductsScreen(),
                            ),
                          );
                        },
                      ),
                    ),
                    const SliverToBoxAdapter(
                      child: SizedBox(height: 18),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const PriceChangeCelebration(),
        ],
      ),
      // This is intentionally retained above the app's main bottom navigation.
      bottomNavigationBar: const StickyOrderPricingBar(),
    );
  }
}
