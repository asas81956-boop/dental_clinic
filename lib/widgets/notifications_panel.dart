import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../providers/notification_provider.dart';
import 'dart:ui' as ui;

class NotificationsPanel extends ConsumerWidget {
  const NotificationsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: 380,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.7,
      ),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.15),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              textDirection: ui.TextDirection.rtl,
              children: [
                Text(
                  'الإشعارات',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : Colors.grey.shade900,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () async {
                    final list = ref.read(notificationsProvider).valueOrNull;
                    if (list != null) {
                      for (final n in list
                          .where((n) => !(n['is_read'] as bool? ?? false))) {
                        ref.read(markAsReadProvider(n['id'] as String));
                      }
                    }
                  },
                  child: const Text(
                    'تحديد الكل مقروء',
                    style: TextStyle(
                      color: Color(0xFF6C5DD3),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(
              height: 1,
              color: isDark ? const Color(0xFF334155) : Colors.grey.shade100),

          // List
          Flexible(
            child: notifications.when(
              data: (list) => list.isEmpty
                  ? _buildEmptyState(isDark)
                  : ListView.builder(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      itemCount: list.length,
                      itemBuilder: (context, index) =>
                          _buildNotificationItem(list[index], ref, isDark),
                    ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => Center(
                child: Text(
                  'فشل تحميل الإشعارات',
                  style: TextStyle(
                      color:
                          isDark ? Colors.grey.shade500 : Colors.grey.shade500),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        children: [
          Icon(Icons.notifications_off_outlined,
              color: Colors.grey.shade300, size: 48),
          const SizedBox(height: 12),
          Text(
            'لا توجد إشعارات جديدة',
            style: TextStyle(
              color: isDark ? Colors.grey.shade500 : Colors.grey.shade500,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationItem(
      Map<String, dynamic> notification, WidgetRef ref, bool isDark) {
    final isRead = notification['is_read'] as bool? ?? false;
    final type = notification['type'] as String? ?? 'system';
    final createdAt = DateTime.parse(notification['created_at'] as String);
    final timeAgo = _getTimeAgo(createdAt);

    final typeConfig = {
      'appointment': {
        'icon': Icons.calendar_today_rounded,
        'color': const Color(0xFF6C5DD3),
        'bg': const Color(0xFFEEF2FF)
      },
      'payment': {
        'icon': Icons.payments_rounded,
        'color': const Color(0xFF10B981),
        'bg': const Color(0xFFECFDF5)
      },
      'birthday': {
        'icon': Icons.cake_rounded,
        'color': const Color(0xFFF59E0B),
        'bg': const Color(0xFFFFF7ED)
      },
      'follow_up': {
        'icon': Icons.medical_services_rounded,
        'color': const Color(0xFF3B82F6),
        'bg': const Color(0xFFEFF6FF)
      },
      'system': {
        'icon': Icons.info_rounded,
        'color': const Color(0xFF6B7280),
        'bg': const Color(0xFFF3F4F6)
      },
    };

    final config = typeConfig[type] ?? typeConfig['system']!;

    return InkWell(
      onTap: () {
        if (!isRead) {
          ref.read(markAsReadProvider(notification['id'] as String));
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isRead
              ? (isDark ? const Color(0xFF1E293B) : Colors.white)
              : (isDark ? const Color(0xFF252F47) : const Color(0xFFF8FAFF)),
          border: Border(
            bottom: BorderSide(
                color: isDark ? const Color(0xFF334155) : Colors.grey.shade50),
          ),
        ),
        child: Row(
          textDirection: ui.TextDirection.rtl,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: config['bg'] as Color,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(config['icon'] as IconData,
                  color: config['color'] as Color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    notification['title'] as String? ?? '',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isRead ? FontWeight.w500 : FontWeight.w700,
                      color: isDark ? Colors.white : Colors.grey.shade900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    notification['message'] as String? ?? '',
                    style: TextStyle(
                      fontSize: 12,
                      color:
                          isDark ? Colors.grey.shade400 : Colors.grey.shade500,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    timeAgo,
                    style: TextStyle(
                      fontSize: 11,
                      color:
                          isDark ? Colors.grey.shade600 : Colors.grey.shade400,
                    ),
                  ),
                ],
              ),
            ),
            if (!isRead)
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(right: 8),
                decoration: const BoxDecoration(
                  color: Color(0xFF6C5DD3),
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _getTimeAgo(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inMinutes < 1) return 'الآن';
    if (diff.inMinutes < 60) return 'منذ ${diff.inMinutes} دقيقة';
    if (diff.inHours < 24) return 'منذ ${diff.inHours} ساعة';
    if (diff.inDays < 7) return 'منذ ${diff.inDays} يوم';
    return DateFormat('yyyy/MM/dd').format(date);
  }
}
