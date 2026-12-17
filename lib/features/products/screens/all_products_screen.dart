import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../models/home_product_model.dart';
import '../../../services/latest_products_service.dart';
import '../../home/widgets/category_section.dart';
import '../../home/widgets/premium_product_card.dart';
import '../../home/widgets/sticky_order_pricing_bar.dart';
import '../../home/widgets/price_change_celebration.dart';
import '../../navigation/screens/main_navigation_screen.dart';
class AllProductsScreen extends StatefulWidget {
  const AllProductsScreen({super.key});

  @override
  State<AllProductsScreen> createState() => _AllProductsScreenState();
}
class _AllProductsScreenState extends State<AllProductsScreen> {
  //----------------------------------------------------------
  // SERVICES
  //----------------------------------------------------------

  final LatestProductsService _service = LatestProductsService();

  //----------------------------------------------------------
  // CONTROLLERS
  //----------------------------------------------------------

  final ScrollController _scrollController = ScrollController();

  //----------------------------------------------------------
  // DATA
  //----------------------------------------------------------

  final List<HomeProductModel> _products = [];

  /// Cursor for appProducts
  DocumentSnapshot? _lastAppProductDocument;

  /// Cursor for products
  DocumentSnapshot? _lastProductDocument;

  /// true = loading appProducts
  /// false = loading products
  bool _loadingAppProducts = true;

  String? _selectedCategory;

  //----------------------------------------------------------
  // STATE
  //----------------------------------------------------------

  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  String? _loadError;

  static const int _pageSize = 20;

  //----------------------------------------------------------
  // INIT
  //----------------------------------------------------------

  @override
  void initState() {
    super.initState();

    _loadInitialProducts();

    _scrollController.addListener(_onScroll);
  }

  //----------------------------------------------------------
  // DISPOSE
  //----------------------------------------------------------

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  //----------------------------------------------------------
  // LOAD FIRST PAGE
  //----------------------------------------------------------

Future<void> _loadInitialProducts() async {
  setState(() {
    _isLoading = true;
    _loadError = null;
    _products.clear();

    _lastAppProductDocument = null;
    _lastProductDocument = null;

    _loadingAppProducts = true;
    _hasMore = true;
  });

  try {
    ///////////////////////////////////////////////////////////
    /// FIRST PAGE — APP PRODUCTS
    ///////////////////////////////////////////////////////////

    final appResult =
        await _service.getProductsPage(
      categoryId:
          _selectedCategory,
      loadAppProducts: true,
      startAfter: null,
      limit: _pageSize,
    );

    if (!mounted) return;

    setState(() {
      _products.addAll(
        appResult.products,
      );

      _lastAppProductDocument =
          appResult.lastDocument;

      /////////////////////////////////////////////////////////
      /// APP PRODUCTS STILL HAVE MORE
      /////////////////////////////////////////////////////////

      _loadingAppProducts =
          appResult.hasMore;

      _hasMore =
          appResult.hasMore;
    });

    ///////////////////////////////////////////////////////////
    /// APP PRODUCTS FINISHED
    ///
    /// Immediately start PRODUCTS.
    ///////////////////////////////////////////////////////////

    if (!appResult.hasMore) {
      final productResult =
          await _service.getProductsPage(
        categoryId:
            _selectedCategory,
        loadAppProducts: false,
        startAfter: null,
        limit: _pageSize,
      );

      if (!mounted) return;

      setState(() {
        _products.addAll(
          productResult.products,
        );

        _lastProductDocument =
            productResult.lastDocument;

        _loadingAppProducts =
            false;

        _hasMore =
            productResult.hasMore;
      });
    }
  } catch (e, stack) {
    _loadError = e.toString();
    debugPrint(
      "❌ Failed to load products: $e",
    );

    debugPrint(
      stack.toString(),
    );
  }

  if (!mounted) return;

  setState(() {
    _isLoading = false;
  });
}

