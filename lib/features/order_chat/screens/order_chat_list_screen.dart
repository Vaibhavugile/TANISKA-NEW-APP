import 'package:flutter/material.dart';

import 'package:tanishka/features/splash/widgets/luxury_background.dart';
import '../../../models/order_chat_model.dart';
import '../../../services/order_chat_service.dart';
import 'order_chat_screen.dart';

class OrderChatListScreen extends StatefulWidget {
  const OrderChatListScreen({super.key});

  @override
  State<OrderChatListScreen> createState() => _OrderChatListScreenState();
}

class _OrderChatListScreenState extends State<OrderChatListScreen> {
  static const Color _pink = Color(0xffE91E63);
  static const Color _ink = Color(0xff44212E);
  static const Color _muted = Color(0xff947D87);

  Future<void> _refresh() async {
    // The StreamBuilder is live; this refresh gives the user
    // the familiar pull-to-refresh interaction without changing data.
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LuxuryBackground(
        child: SafeArea(
          child: Column(
            children: [
              _buildHeader(),
              Expanded(
                child: StreamBuilder<List<OrderChatModel>>(
                  stream: OrderChatService.instance.chatsStream(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting &&
                        !snapshot.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(color: _pink),
                      );
                    }

                    if (snapshot.hasError) {
                      return _buildErrorState();
                    }

                    final chats = snapshot.data ?? <OrderChatModel>[];
                    if (chats.isEmpty) return _buildEmptyState();

                    return RefreshIndicator(
                      color: _pink,
                      backgroundColor: Colors.white,
                      onRefresh: _refresh,
                      child: ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 34),
                        itemCount: chats.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: 13),
                        itemBuilder: (context, index) =>
                            _ChatTile(chat: chats[index]),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xffFCE5EE), Color(0xffF5C1D5)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withOpacity(.8)),
              boxShadow: [
                BoxShadow(
                  color: _pink.withOpacity(.12),
                  blurRadius: 18,
                  offset: const Offset(0, 7),
                ),
              ],
            ),
            child: const Icon(
              Icons.shopping_bag_rounded,
              color: Color(0xffA52D5B),
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'My Orders',
                  style: TextStyle(
                    color: _ink,
                    fontSize: 25,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.6,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Track your orders and chat with our team',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(.88),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: const Color(0xffF2E5EA)),
            ),
            child: const Icon(
              Icons.support_agent_rounded,
              color: _pink,
              size: 22,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return RefreshIndicator(
      color: _pink,
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height * .48,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 34),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [Color(0xffFFF0F5), Color(0xffF8D9E5)],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: _pink.withOpacity(.10),
                            blurRadius: 28,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.shopping_bag_outlined,
                        size: 48,
                        color: _pink,
                      ),
                    ),
                    const SizedBox(height: 25),
                    const Text(
                      'Your order journey starts here',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _ink,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 9),
                    const Text(
                      'When you place an order, its updates and conversations with our team will appear here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _muted,
                        height: 1.55,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded,
                size: 44, color: _pink.withOpacity(.8)),
            const SizedBox(height: 14),
            const Text(
              'Unable to load your orders',
              style: TextStyle(
                color: _ink,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 7),
            const Text(
              'Please check your connection and try again.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _muted, fontSize: 13),
            ),
            const SizedBox(height: 18),
            TextButton.icon(
              onPressed: () => setState(() {}),
              icon: const Icon(Icons.refresh_rounded, color: _pink),
              label: const Text(
                'Try again',
                style: TextStyle(color: _pink, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatTile extends StatelessWidget {
  final OrderChatModel chat;

  const _ChatTile({required this.chat});

  static const Color _pink = Color(0xffE91E63);
  static const Color _ink = Color(0xff44212E);
  static const Color _muted = Color(0xff927B85);

  Color get _statusColor {
    switch (chat.orderStatus.toLowerCase().trim()) {
      case 'confirmed':
        return const Color(0xff2878C8);
      case 'packed':
        return const Color(0xffD98219);
      case 'shipped':
        return const Color(0xff7357C8);
      case 'delivered':
        return const Color(0xff25845A);
      case 'cancelled':
        return const Color(0xffD94B58);
      default:
        return const Color(0xff63816F);
    }
  }

  Color get _paymentColor {
    switch (chat.paymentStatus.toLowerCase().trim()) {
      case 'paid':
      case 'completed':
      case 'success':
        return const Color(0xff25845A);
      case 'failed':
      case 'cancelled':
        return const Color(0xffD94B58);
      default:
        return const Color(0xffD98219);
    }
  }

  String get _initials {
    final value = chat.orderId.trim();
    if (value.isEmpty) return 'OR';
    final cleaned = value.replaceAll(RegExp(r'[^a-zA-Z0-9 ]'), ' ').trim();
    if (cleaned.isEmpty) return 'OR';
    final parts = cleaned.split(RegExp(r'\s+'));
    if (parts.length > 1) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return cleaned.substring(0, cleaned.length >= 2 ? 2 : 1).toUpperCase();
  }

  String get _dateLabel {
    final timestamp = chat.lastMessageTime;
    if (timestamp == null) return 'No recent activity';
    final date = timestamp.toDate();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final messageDay = DateTime(date.year, date.month, date.day);
    if (messageDay == today) {
      final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
      final minute = date.minute.toString().padLeft(2, '0');
      return '$hour:$minute ${date.hour >= 12 ? 'PM' : 'AM'}';
    }
    if (messageDay == today.subtract(const Duration(days: 1))) {
      return 'Yesterday';
    }
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final unread = chat.unreadCustomer;
    final hasUnread = unread > 0;
    final message = chat.lastMessage.trim().isEmpty
        ? 'No messages yet'
        : chat.lastMessage.trim();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(23),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => OrderChatScreen(chat: chat),
            ),
          );
        },
        child: Ink(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(.96),
            borderRadius: BorderRadius.circular(23),
            border: Border.all(
              color: hasUnread
                  ? _pink.withOpacity(.28)
                  : const Color(0xffF0E6EA),
              width: hasUnread ? 1.2 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xff583044).withOpacity(.055),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 49,
                      height: 49,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xffF9D8E5), Color(0xffEFA8C4)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Center(
                        child: Text(
                          _initials,
                          style: const TextStyle(
                            color: Color(0xff8F3158),
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: .4,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            chat.orderId,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _ink,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -.2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Order conversation',
                            style: TextStyle(
                              color: _muted.withOpacity(.95),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (hasUnread) ...[
                      Container(
                        constraints: const BoxConstraints(minWidth: 24),
                        height: 24,
                        padding: const EdgeInsets.symmetric(horizontal: 7),
                        decoration: const BoxDecoration(
                          color: _pink,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          unread > 99 ? '99+' : '$unread',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                    ],
                    Icon(Icons.chevron_right_rounded,
                        color: Colors.grey.shade400, size: 23),
                  ],
                ),
                const SizedBox(height: 15),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  decoration: BoxDecoration(
                    color: const Color(0xffFCF7F9),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: const Color(0xffF5EAF0)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 31,
                        height: 31,
                        decoration: BoxDecoration(
                          color: _pink.withOpacity(.09),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.chat_bubble_outline_rounded,
                          color: _pink,
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          message,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: message == 'No messages yet'
                                ? _muted
                                : const Color(0xff5F4A53),
                            fontSize: 12.5,
                            height: 1.35,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _dateLabel,
                        style: const TextStyle(
                          color: _muted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 13),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    _StatusPill(
                      icon: Icons.local_shipping_outlined,
                      label: chat.orderStatus.isEmpty
                          ? 'Order pending'
                          : chat.orderStatus,
                      color: _statusColor,
                    ),
                    _StatusPill(
                      icon: Icons.credit_card_rounded,
                      label: chat.paymentStatus.isEmpty
                          ? 'Payment pending'
                          : chat.paymentStatus,
                      color: _paymentColor,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _StatusPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withOpacity(.085),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: color.withOpacity(.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
