
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../splash/widgets/luxury_background.dart';
import '../../../services/admin_service.dart';

import '../widgets/admin_header.dart';
import '../widgets/dashboard_summary.dart';
import '../widgets/quick_actions_grid.dart';
import '../widgets/recent_orders_widget.dart';

import '../payments/screens/admin_payment_methods_screen.dart';
import '../orders/screens/order_list_screen.dart';
import '../../auth/screens/login_screen.dart';

// Admin management screens - same folder as this dashboard file.
import 'future_customers_screen.dart';
import 'admin_preorder_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  bool _loading = true;

  static const Color primary = Color(0xffE91E63);
  static const Color heading = Color(0xff241B2F);

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      await AdminService.instance.refresh();
      await AdminService.instance.updateLastSeen();

      if (!mounted) return;

      setState(() => _loading = false);
    } catch (e) {
      if (!mounted) return;

      setState(() => _loading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Dashboard loading failed: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _refresh() async {
    await AdminService.instance.refresh();
    await AdminService.instance.updateLastSeen();

    if (mounted) {
      setState(() {});
    }
  }

  void _openOrders() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const OrderListScreen(),
      ),
    );
  }

  void _openPaymentMethods() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const AdminPaymentMethodsScreen(),
      ),
    );
  }

  void _openFutureCustomers() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const FutureCustomersScreen(),
      ),
    );
  }

  void _openPreorderProducts() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const AdminPreorderScreen(),
      ),
    );
  }

  Future<void> _logout() async {
    try {
      await FirebaseAuth.instance.signOut();
      await AdminService.instance.refresh();

      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const LoginScreen(),
        ),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.red.shade600,
          content: Text('Logout failed: $e'),
        ),
      );
    }
  }

  Widget _sectionTitle(String title, {Widget? action}) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: heading,
              letterSpacing: -0.3,
            ),
          ),
        ),
        if (action != null) action,
      ],
    );
  }

  // PREMIUM FUTURE CUSTOMERS ACTION
  Widget _futureCustomersAction() {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: _openFutureCustomers,
        borderRadius: BorderRadius.circular(17),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 13,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            border: Border.all(
              color: primary.withOpacity(0.12),
            ),
            boxShadow: [
              BoxShadow(
                color: heading.withOpacity(0.035),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                height: 43,
                width: 43,
                decoration: BoxDecoration(
                  color: primary.withOpacity(0.09),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.people_alt_rounded,
                  color: primary,
                  size: 22,
                ),
              ),

              const SizedBox(width: 12),

              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Future Customers',
                      style: TextStyle(
                        color: heading,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Manage leads, interests and follow-ups',
                      style: TextStyle(
                        color: Colors.black54,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),

              Container(
                height: 32,
                width: 32,
                decoration: BoxDecoration(
                  color: const Color(0xffFCE4EC),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.arrow_forward_rounded,
                  color: primary,
                  size: 17,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // PREMIUM PRE-ORDER PRODUCTS ACTION
  Widget _preorderProductsAction() {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: _openPreorderProducts,
        borderRadius: BorderRadius.circular(17),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 13,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            border: Border.all(
              color: const Color(0xff8E6AD8).withOpacity(0.15),
            ),
            boxShadow: [
              BoxShadow(
                color: heading.withOpacity(0.035),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                height: 43,
                width: 43,
                decoration: BoxDecoration(
                  color: const Color(0xffF0EAFE),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.inventory_2_rounded,
                  color: Color(0xff8060C8),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pre-order Products',
                      style: TextStyle(
                        color: heading,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Collections, bulk uploads and box quantities',
                      style: TextStyle(
                        color: Colors.black54,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                height: 32,
                width: 32,
                decoration: BoxDecoration(
                  color: const Color(0xffF0EAFE),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.arrow_forward_rounded,
                  color: Color(0xff8060C8),
                  size: 17,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(
            color: primary,
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LuxuryBackground(
        child: SafeArea(
          child: RefreshIndicator(
            color: primary,
            onRefresh: _refresh,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [

                // COMPACT HEADER
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      14, 10, 14, 0,
                    ),
                    child: AdminHeader(
                      onNotificationTap: () {},
                      onProfileTap: () {},
                    ),
                  ),
                ),

                const SliverToBoxAdapter(
                  child: SizedBox(height: 12),
                ),

                // DASHBOARD SUMMARY
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: 14,
                    ),
                    child: DashboardSummary(),
                  ),
                ),

                const SliverToBoxAdapter(
                  child: SizedBox(height: 16),
                ),

                // QUICK ACTIONS
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                    ),
                    child: QuickActionsGrid(
                      onOrdersTap: _openOrders,
                      onPaymentsTap: _openPaymentMethods,
                    ),
                  ),
                ),

                const SliverToBoxAdapter(
                  child: SizedBox(height: 12),
                ),

                // ADMIN MANAGEMENT SHORTCUTS
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Column(
                      children: [
                        _futureCustomersAction(),
                        const SizedBox(height: 10),
                        _preorderProductsAction(),
                      ],
                    ),
                  ),
                ),

                const SliverToBoxAdapter(
                  child: SizedBox(height: 18),
                ),

                // RECENT ORDERS TITLE
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                    ),
                    child: _sectionTitle(
                      'Recent Orders',
                      action: TextButton(
                        onPressed: _openOrders,
                        style: TextButton.styleFrom(
                          foregroundColor: primary,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text(
                          'View All',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // RECENT ORDERS
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      14, 8, 14, 0,
                    ),
                    child: RecentOrdersWidget(
                      onViewAll: _openOrders,
                    ),
                  ),
                ),

                const SliverToBoxAdapter(
                  child: SizedBox(height: 75),
                ),
              ],
            ),
          ),
        ),
      ),

      // LOGOUT
      floatingActionButton: FloatingActionButton.small(
        heroTag: 'admin_logout',
        backgroundColor: primary,
        foregroundColor: Colors.white,
        elevation: 3,
        tooltip: 'Logout',
        onPressed: _logout,
        child: const Icon(
          Icons.logout_rounded,
          size: 19,
        ),
      ),
    );
  }
}
