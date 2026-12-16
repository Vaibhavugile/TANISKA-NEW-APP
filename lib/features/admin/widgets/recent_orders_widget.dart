
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../orders/services/admin_order_service.dart';
import '../orders/screens/admin_order_chat_screen.dart';
import 'dashboard_card.dart';

class RecentOrdersWidget extends StatelessWidget {
  final VoidCallback? onViewAll;

  const RecentOrdersWidget({
    super.key,
    this.onViewAll,
  });

  static const Color primary = Color(0xffE91E63);
  static const Color heading = Color(0xff241B2F);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: AdminOrderService.instance.latestOrderChats(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Column(
            children: List.generate(
              3,
              (index) => const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: _LoadingOrderTile(),
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          return const _ErrorState();
        }

        final docs = snapshot.data?.docs ?? [];

        if (docs.isEmpty) {
          return const _EmptyOrdersState();
        }

        final recentOrders = docs.take(5).toList();

        return Column(
          children: [
            ...List.generate(recentOrders.length, (index) {
              return Padding(
                padding: EdgeInsets.only(
                  bottom: index == recentOrders.length - 1 ? 0 : 8,
                ),
                child: _RecentOrderTile(
                  order: recentOrders[index],
                ),
              );
            }),
          ],
        );
      },
    );
  }
}

class _RecentOrderTile extends StatelessWidget {
  final QueryDocumentSnapshot<Map<String, dynamic>> order;

  const _RecentOrderTile({
    required this.order,
  });

  static const Color primary = Color(0xffE91E63);
  static const Color heading = Color(0xff241B2F);

