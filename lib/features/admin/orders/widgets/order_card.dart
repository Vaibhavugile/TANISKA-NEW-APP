import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class OrderCard extends StatelessWidget {
  final QueryDocumentSnapshot<Map<String, dynamic>> order;
  final VoidCallback? onTap;

  const OrderCard({
    super.key,
    required this.order,
    this.onTap,
  });

  static const Color _primary = Color(0xffE91E63);
  static const Color _primaryDark = Color(0xffC2185B);
  static const Color _ink = Color(0xff30232B);
  static const Color _muted = Color(0xff927D87);
  static const Color _line = Color(0xffF0E7EC);
  static const Color _surface = Color(0xffFFFBFD);

  @override
  Widget build(BuildContext context) {
    final data = order.data();

    final customerName = _string(data['customerName'], 'Unknown Customer');
    final customerPhone = _string(data['customerPhone']);
    final orderId = _string(data['orderId'], order.id);
    final lastMessage = _string(data['lastMessage']);
    final lastMessageType = _string(data['lastMessageType'], 'text');
    final lastSenderType = _string(data['lastSenderType']).toLowerCase();
    final lastSenderName = _string(data['lastSenderName']);
    final orderStatus = _string(data['orderStatus'], 'Unknown');
    final paymentStatus = _string(data['paymentStatus'], 'Unknown');
    final orderSource = _string(data['orderSource']);
    final unreadAdmin = _toInt(data['unreadAdmin']);
    final lastMessageTime = _timestamp(data['lastMessageTime']);

    final senderLabel = _senderLabel(
      senderType: lastSenderType,
      customerName: customerName,
      senderName: lastSenderName,
    );
    final messagePreview = _messagePreview(lastMessage, lastMessageType);

    return Semantics(
      button: onTap != null,
      label: 'Order $orderId for $customerName',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(23),
          splashColor: _primary.withOpacity(.06),
          highlightColor: _primary.withOpacity(.025),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(23),
              border: Border.all(
                color: unreadAdmin > 0
                    ? _primary.withOpacity(.25)
                    : _line,
                width: unreadAdmin > 0 ? 1.2 : 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xff3B2030)
                      .withOpacity(unreadAdmin > 0 ? .075 : .035),
                  blurRadius: unreadAdmin > 0 ? 22 : 16,
                  offset: const Offset(0, 7),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(
                  customerName: customerName,
                  customerPhone: customerPhone,
                  orderId: orderId,
                  unreadAdmin: unreadAdmin,
                  lastMessageTime: lastMessageTime,
                ),
                const SizedBox(height: 15),
                _buildLastMessage(
                  senderLabel: senderLabel,
                  preview: messagePreview,
                  messageType: lastMessageType,
                  unread: unreadAdmin > 0,
                  time: lastMessageTime,
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _StatusChip(
                        label: orderStatus,
                        type: _StatusType.order,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _StatusChip(
                        label: paymentStatus,
                        type: _StatusType.payment,
                      ),
                    ),
                    if (orderSource.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      _SourceChip(source: orderSource),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader({
    required String customerName,
    required String customerPhone,
    required String orderId,
    required int unreadAdmin,
    required Timestamp? lastMessageTime,
  }) {
    final initials = _initials(customerName);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 53,
          height: 53,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            gradient: const LinearGradient(
              colors: [Color(0xffF9B9D1), _primary],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: _primary.withOpacity(.18),
                blurRadius: 13,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: Text(
            initials,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w900,
              letterSpacing: .4,
            ),
          ),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      customerName.isEmpty ? 'Unknown Customer' : customerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 15,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.2,
                      ),
                    ),
                  ),
                  if (unreadAdmin > 0) ...[
                    const SizedBox(width: 7),
                    _UnreadBadge(count: unreadAdmin),
                  ],
                ],
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      orderId,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: .25,
                      ),
                    ),
                  ),
                  if (customerPhone.isNotEmpty) ...[
                    Container(
                      width: 3,
                      height: 3,
                      margin: const EdgeInsets.symmetric(horizontal: 7),
                      decoration: const BoxDecoration(
                        color: Color(0xffC9B8C0),
                        shape: BoxShape.circle,
                      ),
                    ),
                    Flexible(
                      child: Text(
                        customerPhone,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _muted,
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: const Color(0xffFFF3F7),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(
            Icons.arrow_forward_ios_rounded,
            size: 13,
            color: _primaryDark,
          ),
        ),
      ],
    );
  }

  Widget _buildLastMessage({
    required String senderLabel,
    required String preview,
    required String messageType,
    required bool unread,
    required Timestamp? time,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
      decoration: BoxDecoration(
        color: unread ? const Color(0xffFFF7FA) : _surface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: unread
              ? _primary.withOpacity(.14)
              : const Color(0xffF3EAF0),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 35,
            height: 35,
            decoration: BoxDecoration(
              color: const Color(0xffFCE8F0),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              _messageTypeIcon(messageType),
              size: 17,
              color: _primaryDark,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        senderLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: unread ? _primaryDark : const Color(0xff987D89),
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          letterSpacing: .35,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      width: 3,
                      height: 3,
                      decoration: const BoxDecoration(
                        color: Color(0xffC8B5BF),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _messageTypeTitle(messageType),
                      style: const TextStyle(
                        color: Color(0xffB29AA5),
                        fontSize: 8,
                        fontWeight: FontWeight.w800,
                        letterSpacing: .35,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  preview,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _ink.withOpacity(.82),
                    fontSize: 11.5,
                    fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          if (time != null) ...[
            const SizedBox(width: 8),
            Text(
              _formatTime(time),
              style: const TextStyle(
                color: _muted,
                fontSize: 9,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _senderLabel({
    required String senderType,
    required String customerName,
    required String senderName,
  }) {
    if (senderName.isNotEmpty) return senderName;
    if (senderType == 'admin') return 'You';
    if (senderType == 'customer') return customerName;
    return 'LATEST MESSAGE';
  }

  String _messagePreview(String message, String type) {
    if (message.trim().isNotEmpty) return message.trim();

    switch (type.toLowerCase()) {
      case 'image':
        return 'Shared an image';
      case 'order':
        return 'Order update';
      case 'payment':
        return 'Payment update';
      case 'tracking':
        return 'Tracking update';
      case 'invoice':
        return 'Invoice shared';
      case 'status':
        return 'Order status updated';
      default:
        return 'No messages yet';
    }
  }

  String _messageTypeTitle(String type) {
    switch (type.toLowerCase()) {
      case 'image':
        return 'PHOTO';
      case 'order':
        return 'ORDER';
      case 'payment':
        return 'PAYMENT';
      case 'tracking':
        return 'TRACKING';
      case 'invoice':
        return 'INVOICE';
      case 'status':
        return 'STATUS';
      default:
        return 'MESSAGE';
    }
  }

  IconData _messageTypeIcon(String type) {
    switch (type.toLowerCase()) {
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
        return Icons.sync_alt_rounded;
      default:
        return Icons.chat_bubble_outline_rounded;
    }
  }

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();

    if (parts.isEmpty) return 'C';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
        .toUpperCase();
  }

  String _string(dynamic value, [String fallback = '']) {
    final result = (value ?? fallback).toString().trim();
    return result.isEmpty ? fallback : result;
  }

  Timestamp? _timestamp(dynamic value) {
    if (value is Timestamp) return value;
    if (value is DateTime) return Timestamp.fromDate(value);
    return null;
  }

  int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  String _formatTime(Timestamp timestamp) {
    final date = timestamp.toDate();
    final now = DateTime.now();

    final sameDay = date.year == now.year &&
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

    final yesterday = DateTime(now.year, now.month, now.day - 1);
    if (date.year == yesterday.year &&
        date.month == yesterday.month &&
        date.day == yesterday.day) {
      return 'Yesterday';
    }

    return '${date.day}/${date.month}/${date.year}';
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final _StatusType type;

  const _StatusChip({
    required this.label,
    required this.type,
  });

  @override
  Widget build(BuildContext context) {
    final normalized = label.trim().toLowerCase();

    late final Color background;
    late final Color foreground;
    late final IconData icon;

    if (type == _StatusType.payment) {
      if (normalized.contains('paid') ||
          normalized.contains('verified') ||
          normalized.contains('complete') ||
          normalized.contains('success')) {
        background = const Color(0xffEAF7EF);
        foreground = const Color(0xff27834D);
        icon = Icons.check_circle_outline_rounded;
      } else if (normalized.contains('fail') ||
          normalized.contains('reject') ||
          normalized.contains('cancel')) {
        background = const Color(0xffFFF0F0);
        foreground = const Color(0xffC44242);
        icon = Icons.error_outline_rounded;
      } else {
        background = const Color(0xffFFF5E8);
        foreground = const Color(0xffB87320);
        icon = Icons.schedule_rounded;
      }
    } else if (normalized.contains('cancel')) {
      background = const Color(0xffFFF0F0);
      foreground = const Color(0xffC44242);
      icon = Icons.cancel_outlined;
    } else if (normalized.contains('deliver') ||
        normalized.contains('complete')) {
      background = const Color(0xffEAF7EF);
      foreground = const Color(0xff27834D);
      icon = Icons.check_circle_outline_rounded;
    } else if (normalized.contains('ship')) {
      background = const Color(0xffEDF5FF);
      foreground = const Color(0xff3676B9);
      icon = Icons.local_shipping_outlined;
    } else if (normalized.contains('pack')) {
      background = const Color(0xffF5EEFA);
      foreground = const Color(0xff8051A5);
      icon = Icons.inventory_2_outlined;
    } else {
      background = const Color(0xffFFF5E8);
      foreground = const Color(0xffB87320);
      icon = Icons.pending_actions_rounded;
    }

    return Container(
      constraints: const BoxConstraints(minHeight: 30),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: foreground),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label.isEmpty ? 'Unknown' : label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: foreground,
                fontSize: 9,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SourceChip extends StatelessWidget {
  final String source;

  const _SourceChip({required this.source});

  @override
  Widget build(BuildContext context) {
    final normalized = source.toLowerCase();
    final isWeb = normalized.contains('web') ||
        normalized.contains('website') ||
        normalized.contains('desktop');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xffF5F1F4),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isWeb ? Icons.language_rounded : Icons.phone_iphone_rounded,
            size: 11,
            color: const Color(0xff826C77),
          ),
          const SizedBox(width: 4),
          Text(
            source.toUpperCase() == 'APP' ? 'APP' : source.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xff826C77),
              fontSize: 8,
              fontWeight: FontWeight.w900,
              letterSpacing: .35,
            ),
          ),
        ],
      ),
    );
  }
}

class _UnreadBadge extends StatelessWidget {
  final int count;

  const _UnreadBadge({required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 22),
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xffE91E63), Color(0xffC2185B)],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xffE91E63).withOpacity(.2),
            blurRadius: 9,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Text(
        count > 99 ? '99+' : '$count',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 9,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

enum _StatusType {
  order,
  payment,
}
