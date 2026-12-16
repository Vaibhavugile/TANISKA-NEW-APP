
import 'package:flutter/material.dart';

import 'permission_gate.dart';
import '../screens/admin_staff_screen.dart';
import '../screens/verification_approval_screen.dart';

class QuickActionsGrid extends StatelessWidget {
  final VoidCallback onOrdersTap;
  final VoidCallback onPaymentsTap;

  const QuickActionsGrid({
    super.key,
    required this.onOrdersTap,
    required this.onPaymentsTap,
  });

  static const Color pink = Color(0xffE91E63);
  static const Color heading = Color(0xff241B2F);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 10),
          child: Text(
            'Quick Actions',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: heading,
            ),
          ),
        ),

        PermissionGate(
          allow: (admin) => admin.canViewOrders,
          child: _ActionRow(
            icon: Icons.shopping_bag_outlined,
            title: 'Orders',
            subtitle: 'Manage customer orders',
            color: pink,
            badge: 12,
            onTap: onOrdersTap,
          ),
        ),

        PermissionGate(
          allow: (admin) => admin.canVerifyPayments,
          child: _ActionRow(
            icon: Icons.payments_outlined,
            title: 'Scanners',
            subtitle: 'Manage payment scanners',
            color: const Color(0xff329C70),
            badge: 5,
            onTap: onPaymentsTap,
          ),
        ),

        PermissionGate(
          allow: (admin) => admin.canManageAdmins,
          child: _ActionRow(
            icon: Icons.verified_user_outlined,
            title: 'Verifications',
            subtitle: 'Verify businesses',
            color: const Color(0xff5365BD),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      const VerificationApprovalScreen(),
                ),
              );
            },
          ),
        ),

        PermissionGate(
          allow: (admin) => admin.canManageAdmins,
          child: _ActionRow(
            icon: Icons.people_alt_outlined,
            title: 'Staff',
            subtitle: 'Manage administrators',
            color: const Color(0xffD64D8C),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const AdminStaffScreen(),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ActionRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final int? badge;
  final VoidCallback onTap;

  const _ActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          onTap: onTap,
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
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.09),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    size: 19,
                    color: color,
                  ),
                ),

                const SizedBox(width: 11),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xff241B2F),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),

                if (badge != null && badge! > 0) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.09),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      badge! > 99 ? '99+' : '$badge',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: color,
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                ],

                Icon(
                  Icons.chevron_right_rounded,
                  size: 19,
                  color: Colors.grey.shade400,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