  //----------------------------------------------------------
  // LOAD MORE
  //----------------------------------------------------------
Future<void> _loadMore() async {
  if (_isLoadingMore ||
      !_hasMore) {
    return;
  }

  setState(() {
    _isLoadingMore = true;
  });

  try {
    ///////////////////////////////////////////////////////////
    /// CURRENT COLLECTION
    ///////////////////////////////////////////////////////////

    final bool loadingApp =
        _loadingAppProducts;

    ///////////////////////////////////////////////////////////
    /// CURRENT CURSOR
    ///////////////////////////////////////////////////////////

    final DocumentSnapshot?
        currentCursor =
        loadingApp
            ? _lastAppProductDocument
            : _lastProductDocument;

    ///////////////////////////////////////////////////////////
    /// LOAD NEXT PAGE
    ///////////////////////////////////////////////////////////

    final result =
        await _service.getProductsPage(
      categoryId:
          _selectedCategory,
      loadAppProducts:
          loadingApp,
      startAfter:
          currentCursor,
      limit:
          _pageSize,
    );

    if (!mounted) return;

    ///////////////////////////////////////////////////////////
    /// ADD AVAILABLE PRODUCTS
    ///////////////////////////////////////////////////////////

    setState(() {
      _products.addAll(
        result.products,
      );

      /////////////////////////////////////////////////////////
      /// UPDATE CORRECT CURSOR
      /////////////////////////////////////////////////////////

      if (loadingApp) {
        _lastAppProductDocument =
            result.lastDocument;
      } else {
        _lastProductDocument =
            result.lastDocument;
      }
    });

    ///////////////////////////////////////////////////////////
    /// APP PRODUCTS
    ///////////////////////////////////////////////////////////

    if (loadingApp) {
      if (result.hasMore) {
        ///////////////////////////////////////////////////////
        /// APP PRODUCTS STILL HAVE MORE
        ///////////////////////////////////////////////////////

        setState(() {
          _loadingAppProducts = true;
          _hasMore = true;
        });
      } else {
        ///////////////////////////////////////////////////////
        /// APP PRODUCTS FINISHED
        ///
        /// Switch to normal products.
        ///////////////////////////////////////////////////////

        final productResult =
            await _service.getProductsPage(
          categoryId:
              _selectedCategory,
          loadAppProducts: false,
          startAfter: null,
          limit: _pageSize,
        );

        if (!mounted) return;

        setState(() {
          _products.addAll(
            productResult.products,
          );

          _lastProductDocument =
              productResult.lastDocument;

          _loadingAppProducts =
              false;

          _hasMore =
              productResult.hasMore;
        });
      }
    } else {
      /////////////////////////////////////////////////////////
      /// NORMAL PRODUCTS
      /////////////////////////////////////////////////////////

      setState(() {
        _loadingAppProducts = false;

        _hasMore =
            result.hasMore;
      });
    }
  } catch (e, stack) {
    debugPrint(
      "❌ Failed to load more products: $e",
    );

    debugPrint(
      stack.toString(),
    );
  } finally {
    if (!mounted) return;

    setState(() {
      _isLoadingMore = false;
    });
  }
}
  //----------------------------------------------------------
  // SCROLL LISTENER
  //----------------------------------------------------------

  void _onScroll() {
    if (!_scrollController.hasClients) return;

    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent -
            300) {
      _loadMore();
    }
  }

