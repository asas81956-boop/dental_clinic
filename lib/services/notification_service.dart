import 'dart:ui';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:supabase_flutter/supabase_flutter.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  static final supabase = Supabase.instance.client;

  static Future<void> initialize() async {
    tz_data.initializeTimeZones();

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    await _notifications.initialize(
      settings: const InitializationSettings(
          android: androidSettings, iOS: iosSettings),
      onDidReceiveNotificationResponse: (details) {
        // التعامل مع النقر على الإشعار
      },
    );
  }

  // ─── فحص الديون المتأخرة وإرسال إشعارات ───
  static Future<void> checkOverdueDebts() async {
    final response = await supabase
        .from('patients')
        .select('id, name, remaining_balance, last_payment_date, phone')
        .gt('remaining_balance', 0)
        .lte('last_payment_date',
            DateTime.now().subtract(const Duration(days: 7)).toIso8601String());

    for (final row in response) {
      await _showOverdueNotification(
        patientName: row['name'] as String,
        amount: (row['remaining_balance'] as num).toDouble(),
        dueDate: DateTime.parse(row['last_payment_date'] as String),
        patientId: row['id'] as String,
      );
    }
  }

  static Future<void> _showOverdueNotification({
    required String patientName,
    required double amount,
    required DateTime dueDate,
    required String patientId,
  }) async {
    final androidDetails = AndroidNotificationDetails(
      'debt_channel',
      'تنبيهات الديون',
      channelDescription: 'إشعارات الديون المتأخرة',
      importance: Importance.high,
      priority: Priority.high,
      styleInformation: BigTextStyleInformation(
        'المريض: \$patientName\\n'
        'المبلغ: \${amount.toStringAsFixed(2)} ر.س\\n'
        'تاريخ الاستحقاق: \${dueDate.toString().split('
        ')[0]}',
        contentTitle: '⚠️ دين متأخر!',
        summaryText: 'انقر للعرض',
      ),
      color: const Color(0xFFEF4444),
      icon: '@mipmap/ic_launcher',
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    await _notifications.show(
      id: patientId.hashCode,
      title: '⚠️ دين متأخر!',
      body: '\$patientName يدين بمبلغ \${amount.toStringAsFixed(2)} ر.س',
      notificationDetails:
          NotificationDetails(android: androidDetails, iOS: iosDetails),
      payload: patientId,
    );
  }

  // ─── جدولة فحص يومي ───
  static Future<void> scheduleDailyDebtCheck() async {
    await _notifications.zonedSchedule(
      id: 0,
      title: 'فحص الديون',
      body: 'جاري فحص الديون المتأخرة...',
      scheduledDate: tz.TZDateTime.now(tz.local).add(const Duration(days: 1)),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_check',
          'فحص يومي',
          channelDescription: 'فحص الديون المتأخرة يومياً',
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  // ─── إشعار ملخص يومي ───
  static Future<void> showDailySummary({
    required int totalAppointments,
    required int completed,
    required double revenue,
    required int newPatients,
  }) async {
    final androidDetails = AndroidNotificationDetails(
      'daily_summary',
      'الملخص اليومي',
      channelDescription: 'ملخص يومي للعيادة',
      importance: Importance.defaultImportance,
      styleInformation: InboxStyleInformation(
        [
          'المواعيد: \$totalAppointments',
          'منجزة: \$completed',
          'الإيرادات: \${revenue.toStringAsFixed(2)} ر.س',
          'مرضى جدد: \$newPatients',
        ],
        contentTitle: '📅 ملخص يومي',
        summaryText: 'تقرير \${DateTime.now().toString().split(' ')[0]}',
      ),
    );

    await _notifications.show(
      id: 100,
      title: '📅 ملخص يومي للعيادة',
      body:
          'مواعيد: \$totalAppointments | منجزة: \$completed | إيرادات: \${revenue.toStringAsFixed(0)} ر.س',
      notificationDetails: NotificationDetails(android: androidDetails),
    );
  }

  // ─── إشعار عند تجاوز هدف الإيرادات ───
  static Future<void> showRevenueTargetAlert(
      double current, double target) async {
    if (current >= target) {
      final androidDetails = AndroidNotificationDetails(
        'revenue_alert',
        'تنبيهات الإيرادات',
        channelDescription: 'تنبيه عند تجاوز هدف الإيرادات',
        importance: Importance.high,
        color: const Color(0xFF10B981),
      );

      await _notifications.show(
        id: 200,
        title: '🎉 تهانينا!',
        body:
            'تم تجاوز هدف الإيرادات! (\${current.toStringAsFixed(0)} / \${target.toStringAsFixed(0)} ر.س)',
        notificationDetails: NotificationDetails(android: androidDetails),
      );
    }
  }
}
