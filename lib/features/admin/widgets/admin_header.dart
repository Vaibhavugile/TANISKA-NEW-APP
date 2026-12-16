
import 'package:flutter/material.dart';

import '../../../services/admin_service.dart';
import '../../../models/admin_role.dart';

class AdminHeader extends StatelessWidget {
  final VoidCallback? onNotificationTap;
  final VoidCallback? onProfileTap;

  const AdminHeader({
    super.key,
    this.onNotificationTap,
    this.onProfileTap,
  });

  static const Color _primary = Color(0xffE91E63);
  static const Color _heading = Color(0xff241B2F);

  @override
  Widget build(BuildContext context) {
    final admin = AdminService.instance.currentAdmin;
    final photo = admin?.photo ?? '';
    final name = admin?.fullName ?? 'Admin';
    final role = admin?.role.displayName ?? 'Administrator';

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 17,
        vertical: 17,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: const Color(0xffF1E8ED),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xff4A2638).withOpacity(0.045),
            blurRadius: 22,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Row(
        children: [
          // Profile avatar
          GestureDetector(
            onTap: onProfileTap,
            child: Container(
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    _primary.withOpacity(0.9),
                    const Color(0xffF7A5C2),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: CircleAvatar(
                radius: 27,
                backgroundColor: const Color(0xffFCEAF1),
                backgroundImage: photo.isNotEmpty
                    ? NetworkImage(photo)
                    : null,
                child: photo.isEmpty
                    ? const Icon(
                        Icons.person_rounded,
                        color: _primary,
                        size: 29,
                      )
                    : null,
              ),
            ),
          ),

          const SizedBox(width: 13),

          // Admin details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'WELCOME BACK',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.35,
                        color: Colors.grey.shade500,
                      ),
                    ),
                    const SizedBox(width: 5),
                    const Text(
                      '👋',
                      style: TextStyle(fontSize: 11),
                    ),
                  ],
                ),

                const SizedBox(height: 4),

                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.35,
                    color: _heading,
                  ),
                ),

                const SizedBox(height: 8),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xffFCEBF2),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: _primary.withOpacity(0.10),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 5,
                        height: 5,
                        decoration: const BoxDecoration(
                          color: _primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          role,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: _primary,
                            letterSpacing: 0.15,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 10),

          // Notification button
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onNotificationTap,
              borderRadius: BorderRadius.circular(15),
              child: Container(
                width: 43,
                height: 43,
                decoration: BoxDecoration(
                  color: const Color(0xffFFF6F9),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: const Color(0xffF5E4EB),
                  ),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Icon(
                      Icons.notifications_none_rounded,
                      color: _heading,
                      size: 22,
                    ),
                    Positioned(
                      top: 9,
                      right: 10,
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: _primary,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xffFFF6F9),
                            width: 1.2,
                          ),
                        ),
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
}