//----------------------------------------------------------
  //----------------------------------------------------------
  // BUILD
  //----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBFD),
      body: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                _buildHeader(context),
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: CategorySection(
                    onCategorySelected: (category) {
                      final nextCategory = category?.id;
                      if (_selectedCategory == nextCategory) return;

                      setState(() {
                        _selectedCategory = nextCategory;
                      });
                      _loadInitialProducts();
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: RefreshIndicator(
                    color: const Color(0xFFD81B78),
                    onRefresh: _loadInitialProducts,
                    child: _buildProductBody(context),
                  ),
                ),
              ],
            ),
          ),
          const PriceChangeCelebration(),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const StickyOrderPricingBar(),
          _buildBottomNavigation(context),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
      child: Row(
        children: [
          Material(
            color: Colors.white,
            shape: const CircleBorder(),
            elevation: 1,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => Navigator.maybePop(context),
              child: const SizedBox(
                width: 42,
                height: 42,
                child: Icon(
                  Icons.arrow_back_rounded,
                  color: Color(0xFF302630),
                  size: 21,
                ),
              ),
            ),
          ),
          const SizedBox(width: 13),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Explore collection',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Color(0xFF8B818A),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: .45,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'All Products',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Color(0xFF2B232B),
                    fontSize: 22,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.45,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFFFEAF3),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.diamond_outlined,
              color: Color(0xFFD81B78),
              size: 21,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductBody(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: SizedBox(
          width: 27,
          height: 27,
          child: CircularProgressIndicator(
            strokeWidth: 2.2,
            color: Color(0xFFD81B78),
          ),
        ),
      );
    }

    if (_products.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 28),
        children: [
          const SizedBox(height: 75),
          Container(
            width: 82,
            height: 82,
            decoration: const BoxDecoration(
              color: Color(0xFFFFEEF5),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.inventory_2_outlined,
              size: 38,
              color: Color(0xFFD81B78),
            ),
          ),
          const SizedBox(height: 18),
          Center(
            child: Text(
              _loadError == null ? 'No products found' : 'Unable to load products',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF302630),
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 7),
          Center(
            child: Text(
              _loadError == null
                  ? 'Try selecting another category.'
                  : 'Please try again. Pull down to refresh.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF8B818A),
                fontSize: 12,
              ),
            ),
          ),
          if (_loadError != null) ...[
            const SizedBox(height: 15),
            Center(
              child: OutlinedButton(
                onPressed: _loadInitialProducts,
                child: const Text('Try again'),
              ),
            ),
          ],
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 1000 ? 4 : width >= 680 ? 3 : 2;
        final horizontalPadding = width < 360 ? 12.0 : 17.0;
        final spacing = width < 360 ? 9.0 : 12.0;
        final cardHeight = columns == 2
            ? (width < 360 ? 350.0 : 365.0)
            : columns == 3
                ? 390.0
                : 410.0;

        return CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                5,
                horizontalPadding,
                22,
              ),
              sliver: SliverGrid(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    if (index >= _products.length) {
                      return const Center(
                        child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFFD81B78),
                          ),
                        ),
                      );
                    }

                    return PremiumProductCard(
                      product: _products[index],
                    );
                  },
                  childCount: _products.length + (_isLoadingMore ? 2 : 0),
                ),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: spacing,
                  mainAxisSpacing: spacing,
                  mainAxisExtent: cardHeight,
                ),
              ),
            ),
            if (!_hasMore && _products.isNotEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.only(bottom: 22),
                  child: Center(
                    child: Text(
                      'You are all caught up',
                      style: TextStyle(
                        color: Color(0xFF9A9098),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildBottomNavigation(BuildContext context) {
    const items = <_ProductsNavItem>[
      _ProductsNavItem('Home', Icons.home_outlined, Icons.home_rounded),
      _ProductsNavItem('Status', Icons.auto_stories_outlined, Icons.auto_stories_rounded),
      _ProductsNavItem('Products', Icons.grid_view_outlined, Icons.grid_view_rounded),
      _ProductsNavItem('Orders', Icons.chat_bubble_outline_rounded, Icons.chat_bubble_rounded),
      _ProductsNavItem('Cart', Icons.shopping_bag_outlined, Icons.shopping_bag_rounded),
      _ProductsNavItem('Profile', Icons.person_outline_rounded, Icons.person_rounded),
    ];

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(
          top: BorderSide(color: Color(0xFFF1E9EE), width: .7),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3A2632).withOpacity(.05),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(top: 5),
        child: SizedBox(
          height: 58,
          child: Row(
            children: List.generate(items.length, (index) {
              final item = items[index];
              final selected = index == 2;

              return Expanded(
                child: Semantics(
                  button: true,
                  selected: selected,
                  label: item.label,
                  child: InkWell(
                    onTap: selected
                        ? null
                        : () {
                            // MainNavigationScreen has five destinations:
                            // Home=0, Status=1, Orders=2, Cart=3, Profile=4.
                            final destination = switch (index) {
                              0 => 0,
                              1 => 1,
                              3 => 2,
                              4 => 3,
                              5 => 4,
                              _ => 0,
                            };

                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (_) => MainNavigationScreen(
                                  initialIndex: destination,
                                ),
                              ),
                            );
                          },
                    splashColor: const Color(0xFFD81B78).withOpacity(.08),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 2),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: 43,
                            height: 29,
                            decoration: BoxDecoration(
                              color: selected
                                  ? const Color(0xFFFFEAF3)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(17),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              selected ? item.selectedIcon : item.icon,
                              size: 19,
                              color: selected
                                  ? const Color(0xFFD81B78)
                                  : const Color(0xFF817780),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: selected
                                  ? const Color(0xFF352B34)
                                  : const Color(0xFF817780),
                              fontSize: 9.5,
                              height: 1,
                              fontWeight: selected
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _ProductsNavItem {
  final String label;
  final IconData icon;
  final IconData selectedIcon;

  const _ProductsNavItem(this.label, this.icon, this.selectedIcon);
}
