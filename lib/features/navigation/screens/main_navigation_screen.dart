import 'package:flutter/material.dart';

import '../../home/home_screen.dart';
import '../../cart/screens/cart_screen.dart';
import '../../order_chat/screens/order_chat_list_screen.dart';
import '../../profile/screens/profile_screen.dart';
import '../../status/screens/status_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  final int initialIndex;

  const MainNavigationScreen({
    super.key,
    this.initialIndex = 0,
  });

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  late int _currentIndex;

  static const Color _accent = Color(0xFFD81B78);
  static const Color _ink = Color(0xFF352B34);
  static const Color _muted = Color(0xFF817780);

  late final List<Widget> _screens = [
    const HomeScreen(),
    const StatusScreen(),
    OrderChatListScreen(),
    const CartScreen(),
    const ProfileScreen(),
  ];

  static const List<_NavItem> _items = [
    _NavItem(
      label: 'Home',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
    ),
    _NavItem(
      label: 'Status',
      icon: Icons.auto_stories_outlined,
      selectedIcon: Icons.auto_stories_rounded,
    ),
    _NavItem(
      label: 'Orders',
      icon: Icons.chat_bubble_outline_rounded,
      selectedIcon: Icons.chat_bubble_rounded,
    ),
    _NavItem(
      label: 'Cart',
      icon: Icons.shopping_bag_outlined,
      selectedIcon: Icons.shopping_bag_rounded,
    ),
    _NavItem(
      label: 'Profile',
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, _screens.length - 1).toInt();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBFD),
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: _buildBottomNavigation(context),
    );
  }

  Widget _buildBottomNavigation(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(
          top: BorderSide(color: Color(0xFFF1E9EE), width: .7),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3A2632).withOpacity(.055),
            blurRadius: 18,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(top: 5),
        child: SizedBox(
          height: 59,
          child: Row(
            children: List.generate(_items.length, (index) {
              final item = _items[index];
              final selected = index == _currentIndex;

              return Expanded(
                child: Semantics(
                  button: true,
                  selected: selected,
                  label: item.label,
                  child: InkWell(
                    onTap: () {
                      if (_currentIndex == index) return;
                      setState(() => _currentIndex = index);
                    },
                    splashColor: _accent.withOpacity(.08),
                    highlightColor: Colors.transparent,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOutCubic,
                            width: 49,
                            height: 30,
                            decoration: BoxDecoration(
                              color: selected ? const Color(0xFFFFEAF3) : Colors.transparent,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            alignment: Alignment.center,
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 160),
                              child: Icon(
                                selected ? item.selectedIcon : item.icon,
                                key: ValueKey('$index-$selected'),
                                size: 21,
                                color: selected ? _accent : _muted,
                              ),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: selected ? _ink : _muted,
                              fontSize: 10.5,
                              height: 1,
                              fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                              letterSpacing: .05,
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

class _NavItem {
  final String label;
  final IconData icon;
  final IconData selectedIcon;

  const _NavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });
}