  @override
  Widget build(BuildContext context) {
    final data = order.data();

    final customerName =
        (data['customerName'] ?? 'Unknown Customer').toString();

    final orderId =
        (data['orderId'] ?? order.id).toString();

    final lastMessage =
        (data['lastMessage'] ?? '').toString();

    final lastMessageType =
        (data['lastMessageType'] ?? 'text').toString();

    final orderStatus =
        (data['orderStatus'] ?? 'Unknown').toString();

    final paymentStatus =
        (data['paymentStatus'] ?? 'Unknown').toString();

    final unreadAdmin = _toInt(data['unreadAdmin']);

    final lastMessageTime = _getTimestamp(
      data['lastMessageTime'],
    );

    void openChat() {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => AdminOrderChatScreen(
            orderId: orderId,
          ),
        ),
      );
    }

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: openChat,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 11,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: const Color(0xffF0E9EE),
              width: 0.8,
            ),
            boxShadow: [
              BoxShadow(
                color: heading.withOpacity(0.025),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  // CUSTOMER AVATAR
                  Container(
                    width: 37,
                    height: 37,
                    decoration: BoxDecoration(
                      color: const Color(0xffFCEAF1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.person_outline_rounded,
                      size: 20,
                      color: primary,
                    ),
                  ),

                  const SizedBox(width: 10),

                  // CUSTOMER DETAILS
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                customerName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: heading,
                                ),
                              ),
                            ),

                            if (unreadAdmin > 0)
                              Container(
                                constraints: const BoxConstraints(
                                  minWidth: 18,
                                  minHeight: 18,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                ),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: primary,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  unreadAdmin > 99
                                      ? '99+'
                                      : '$unreadAdmin',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                          ],
                        ),

                        const SizedBox(height: 3),

                        Text(
                          '#$orderId',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.grey.shade500,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(width: 8),

                  // TIME
                  if (lastMessageTime != null)
                    Text(
                      _formatTime(lastMessageTime),
                      style: TextStyle(
                        color: Colors.grey.shade500,
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),

              const Padding(
                padding: EdgeInsets.symmetric(vertical: 9),
                child: Divider(
                  height: 1,
                  thickness: 0.7,
                  color: Color(0xffF2EDF0),
                ),
              ),

              // MESSAGE PREVIEW
              Row(
                children: [
                  Icon(
                    _messageIcon(lastMessageType),
                    size: 13,
                    color: primary,
                  ),

                  const SizedBox(width: 6),

                  Expanded(
                    child: Text(
                      _messagePreview(
                        lastMessage,
                        lastMessageType,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.grey.shade700,
                        fontSize: 10,
                        fontWeight: unreadAdmin > 0
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),

                  const SizedBox(width: 7),

                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 11,
                    color: Color(0xffB7A8B1),
                  ),
                ],
              ),

              const SizedBox(height: 9),

              // STATUS INDICATORS
              Row(
                children: [
                  _statusChip(
                    orderStatus,
                    isPayment: false,
                  ),

                  const SizedBox(width: 6),

                  _statusChip(
                    paymentStatus,
                    isPayment: true,
                  ),

                  const Spacer(),

                  Text(
                    'OPEN CHAT',
                    style: TextStyle(
                      color: primary.withOpacity(0.85),
                      fontSize: 8,
                      letterSpacing: 0.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// STATUS CHIP

Widget _statusChip(
  String value, {
  required bool isPayment,
}) {
  final status = value.trim().toLowerCase();

  Color background;
  Color foreground;

  if (isPayment) {
    if (status.contains('paid') ||
        status.contains('verified') ||
        status.contains('complete')) {
      background = const Color(0xffE8F5E9);
      foreground = const Color(0xff2E7D32);
    } else {
      background = const Color(0xfffff3e0);
      foreground = const Color(0xffEF6C00);
    }
  } else {
    if (status.contains('cancel')) {
      background = const Color(0xffffebee);
      foreground = const Color(0xffC62828);
    } else if (status.contains('deliver')) {
      background = const Color(0xffE8F5E9);
      foreground = const Color(0xff2E7D32);
    } else if (status.contains('ship')) {
      background = const Color(0xffE3F2FD);
      foreground = const Color(0xff1565C0);
    } else if (status.contains('pack')) {
      background = const Color(0xffF3E5F5);
      foreground = const Color(0xff7B1FA2);
    } else {
      background = const Color(0xfffff3e0);
      foreground = const Color(0xffEF6C00);
    }
  }

  return Flexible(
    child: Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 7,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        value.isEmpty ? 'Unknown' : value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: foreground,
          fontSize: 8,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
  );
}

// MESSAGE ICON

IconData _messageIcon(String type) {
  switch (type) {
    case 'image':
      return Icons.image_outlined;
    case 'order':
      return Icons.shopping_bag_outlined;
    case 'payment':
      return Icons.payments_outlined;
    case 'tracking':
      return Icons.local_shipping_outlined;
    case 'invoice':
      return Icons.receipt_long_outlined;
    case 'status':
      return Icons.sync_alt;
    default:
      return Icons.chat_bubble_outline;
  }
}

// MESSAGE PREVIEW

String _messagePreview(String message, String type) {
  if (message.trim().isNotEmpty) {
    return message.trim();
  }

  switch (type) {
    case 'image':
      return 'Image';
    case 'order':
      return 'Order update';
    case 'payment':
      return 'Payment update';
    case 'tracking':
      return 'Tracking update';
    case 'invoice':
      return 'Invoice';
    case 'status':
      return 'Order status update';
    default:
      return 'No messages yet';
  }
}

// TIMESTAMP

Timestamp? _getTimestamp(dynamic value) {
  if (value is Timestamp) return value;
  return null;
}

// INTEGER

int _toInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();

  return int.tryParse(value?.toString() ?? '') ?? 0;
}

// TIME FORMAT

String _formatTime(Timestamp timestamp) {
  final date = timestamp.toDate();
  final now = DateTime.now();

  final sameDay =
      date.year == now.year &&
      date.month == now.month &&
      date.day == now.day;

  if (sameDay) {
    final hour = date.hour == 0
        ? 12
        : date.hour > 12
            ? date.hour - 12
            : date.hour;

    final minute = date.minute.toString().padLeft(2, '0');
    final suffix = date.hour >= 12 ? 'PM' : 'AM';

    return '$hour:$minute $suffix';
  }

  final yesterday = DateTime(
    now.year,
    now.month,
    now.day - 1,
  );

  final isYesterday =
      date.year == yesterday.year &&
      date.month == yesterday.month &&
      date.day == yesterday.day;

  if (isYesterday) return 'Yesterday';

  return '${date.day}/${date.month}/${date.year}';
}

// LOADING STATE

class _LoadingOrderTile extends StatelessWidget {
  const _LoadingOrderTile();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 91,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: const Color(0xffF0E9EE),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 37,
            height: 37,
            decoration: BoxDecoration(
              color: const Color(0xffF4F1F3),
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 10,
                  width: 110,
                  decoration: BoxDecoration(
                    color: const Color(0xffF0EDF0),
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  height: 8,
                  width: 75,
                  decoration: BoxDecoration(
                    color: const Color(0xffF0EDF0),
                    borderRadius: BorderRadius.circular(5),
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

// EMPTY STATE

class _EmptyOrdersState extends StatelessWidget {
  const _EmptyOrdersState();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 23),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: const Color(0xffF0E9EE),
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xffFCEAF1),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.shopping_bag_outlined,
              color: Color(0xffE91E63),
              size: 21,
            ),
          ),
          const SizedBox(height: 9),
          const Text(
            'No recent orders',
            style: TextStyle(
              color: Color(0xff241B2F),
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'New orders will appear here.',
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}

// ERROR STATE

class _ErrorState extends StatelessWidget {
  const _ErrorState();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: const Color(0xffF0E9EE),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: Color(0xffE91E63),
            size: 21,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Unable to load recent orders.',
              style: TextStyle(
                color: Colors.grey.shade700,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
