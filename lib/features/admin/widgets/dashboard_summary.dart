
import 'package:flutter/material.dart';

import '../../../models/dashboard_stats_model.dart';
import '../../../services/dashboard_stats_service.dart';

class DashboardSummary extends StatelessWidget {
  const DashboardSummary({super.key});

  static const Color heading = Color(0xff241B2F);
  static const Color border = Color(0xffF0E9EE);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DashboardStatsModel>(
      stream: DashboardStatsService.instance.statsStream(),
      builder: (context, snapshot) {
        final stats = snapshot.data ?? const DashboardStatsModel();

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: border),
            boxShadow: [
              BoxShadow(
                color: const Color(0xff241B2F).withOpacity(.035),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(14, 13, 14, 9),
                child: Row(
                  children: [
                    Text(
                      'Overview',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: heading,
                      ),
                    ),
                    Spacer(),
                    Icon(
                      Icons.circle,
                      size: 7,
                      color: Color(0xff36A477),
                    ),
                    SizedBox(width: 5),
                    Text(
                      'Live statistics',
                      style: TextStyle(
                        fontSize: 10,
                        color: Color(0xff829087),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),

              _buildRow(
                left: _StatData(
                  title: "Today's Orders",
                  value: '${stats.todayOrders}',
                  subtitle: 'Orders received',
                  icon: Icons.shopping_bag_outlined,
                  color: const Color(0xffE91E63),
                ),
                right: _StatData(
                  title: 'Pending Orders',
                  value: '${stats.pendingOrders}',
                  subtitle: 'Awaiting processing',
                  icon: Icons.pending_actions_outlined,
                  color: const Color(0xffE99A35),
                ),
                showTopBorder: true,
              ),

              _buildRow(
                left: _StatData(
                  title: 'Packing',
                  value: '${stats.packingOrders}',
                  subtitle: 'Being prepared',
                  icon: Icons.inventory_2_outlined,
                  color: const Color(0xff329C70),
                ),
                right: _StatData(
                  title: "Today's Revenue",
                  value: '₹${stats.todayRevenue.toStringAsFixed(0)}',
                  subtitle: 'Revenue collected',
                  icon: Icons.currency_rupee_rounded,
                  color: const Color(0xff7653C8),
                ),
                showTopBorder: true,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRow({
    required _StatData left,
    required _StatData right,
    required bool showTopBorder,
  }) {
    return Container(
      decoration: BoxDecoration(
        border: showTopBorder
            ? const Border(top: BorderSide(color: border))
            : null,
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              child: _StatItem(data: left),
            ),
            Container(
              width: 1,
              color: border,
            ),
            Expanded(
              child: _StatItem(data: right),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatData {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;

  const _StatData({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
  });
}

class _StatItem extends StatelessWidget {
  final _StatData data;

  const _StatItem({required this.data});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 13,
        vertical: 12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                data.icon,
                size: 15,
                color: data.color,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  data.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 7),

          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              data.value,
              style: const TextStyle(
                fontSize: 24,
                height: 1,
                letterSpacing: -0.8,
                fontWeight: FontWeight.w900,
                color: Color(0xff241B2F),
              ),
            ),
          ),

          const SizedBox(height: 4),

          Text(
            data.subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 9,
              color: Colors.grey.shade500,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
