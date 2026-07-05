import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:async';
import 'dart:math' as math;

// ============================================================
// THEME & COLORS — نظام ألوان احترافي متناسق
// ============================================================

class AppColors {
  static const primary = Color(0xFF0F766E);
  static const primaryLight = Color(0xFF14B8A6);
  static const primaryLighter = Color(0xFF2DD4BF);
  static const primaryDark = Color(0xFF0D5C56);

  static const secondary = Color(0xFF0369A1);
  static const secondaryLight = Color(0xFF0EA5E9);

  static const success = Color(0xFF059669);
  static const successLight = Color(0xFF10B981);
  static const warning = Color(0xFFD97706);
  static const danger = Color(0xFFDC2626);
  static const dangerLight = Color(0xFFEF4444);

  static const bg = Color(0xFFF8FAFC);
  static const surface = Colors.white;
  static const surfaceDark = Color(0xFF1E293B);

  static const textPrimary = Color(0xFF0F172A);
  static const textSecondary = Color(0xFF64748B);
  static const textMuted = Color(0xFF94A3B8);

  static const border = Color(0xFFE2E8F0);
  static const borderLight = Color(0xFFF1F5F9);
}

// ============================================================
// AUTO REFRESH TIMER (محذوف - لن نحتاجه مع FutureProvider)
// ============================================================

// ============================================================
// TAB CONTROLLER PROVIDER
// ============================================================

final reportsTabProvider = StateProvider<int>((ref) => 0);

// ============================================================
// PROVIDERS
// ============================================================

final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

final reportsRepositoryProvider = Provider<ReportsRepository>((ref) {
  return ReportsRepository(ref.watch(supabaseClientProvider));
});

final dateFilterProvider = StateProvider<DateFilter>((ref) => DateFilter.month);

final currencyProvider = StateProvider<String>((ref) => 'SYP');

final exchangeRateProvider = FutureProvider<double>((ref) async {
  try {
    final client = ref.watch(supabaseClientProvider);
    final session = client.auth.currentSession;
    if (session == null) return 14000;

    // جيب doctor_id أولاً
    final doctor = await client
        .from('doctors')
        .select('id')
        .eq('auth_id', session.user.id)
        .maybeSingle();
    final doctorId = doctor?['id']?.toString();
    if (doctorId == null) return 14000;

    final res = await client
        .from('settings')
        .select('exchange_rate')
        .eq('doctor_id', doctorId)
        .maybeSingle();
    return (res?['exchange_rate'] as num?)?.toDouble() ?? 14000;
  } catch (e) {
    return 14000;
  }
});

// ==================== FUTURE PROVIDERS ====================

final monthlyRevenueProvider =
    FutureProvider<List<MonthlyRevenue>>((ref) async {
  final repo = ref.watch(reportsRepositoryProvider);
  final filter = ref.watch(dateFilterProvider);
  return await repo.getMonthlyRevenue(filter.dateRange);
});

final patientStatsProvider = FutureProvider<PatientStats>((ref) async {
  final repo = ref.watch(reportsRepositoryProvider);
  final filter = ref.watch(dateFilterProvider);
  return await repo.getPatientStats(filter.dateRange);
});

final topTreatmentsProvider = FutureProvider<List<TreatmentStat>>((ref) async {
  final repo = ref.watch(reportsRepositoryProvider);
  final filter = ref.watch(dateFilterProvider);
  return await repo.getTopTreatments(filter.dateRange);
});

final appointmentStatsProvider = FutureProvider<AppointmentStats>((ref) async {
  final repo = ref.watch(reportsRepositoryProvider);
  final filter = ref.watch(dateFilterProvider);
  return await repo.getAppointmentStats(filter.dateRange);
});

final debtsProvider = FutureProvider<List<DebtInfo>>((ref) async {
  final repo = ref.watch(reportsRepositoryProvider);
  return await repo.getDebts();
});

final dailyReportProvider = FutureProvider<DailyReport?>((ref) async {
  final repo = ref.watch(reportsRepositoryProvider);
  return await repo.getDailyReport();
});

final revenueComparisonProvider = FutureProvider<ComparisonData>((ref) async {
  final repo = ref.watch(reportsRepositoryProvider);
  return await repo.getComparison('revenue');
});

final patientComparisonProvider = FutureProvider<ComparisonData>((ref) async {
  final repo = ref.watch(reportsRepositoryProvider);
  return await repo.getComparison('patients');
});

final appointmentComparisonProvider =
    FutureProvider<ComparisonData>((ref) async {
  final repo = ref.watch(reportsRepositoryProvider);
  return await repo.getComparison('appointments');
});

// ============================================================
// MODELS
// ============================================================

class MonthlyRevenue {
  final String month;
  final double revenue;
  final double target;
  MonthlyRevenue(
      {required this.month, required this.revenue, required this.target});
}

class PatientStats {
  final int newPatients;
  final int returningPatients;
  final int totalVisits;
  final double newPatientsGrowth;
  final double returningGrowth;
  PatientStats({
    required this.newPatients,
    required this.returningPatients,
    required this.totalVisits,
    this.newPatientsGrowth = 0,
    this.returningGrowth = 0,
  });
}

class TreatmentStat {
  final String treatmentName;
  final int count;
  final double percentage;
  final String icon;
  final int colorHex;
  TreatmentStat({
    required this.treatmentName,
    required this.count,
    required this.percentage,
    required this.icon,
    required this.colorHex,
  });
}

class AppointmentStats {
  final int completed;
  final int cancelled;
  final int missed;
  final int total;
  final double completionRate;
  AppointmentStats({
    required this.completed,
    required this.cancelled,
    required this.missed,
    required this.total,
    required this.completionRate,
  });
}

class DebtInfo {
  final String patientName;
  final String patientId;
  final double amount;
  final DateTime dueDate;
  final String phone;
  DebtInfo({
    required this.patientName,
    required this.patientId,
    required this.amount,
    required this.dueDate,
    required this.phone,
  });
}

class DailyReport {
  final DateTime date;
  final int totalAppointments;
  final int completed;
  final double revenue;
  final int newPatients;
  final List<String> topTreatments;
  final String doctorNotes;
  DailyReport({
    required this.date,
    required this.totalAppointments,
    required this.completed,
    required this.revenue,
    required this.newPatients,
    required this.topTreatments,
    required this.doctorNotes,
  });
}

class ComparisonData {
  final double current;
  final double previous;
  final double change;
  final bool isPositive;
  ComparisonData({
    required this.current,
    required this.previous,
    required this.change,
    required this.isPositive,
  });
}

// ============================================================
// DATE FILTER
// ============================================================

enum DateFilter { today, week, month, quarter, year, custom }

extension DateFilterX on DateFilter {
  String get label {
    switch (this) {
      case DateFilter.today:
        return 'اليوم';
      case DateFilter.week:
        return 'أسبوع';
      case DateFilter.month:
        return 'شهر';
      case DateFilter.quarter:
        return 'ربع';
      case DateFilter.year:
        return 'سنة';
      case DateFilter.custom:
        return 'مخصص';
    }
  }

  DateTimeRange get dateRange {
    final n = DateTime.now();
    switch (this) {
      case DateFilter.today:
        final s = DateTime(n.year, n.month, n.day);
        return DateTimeRange(
          start: s,
          end: s.add(const Duration(hours: 23, minutes: 59)),
        );
      case DateFilter.week:
        final start = n.subtract(Duration(days: n.weekday % 7));
        return DateTimeRange(
          start: DateTime(start.year, start.month, start.day),
          end: n,
        );
      case DateFilter.month:
        return DateTimeRange(start: DateTime(n.year, n.month, 1), end: n);
      case DateFilter.quarter:
        final q = ((n.month - 1) ~/ 3) * 3 + 1;
        return DateTimeRange(start: DateTime(n.year, q, 1), end: n);
      case DateFilter.year:
        return DateTimeRange(start: DateTime(n.year, 1, 1), end: n);
      case DateFilter.custom:
        return DateTimeRange(
          start: n.subtract(const Duration(days: 30)),
          end: n,
        );
    }
  }
}

// ============================================================
// REPOSITORY
// ============================================================

class ReportsRepository {
  final SupabaseClient _client;
  ReportsRepository(this._client);

  String _iso(DateTime d) => d.toIso8601String();
  String _date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<String?> _getDoctorId() async {
    try {
      final session = _client.auth.currentSession;
      if (session == null) return null;
      final doctor = await _client
          .from('doctors')
          .select('id')
          .eq('auth_id', session.user.id)
          .maybeSingle();
      return doctor?['id']?.toString();
    } catch (e) {
      return null;
    }
  }

  Future<List<MonthlyRevenue>> getMonthlyRevenue(DateTimeRange range) async {
    final doctorId = await _getDoctorId();
    try {
      var query = _client
          .from('monthly_revenue')
          .select('month, revenue, target, date')
          .gte('date', _date(range.start))
          .lte('date', _date(range.end));
      if (doctorId != null) query = query.eq('doctor_id', doctorId);
      final res = await query.order('date');
      if ((res as List).isNotEmpty) {
        return (res as List<dynamic>)
            .map((r) => MonthlyRevenue(
                  month: r['month']?.toString() ?? '',
                  revenue: (r['revenue'] as num?)?.toDouble() ?? 0,
                  target: (r['target'] as num?)?.toDouble() ?? 0,
                ))
            .toList();
      }
    } catch (e) {}
    var paymentQuery = _client
        .from('payments')
        .select('amount, payment_date, currency')
        .gte('payment_date', _iso(range.start))
        .lte('payment_date', _iso(range.end));
    if (doctorId != null) paymentQuery = paymentQuery.eq('doctor_id', doctorId);
    final res = await paymentQuery;
    final groups = <String, double>{};
    for (final r in res as List<dynamic>) {
      final d = DateTime.tryParse(r['payment_date']?.toString() ?? '') ??
          DateTime.now();
      final k = '${d.year}-${d.month.toString().padLeft(2, '0')}';
      groups[k] = (groups[k] ?? 0) + ((r['amount'] as num?)?.toDouble() ?? 0);
    }
    final sorted = groups.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return sorted
        .map((e) => MonthlyRevenue(
              month: e.key,
              revenue: e.value,
              target: e.value * 1.1,
            ))
        .toList();
  }

  Future<PatientStats> getPatientStats(DateTimeRange range) async {
    final doctorId = await _getDoctorId();
    try {
      var query = _client
          .from('patient_stats')
          .select('new_patients, returning_patients, total_visits, date')
          .gte('date', _date(range.start))
          .lte('date', _date(range.end));
      if (doctorId != null) query = query.eq('doctor_id', doctorId);
      final res = await query.order('date', ascending: false).limit(1);
      if ((res as List).isNotEmpty) {
        final latest = res[0];
        return PatientStats(
          newPatients: (latest['new_patients'] as num?)?.toInt() ?? 0,
          returningPatients:
              (latest['returning_patients'] as num?)?.toInt() ?? 0,
          totalVisits: (latest['total_visits'] as num?)?.toInt() ?? 0,
        );
      }
    } catch (e) {}
    var patientsQuery = _client
        .from('patients')
        .select('id, created_at')
        .gte('created_at', _iso(range.start))
        .lte('created_at', _iso(range.end));
    var appsQuery = _client
        .from('appointments')
        .select('patient_id')
        .gte('appointment_date', _iso(range.start))
        .lte('appointment_date', _iso(range.end));
    if (doctorId != null) {
      patientsQuery = patientsQuery.eq('doctor_id', doctorId);
      appsQuery = appsQuery.eq('doctor_id', doctorId);
    }
    final patientsRes = await patientsQuery;
    final appsRes = await appsQuery;
    final newP = (patientsRes as List).length;
    final visits = (appsRes as List).length;
    final newIds = <String>{};
    for (final p in patientsRes) {
      newIds.add(p['id']?.toString() ?? '');
    }
    int returning = 0;
    for (final a in appsRes) {
      if (!newIds.contains(a['patient_id']?.toString())) returning++;
    }
    if (returning < 0) returning = 0;
    return PatientStats(
      newPatients: newP,
      returningPatients: returning,
      totalVisits: visits,
    );
  }

  Future<List<TreatmentStat>> getTopTreatments(DateTimeRange range) async {
    final doctorId = await _getDoctorId();
    try {
      var query = _client
          .from('treatment_stats')
          .select('treatment_name, count, percentage, icon, color_hex')
          .gte('date', _date(range.start))
          .lte('date', _date(range.end));
      if (doctorId != null) query = query.eq('doctor_id', doctorId);
      final res = await query.order('count', ascending: false).limit(6);
      if ((res as List).isNotEmpty) {
        return (res as List<dynamic>)
            .map((r) => TreatmentStat(
                  treatmentName: r['treatment_name']?.toString() ?? 'Unknown',
                  count: (r['count'] as num?)?.toInt() ?? 0,
                  percentage: (r['percentage'] as num?)?.toDouble() ?? 0,
                  icon: r['icon']?.toString() ?? '💉',
                  colorHex: int.tryParse(
                        r['color_hex']?.toString() ?? '0xFF0F766E',
                        radix: 16,
                      ) ??
                      0xFF0F766E,
                ))
            .toList();
      }
    } catch (e) {}
    var query = _client
        .from('appointments')
        .select('treatment_type')
        .eq('status', 'completed')
        .gte('appointment_date', _iso(range.start))
        .lte('appointment_date', _iso(range.end));
    if (doctorId != null) query = query.eq('doctor_id', doctorId);
    final res = await query;
    final counts = <String, int>{};
    for (final r in res as List<dynamic>) {
      final name = r['treatment_type']?.toString() ?? 'Unknown';
      counts[name] = (counts[name] ?? 0) + 1;
    }
    final total = counts.values.fold(0, (a, b) => a + b);
    if (total == 0) return [];
    final colors = [
      0xFF0F766E,
      0xFF0891B2,
      0xFF059669,
      0xFFD97706,
      0xFFDC2626,
      0xFF7C3AED,
    ];
    final icons = ['💉', '🦷', '✨', '🔧', '💊', '🩺'];
    int i = 0;
    final list = counts.entries.map((e) {
      final c = colors[i % colors.length];
      final icon = icons[i % icons.length];
      i++;
      return TreatmentStat(
        treatmentName: e.key,
        count: e.value,
        percentage: (e.value / total) * 100,
        icon: icon,
        colorHex: c,
      );
    }).toList();
    list.sort((a, b) => b.count.compareTo(a.count));
    return list.take(6).toList();
  }

  Future<AppointmentStats> getAppointmentStats(DateTimeRange range) async {
    final doctorId = await _getDoctorId();
    try {
      var query = _client
          .from('appointment_stats')
          .select('completed, cancelled, missed, total, completion_rate')
          .gte('date', _date(range.start))
          .lte('date', _date(range.end));
      if (doctorId != null) query = query.eq('doctor_id', doctorId);
      final res = await query.order('date', ascending: false).limit(1);
      if ((res as List).isNotEmpty) {
        final latest = res[0];
        return AppointmentStats(
          completed: (latest['completed'] as num?)?.toInt() ?? 0,
          cancelled: (latest['cancelled'] as num?)?.toInt() ?? 0,
          missed: (latest['missed'] as num?)?.toInt() ?? 0,
          total: (latest['total'] as num?)?.toInt() ?? 0,
          completionRate: (latest['completion_rate'] as num?)?.toDouble() ?? 0,
        );
      }
    } catch (e) {}
    var query = _client
        .from('appointments')
        .select('status')
        .gte('appointment_date', _iso(range.start))
        .lte('appointment_date', _iso(range.end));
    if (doctorId != null) query = query.eq('doctor_id', doctorId);
    final res = await query;
    int c = 0, ca = 0, m = 0;
    for (final r in res as List<dynamic>) {
      final s = r['status']?.toString();
      if (s == 'completed') {
        c++;
      } else if (s == 'cancelled') {
        ca++;
      } else if (s == 'missed') {
        m++;
      }
    }
    final total = c + ca + m;
    return AppointmentStats(
      completed: c,
      cancelled: ca,
      missed: m,
      total: total,
      completionRate: total > 0 ? (c / total) * 100 : 0,
    );
  }

  Future<List<DebtInfo>> getDebts() async {
    final doctorId = await _getDoctorId();
    try {
      // ✅ جلب الفواتير غير المدفوعة من invoices مع بيانات المريض
      var query = _client
          .from('invoices')
          .select(
            'id, total_amount, paid_amount, created_at, patients(id, first_name, last_name, phone)',
          )
          .gt('total_amount', 0); // فقط الفواتير بمبلغ أكبر من صفر

      if (doctorId != null) query = query.eq('doctor_id', doctorId);

      final res = await query.order('created_at', ascending: false);

      final List<DebtInfo> debts = [];
      for (final r in res as List<dynamic>) {
        final total = (r['total_amount'] as num?)?.toDouble() ?? 0;
        final paid = (r['paid_amount'] as num?)?.toDouble() ?? 0;
        final remaining = total - paid;
        if (remaining <= 0) continue; // تخطى المدفوعة بالكامل

        final patient = r['patients'] as Map<String, dynamic>?;
        final firstName = patient?['first_name']?.toString() ?? '';
        final lastName = patient?['last_name']?.toString() ?? '';
        final patientName = '$firstName $lastName'.trim();
        final patientId = patient?['id']?.toString() ?? '';
        final phone = patient?['phone']?.toString() ?? '';

        final createdAt = DateTime.tryParse(
              r['created_at']?.toString() ?? '',
            ) ??
            DateTime.now();
        // تاريخ الاستحقاق = تاريخ الإنشاء + 30 يوم
        final dueDate = createdAt.add(const Duration(days: 30));

        debts.add(DebtInfo(
          patientName: patientName.isNotEmpty ? patientName : 'مريض',
          patientId: patientId,
          amount: remaining,
          dueDate: dueDate,
          phone: phone,
        ));
      }

      // ترتيب حسب المبلغ تنازلياً
      debts.sort((a, b) => b.amount.compareTo(a.amount));
      return debts;
    } catch (e) {
      debugPrint('getDebts error: $e');
      return [];
    }
  }

  Future<DailyReport?> getDailyReport() async {
    final doctorId = await _getDoctorId();
    final now = DateTime.now();
    try {
      var query = _client
          .from('daily_reports')
          .select(
              'date, total_appointments, completed, revenue, new_patients, top_treatments, doctor_notes')
          .eq('date', _date(now));
      if (doctorId != null) query = query.eq('doctor_id', doctorId);
      final res = await query.limit(1);
      if ((res as List).isNotEmpty) {
        final r = res[0];
        final treatments = r['top_treatments'];
        return DailyReport(
          date: DateTime.tryParse(r['date']?.toString() ?? '') ?? now,
          totalAppointments: (r['total_appointments'] as num?)?.toInt() ?? 0,
          completed: (r['completed'] as num?)?.toInt() ?? 0,
          revenue: (r['revenue'] as num?)?.toDouble() ?? 0,
          newPatients: (r['new_patients'] as num?)?.toInt() ?? 0,
          topTreatments: treatments is List
              ? treatments.map((t) => t.toString()).toList()
              : <String>[],
          doctorNotes: r['doctor_notes']?.toString() ?? '',
        );
      }
    } catch (e) {}
    final start = DateTime(now.year, now.month, now.day);
    final end = start.add(const Duration(days: 1));
    var appsQuery = _client
        .from('appointments')
        .select('status, treatment_type')
        .gte('appointment_date', _iso(start))
        .lt('appointment_date', _iso(end));
    var paysQuery = _client
        .from('payments')
        .select('amount')
        .gte('payment_date', _iso(start))
        .lt('payment_date', _iso(end));
    if (doctorId != null) {
      appsQuery = appsQuery.eq('doctor_id', doctorId);
      paysQuery = paysQuery.eq('doctor_id', doctorId);
    }
    final apps = await appsQuery;
    final pays = await paysQuery;
    if ((apps as List).isEmpty && (pays as List).isEmpty) return null;
    int completed = 0;
    final treatments = <String>{};
    for (final a in apps) {
      if (a['status'] == 'completed') completed++;
      if (a['treatment_type'] != null) {
        treatments.add(a['treatment_type'].toString());
      }
    }
    final revenue = (pays as List).fold(
      0.0,
      (s, p) => s + ((p['amount'] as num?)?.toDouble() ?? 0),
    );
    return DailyReport(
      date: start,
      totalAppointments: apps.length,
      completed: completed,
      revenue: revenue,
      newPatients: 0,
      topTreatments: treatments.toList(),
      doctorNotes: 'Daily auto report',
    );
  }

  Future<ComparisonData> getComparison(String type) async {
    final doctorId = await _getDoctorId();
    final now = DateTime.now();
    final currentEnd = DateTime(now.year, now.month, now.day, 23, 59);
    final currentStart = currentEnd.subtract(const Duration(days: 30));
    final previousEnd = currentStart.subtract(const Duration(days: 1));
    final previousStart = previousEnd.subtract(const Duration(days: 30));
    try {
      var query = _client
          .from('comparisons')
          .select('current, previous, change, is_positive')
          .eq('type', type)
          .eq('date', _date(now));
      if (doctorId != null) query = query.eq('doctor_id', doctorId);
      final res = await query.limit(1);
      if ((res as List).isNotEmpty) {
        final r = res[0];
        return ComparisonData(
          current: (r['current'] as num?)?.toDouble() ?? 0,
          previous: (r['previous'] as num?)?.toDouble() ?? 0,
          change: (r['change'] as num?)?.toDouble() ?? 0,
          isPositive: r['is_positive'] as bool? ?? true,
        );
      }
    } catch (e) {}
    double current = 0, previous = 0;
    if (type == 'revenue') {
      var cQuery = _client
          .from('payments')
          .select('amount')
          .gte('payment_date', _iso(currentStart))
          .lte('payment_date', _iso(currentEnd));
      var pQuery = _client
          .from('payments')
          .select('amount')
          .gte('payment_date', _iso(previousStart))
          .lte('payment_date', _iso(previousEnd));
      if (doctorId != null) {
        cQuery = cQuery.eq('doctor_id', doctorId);
        pQuery = pQuery.eq('doctor_id', doctorId);
      }
      final c = await cQuery;
      final p = await pQuery;
      current = (c as List)
          .fold(0.0, (s, r) => s + ((r['amount'] as num?)?.toDouble() ?? 0));
      previous = (p as List)
          .fold(0.0, (s, r) => s + ((r['amount'] as num?)?.toDouble() ?? 0));
    } else if (type == 'patients') {
      var cQuery = _client
          .from('patients')
          .select('id')
          .gte('created_at', _iso(currentStart))
          .lte('created_at', _iso(currentEnd));
      var pQuery = _client
          .from('patients')
          .select('id')
          .gte('created_at', _iso(previousStart))
          .lte('created_at', _iso(previousEnd));
      if (doctorId != null) {
        cQuery = cQuery.eq('doctor_id', doctorId);
        pQuery = pQuery.eq('doctor_id', doctorId);
      }
      final c = await cQuery;
      final p = await pQuery;
      current = (c as List).length.toDouble();
      previous = (p as List).length.toDouble();
    } else if (type == 'appointments') {
      var cQuery = _client
          .from('appointments')
          .select('id')
          .gte('appointment_date', _iso(currentStart))
          .lte('appointment_date', _iso(currentEnd));
      var pQuery = _client
          .from('appointments')
          .select('id')
          .gte('appointment_date', _iso(previousStart))
          .lte('appointment_date', _iso(previousEnd));
      if (doctorId != null) {
        cQuery = cQuery.eq('doctor_id', doctorId);
        pQuery = pQuery.eq('doctor_id', doctorId);
      }
      final c = await cQuery;
      final p = await pQuery;
      current = (c as List).length.toDouble();
      previous = (p as List).length.toDouble();
    }
    final change = previous > 0 ? ((current - previous) / previous) * 100 : 0;
    return ComparisonData(
      current: current,
      previous: previous,
      change: change.toDouble(),
      isPositive: change >= 0,
    );
  }
}

// ============================================================
// CURRENCY SERVICE
// ============================================================

class CurrencyService {
  static String format(double amount, String currency) {
    if (currency == 'USD') {
      return '\\${amount.toStringAsFixed(2)}';
    } else {
      return '${NumberFormat('#,###').format(amount)} ل.س';
    }
  }

  static double convert(double amount, String from, String to,
      {double rate = 14000}) {
    if (from == to) return amount;
    if (from == 'USD' && to == 'SYP') return amount * rate;
    if (from == 'SYP' && to == 'USD') return amount / rate;
    return amount;
  }
}

// ============================================================
// MAIN SCREEN — ReportsScreen with Professional Tabs
// ============================================================

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  final List<_ReportTab> _tabs = [
    _ReportTab(icon: Icons.dashboard_rounded, label: 'نظرة عامة'),
    _ReportTab(icon: Icons.bar_chart_rounded, label: 'الإيرادات'),
    _ReportTab(icon: Icons.people_alt_rounded, label: 'المرضى'),
    _ReportTab(icon: Icons.medical_services_rounded, label: 'العلاجات'),
    _ReportTab(icon: Icons.event_note_rounded, label: 'المواعيد'),
    _ReportTab(icon: Icons.account_balance_wallet_rounded, label: 'الديون'),
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
    _tabController.addListener(() {
      ref.read(reportsTabProvider.notifier).state = _tabController.index;
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(monthlyRevenueProvider);
    ref.invalidate(patientStatsProvider);
    ref.invalidate(topTreatmentsProvider);
    ref.invalidate(appointmentStatsProvider);
    ref.invalidate(debtsProvider);
    ref.invalidate(dailyReportProvider);
    ref.invalidate(revenueComparisonProvider);
    ref.invalidate(patientComparisonProvider);
    ref.invalidate(appointmentComparisonProvider);
    ref.invalidate(exchangeRateProvider);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          SliverToBoxAdapter(child: _buildAppBar(context)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: _buildDateFilter(),
            ),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: _TabBarDelegate(
              child: Container(
                color: AppColors.surface,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                alignment: Alignment.center,
                child: _buildTabBar(),
              ),
            ),
          ),
        ],
        body: TabBarView(
          controller: _tabController,
          children: [
            _OverviewTab(),
            _RevenueTab(),
            _PatientsTab(),
            _TreatmentsTab(),
            _AppointmentsTab(),
            _DebtsTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context) {
    final currency = ref.watch(currencyProvider);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 56, 16, 16),
      color: AppColors.primary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'التقارير',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'أداء العيادة',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              _CurrencyToggleGroup(currency: currency),
              const SizedBox(width: 6),
              _RefreshButton(onRefresh: _refresh),
            ],
          ),
          const SizedBox(height: 14),
          _buildQuickStatsRow(),
        ],
      ),
    );
  }

  Widget _buildQuickStatsRow() {
    final rev = ref.watch(monthlyRevenueProvider);
    final pat = ref.watch(patientStatsProvider);
    final app = ref.watch(appointmentStatsProvider);
    final deb = ref.watch(debtsProvider);
    final currency = ref.watch(currencyProvider);

    final totalRevenue =
        rev.valueOrNull?.fold(0.0, (s, r) => s + r.revenue) ?? 0;
    final totalPatients = (pat.valueOrNull?.newPatients ?? 0) +
        (pat.valueOrNull?.returningPatients ?? 0);
    final completionRate = app.valueOrNull?.completionRate ?? 0;
    final totalDebts = deb.valueOrNull?.fold(0.0, (s, d) => s + d.amount) ?? 0;

    return Row(
      children: [
        Expanded(
          child: _QuickStatChip(
            icon: Icons.trending_up,
            label: 'الإيرادات',
            value: CurrencyService.format(totalRevenue, currency),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _QuickStatChip(
            icon: Icons.people,
            label: 'المرضى',
            value: '$totalPatients',
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _QuickStatChip(
            icon: Icons.check_circle,
            label: 'الإنجاز',
            value: '${completionRate.toStringAsFixed(0)}%',
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _QuickStatChip(
            icon: Icons.warning_amber_rounded,
            label: 'الديون',
            value: CurrencyService.format(totalDebts, currency),
            highlight: totalDebts > 0,
          ),
        ),
      ],
    );
  }

  Widget _buildDateFilter() {
    final selected = ref.watch(dateFilterProvider);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.borderLight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: DateFilter.values.map((f) {
            final isSel = f == selected;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Material(
                color: isSel ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                elevation: isSel ? 1 : 0,
                shadowColor: Colors.black.withValues(alpha: 0.08),
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => ref.read(dateFilterProvider.notifier).state = f,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: Text(
                      f.label,
                      style: TextStyle(
                        color:
                            isSel ? AppColors.primary : AppColors.textSecondary,
                        fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildTabBar() {
    return SizedBox(
      height: 44,
      child: TabBar(
        controller: _tabController,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        indicatorColor: AppColors.primary,
        indicatorWeight: 2.5,
        labelColor: AppColors.primary,
        unselectedLabelColor: AppColors.textMuted,
        labelStyle: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
        unselectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w500,
          fontSize: 12,
        ),
        dividerColor: AppColors.border,
        tabs: _tabs
            .map((t) => Tab(
                  height: 40,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(t.icon, size: 16),
                      const SizedBox(width: 6),
                      Text(t.label),
                    ],
                  ),
                ))
            .toList(),
      ),
    );
  }
}

class _ReportTab {
  final IconData icon;
  final String label;
  _ReportTab({required this.icon, required this.label});
}

class _TabBarDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  _TabBarDelegate({required this.child});

  // Tab height 44 + vertical padding 4 top + 4 bottom = 52
  static const double _height = 52;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    return child;
  }

  @override
  double get maxExtent => _height;

  @override
  double get minExtent => _height;

  @override
  bool shouldRebuild(covariant SliverPersistentHeaderDelegate oldDelegate) =>
      false;
}

// ============================================================
// OVERVIEW TAB — نظرة عامة شاملة
// ============================================================

class _OverviewTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(monthlyRevenueProvider);
        ref.invalidate(patientStatsProvider);
        ref.invalidate(appointmentStatsProvider);
        ref.invalidate(debtsProvider);
        ref.invalidate(dailyReportProvider);
        ref.invalidate(revenueComparisonProvider);
        ref.invalidate(patientComparisonProvider);
        ref.invalidate(appointmentComparisonProvider);
      },
      color: AppColors.primary,
      backgroundColor: Colors.white,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _buildSummaryCards(ref),
            const SizedBox(height: 16),
            _buildComparisonSection(ref),
            const SizedBox(height: 16),
            _buildDailyReportCard(ref),
            const SizedBox(height: 16),
            _buildQuickActions(),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCards(WidgetRef ref) {
    final rev = ref.watch(monthlyRevenueProvider);
    final pat = ref.watch(patientStatsProvider);
    final app = ref.watch(appointmentStatsProvider);
    final deb = ref.watch(debtsProvider);
    final revComp = ref.watch(revenueComparisonProvider);
    final patComp = ref.watch(patientComparisonProvider);
    final currency = ref.watch(currencyProvider);

    final isLoading =
        rev.isLoading || pat.isLoading || app.isLoading || deb.isLoading;

    if (isLoading) {
      return const _StatsPanel(
        children: [
          _StatCellShimmer(),
          _StatCellShimmer(),
          _StatCellShimmer(),
          _StatCellShimmer(),
        ],
      );
    }

    final totalRevenue =
        rev.valueOrNull?.fold(0.0, (s, r) => s + r.revenue) ?? 0;
    final totalPatients = (pat.valueOrNull?.newPatients ?? 0) +
        (pat.valueOrNull?.returningPatients ?? 0);
    final completionRate = app.valueOrNull?.completionRate ?? 0;
    final totalDebts = deb.valueOrNull?.fold(0.0, (s, d) => s + d.amount) ?? 0;
    final revChange = revComp.valueOrNull?.change ?? 0;
    final revPos = revComp.valueOrNull?.isPositive ?? true;
    final patChange = patComp.valueOrNull?.change ?? 0;
    final patPos = patComp.valueOrNull?.isPositive ?? true;

    return _StatsPanel(
      children: [
        _StatCell(
          label: 'الإيرادات',
          value: CurrencyService.format(totalRevenue, currency),
          icon: Icons.trending_up_rounded,
          color: AppColors.primary,
          badge: '${revPos ? '+' : ''}${revChange.toStringAsFixed(1)}%',
          badgePositive: revPos,
        ),
        _StatCell(
          label: 'المرضى',
          value: '$totalPatients',
          icon: Icons.people_alt_rounded,
          color: AppColors.secondary,
          badge: '${patPos ? '+' : ''}${patChange.toStringAsFixed(1)}%',
          badgePositive: patPos,
        ),
        _StatCell(
          label: 'معدل الإنجاز',
          value: '${completionRate.toStringAsFixed(1)}%',
          icon: Icons.check_circle_rounded,
          color: AppColors.success,
          badge: completionRate >= 80 ? 'ممتاز' : 'جيد',
          badgePositive: completionRate >= 60,
        ),
        _StatCell(
          label: 'الديون',
          value: CurrencyService.format(totalDebts, currency),
          icon: Icons.warning_amber_rounded,
          color: totalDebts > 0 ? AppColors.danger : AppColors.textMuted,
          badge: totalDebts > 0 ? 'انتباه' : 'تمام',
          badgePositive: totalDebts == 0,
        ),
      ],
    );
  }

  Widget _buildComparisonSection(WidgetRef ref) {
    final rev = ref.watch(revenueComparisonProvider);
    final pat = ref.watch(patientComparisonProvider);
    final app = ref.watch(appointmentComparisonProvider);

    return _GlassCard(
      title: 'مقارنة الأداء',
      subtitle: 'الشهر الحالي مقابل الشهر الماضي',
      icon: Icons.compare_arrows_rounded,
      child: Column(
        children: [
          rev.when(
            loading: () => const _ComparisonShimmer(),
            error: (e, _) =>
                _ErrorWidget(message: 'خطأ في تحميل بيانات الإيرادات'),
            data: (d) => _ComparisonRow(
              title: 'الإيرادات',
              current: d.current,
              previous: d.previous,
              unit: 'ل.س',
              color: AppColors.primary,
              icon: Icons.trending_up,
            ),
          ),
          const Divider(height: 32, color: AppColors.border),
          pat.when(
            loading: () => const _ComparisonShimmer(),
            error: (e, _) =>
                _ErrorWidget(message: 'خطأ في تحميل بيانات المرضى'),
            data: (d) => _ComparisonRow(
              title: 'المرضى الجدد',
              current: d.current,
              previous: d.previous,
              unit: 'مريض',
              color: AppColors.secondary,
              icon: Icons.people,
            ),
          ),
          const Divider(height: 32, color: AppColors.border),
          app.when(
            loading: () => const _ComparisonShimmer(),
            error: (e, _) =>
                _ErrorWidget(message: 'خطأ في تحميل بيانات المواعيد'),
            data: (d) => _ComparisonRow(
              title: 'المواعيد',
              current: d.current,
              previous: d.previous,
              unit: 'موعد',
              color: AppColors.success,
              icon: Icons.event,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDailyReportCard(WidgetRef ref) {
    final async = ref.watch(dailyReportProvider);
    final currency = ref.watch(currencyProvider);

    return async.when(
      loading: () => const _GlassCard(
        title: 'التقرير اليومي',
        subtitle: 'ملخص يومي',
        icon: Icons.today,
        child: SizedBox(height: 150, child: _ChartShimmer()),
      ),
      error: (e, _) => _GlassCard(
        title: 'التقرير اليومي',
        subtitle: 'ملخص يومي',
        icon: Icons.today,
        child: _ErrorWidget(message: 'خطأ: ${e}'),
      ),
      data: (report) {
        if (report == null) {
          return _GlassCard(
            title: 'التقرير اليومي',
            subtitle: 'ملخص يومي',
            icon: Icons.today,
            child: const _EmptyState(
              icon: Icons.description_outlined,
              message: 'لا يوجد تقرير لهذا اليوم',
            ),
          );
        }
        return _DailyReportCard(report: report, currency: currency);
      },
    );
  }

  Widget _buildQuickActions() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          _QuickActionTile(
            icon: Icons.file_download_outlined,
            label: 'تصدير التقرير',
            onTap: () {},
          ),
          const Divider(height: 1, color: AppColors.border),
          _QuickActionTile(
            icon: Icons.share_outlined,
            label: 'مشاركة',
            onTap: () {},
          ),
          const Divider(height: 1, color: AppColors.border),
          _QuickActionTile(
            icon: Icons.print_outlined,
            label: 'طباعة',
            onTap: () {},
          ),
        ],
      ),
    );
  }
}

// ============================================================
// REVENUE TAB — تفاصيل الإيرادات
// ============================================================

class _RevenueTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(monthlyRevenueProvider);
    final currency = ref.watch(currencyProvider);

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(monthlyRevenueProvider),
      color: AppColors.primary,
      backgroundColor: Colors.white,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            async.when(
              loading: () => const _GlassCard(
                title: 'الإيرادات الشهرية',
                subtitle: 'مقارنة مع الأهداف',
                icon: Icons.bar_chart,
                child: SizedBox(height: 300, child: _ChartShimmer()),
              ),
              error: (e, _) => _GlassCard(
                title: 'الإيرادات الشهرية',
                subtitle: 'مقارنة مع الأهداف',
                icon: Icons.bar_chart,
                child: _ErrorWidget(message: 'خطأ: ${e}'),
              ),
              data: (data) {
                if (data.isEmpty) {
                  return const _GlassCard(
                    title: 'الإيرادات الشهرية',
                    subtitle: 'مقارنة مع الأهداف',
                    icon: Icons.bar_chart,
                    child: _EmptyState(
                      icon: Icons.bar_chart,
                      message: 'لا توجد بيانات إيرادات',
                    ),
                  );
                }
                return _RevenueChartCard(data: data, currency: currency);
              },
            ),
            const SizedBox(height: 16),
            _buildRevenueBreakdown(ref),
          ],
        ),
      ),
    );
  }

  Widget _buildRevenueBreakdown(WidgetRef ref) {
    final async = ref.watch(monthlyRevenueProvider);
    final currency = ref.watch(currencyProvider);

    return async.when(
      loading: () => const _GlassCard(
        title: 'تفصيل الإيرادات',
        subtitle: 'حسب الشهر',
        icon: Icons.table_chart,
        child: SizedBox(height: 200, child: _ChartShimmer()),
      ),
      error: (e, _) => const SizedBox(),
      data: (data) {
        if (data.isEmpty) return const SizedBox();
        return _GlassCard(
          title: 'تفصيل الإيرادات',
          subtitle: 'حسب الشهر',
          icon: Icons.table_chart_outlined,
          child: Column(
            children: data.map((item) {
              final achieved = item.target > 0
                  ? ((item.revenue / item.target) * 100).clamp(0, 100)
                  : 0.0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          item.month,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          '${achieved.toStringAsFixed(0)}%',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: achieved >= 100
                                ? AppColors.success
                                : achieved >= 70
                                    ? AppColors.warning
                                    : AppColors.danger,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            CurrencyService.format(item.revenue, currency),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'الهدف',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                CurrencyService.format(item.target, currency),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'الفرق',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                CurrencyService.format(
                                  item.revenue - item.target,
                                  currency,
                                ),
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: item.revenue >= item.target
                                      ? AppColors.success
                                      : AppColors.danger,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: (achieved / 100).clamp(0.0, 1.0),
                        backgroundColor: AppColors.border,
                        valueColor: AlwaysStoppedAnimation(
                          achieved >= 100
                              ? AppColors.success
                              : achieved >= 70
                                  ? AppColors.warning
                                  : AppColors.primary,
                        ),
                        minHeight: 8,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }
}

// ============================================================
// PATIENTS TAB — إحصائيات المرضى
// ============================================================

class _PatientsTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(patientStatsProvider);

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(patientStatsProvider),
      color: AppColors.primary,
      backgroundColor: Colors.white,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            async.when(
              loading: () => const _GlassCard(
                title: 'إحصائيات المرضى',
                subtitle: 'توزيع المرضى',
                icon: Icons.pie_chart,
                child: SizedBox(height: 280, child: _ChartShimmer()),
              ),
              error: (e, _) => _GlassCard(
                title: 'إحصائيات المرضى',
                subtitle: 'توزيع المرضى',
                icon: Icons.pie_chart,
                child: _ErrorWidget(message: 'خطأ: ${e}'),
              ),
              data: (stats) {
                final total = stats.newPatients + stats.returningPatients;
                if (total == 0) {
                  return const _GlassCard(
                    title: 'إحصائيات المرضى',
                    subtitle: 'توزيع المرضى',
                    icon: Icons.pie_chart,
                    child: _EmptyState(
                      icon: Icons.people_outline,
                      message: 'لا يوجد مرضى في الفترة المحددة',
                    ),
                  );
                }
                return _PatientStatsCard(stats: stats);
              },
            ),
            const SizedBox(height: 16),
            _buildPatientMetrics(ref),
          ],
        ),
      ),
    );
  }

  Widget _buildPatientMetrics(WidgetRef ref) {
    final async = ref.watch(patientStatsProvider);

    return async.when(
      loading: () => const SizedBox(),
      error: (e, _) => const SizedBox(),
      data: (stats) {
        return _GlassCard(
          title: 'مؤشرات المرضى',
          subtitle: 'تفصيلي',
          icon: Icons.insights,
          child: Column(
            children: [
              _MetricRow(
                label: 'مرضى جدد',
                value: stats.newPatients,
                total: stats.newPatients + stats.returningPatients,
                color: AppColors.primary,
                icon: Icons.person_add_alt_1,
              ),
              const SizedBox(height: 16),
              _MetricRow(
                label: 'زيارات متكررة',
                value: stats.returningPatients,
                total: stats.newPatients + stats.returningPatients,
                color: AppColors.secondaryLight,
                icon: Icons.repeat,
              ),
              const SizedBox(height: 16),
              _MetricRow(
                label: 'إجمالي الزيارات',
                value: stats.totalVisits,
                total: math.max(stats.totalVisits, 1),
                color: AppColors.success,
                icon: Icons.calendar_month,
              ),
            ],
          ),
        );
      },
    );
  }
}

// ============================================================
// TREATMENTS TAB — العلاجات
// ============================================================

class _TreatmentsTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(topTreatmentsProvider);

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(topTreatmentsProvider),
      color: AppColors.primary,
      backgroundColor: Colors.white,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            async.when(
              loading: () => const _GlassCard(
                title: 'أكثر العلاجات طلباً',
                subtitle: 'الأكثر شيوعاً',
                icon: Icons.favorite,
                child: Column(
                  children: [
                    _TreatmentShimmer(),
                    _TreatmentShimmer(),
                    _TreatmentShimmer(),
                  ],
                ),
              ),
              error: (e, _) => _GlassCard(
                title: 'أكثر العلاجات طلباً',
                subtitle: 'الأكثر شيوعاً',
                icon: Icons.favorite,
                child: _ErrorWidget(message: 'خطأ: ${e}'),
              ),
              data: (treatments) {
                if (treatments.isEmpty) {
                  return const _GlassCard(
                    title: 'أكثر العلاجات طلباً',
                    subtitle: 'الأكثر شيوعاً',
                    icon: Icons.favorite,
                    child: _EmptyState(
                      icon: Icons.medical_services_outlined,
                      message: 'لا توجد علاجات في الفترة المحددة',
                    ),
                  );
                }
                return _TreatmentsCard(treatments: treatments);
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// APPOINTMENTS TAB — المواعيد
// ============================================================

class _AppointmentsTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(appointmentStatsProvider);

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(appointmentStatsProvider),
      color: AppColors.primary,
      backgroundColor: Colors.white,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            async.when(
              loading: () => const _GlassCard(
                title: 'حالة المواعيد',
                subtitle: 'ملخص المواعيد',
                icon: Icons.event,
                child: SizedBox(height: 280, child: _ChartShimmer()),
              ),
              error: (e, _) => _GlassCard(
                title: 'حالة المواعيد',
                subtitle: 'ملخص المواعيد',
                icon: Icons.event,
                child: _ErrorWidget(message: 'خطأ: ${e}'),
              ),
              data: (stats) {
                if (stats.total == 0) {
                  return const _GlassCard(
                    title: 'حالة المواعيد',
                    subtitle: 'ملخص المواعيد',
                    icon: Icons.event,
                    child: _EmptyState(
                      icon: Icons.event_busy,
                      message: 'لا توجد مواعيد في الفترة المحددة',
                    ),
                  );
                }
                return _AppointmentsCard(stats: stats);
              },
            ),
            const SizedBox(height: 16),
            _buildAppointmentBreakdown(ref),
          ],
        ),
      ),
    );
  }

  Widget _buildAppointmentBreakdown(WidgetRef ref) {
    final async = ref.watch(appointmentStatsProvider);

    return async.when(
      loading: () => const SizedBox(),
      error: (e, _) => const SizedBox(),
      data: (stats) {
        if (stats.total == 0) return const SizedBox();
        return _GlassCard(
          title: 'تفصيل المواعيد',
          subtitle: 'حسب الحالة',
          icon: Icons.list_alt,
          child: Column(
            children: [
              _StatusRow(
                label: 'منجزة',
                value: stats.completed,
                total: stats.total,
                color: AppColors.success,
                icon: Icons.check_circle,
              ),
              const SizedBox(height: 14),
              _StatusRow(
                label: 'ملغاة',
                value: stats.cancelled,
                total: stats.total,
                color: AppColors.warning,
                icon: Icons.cancel,
              ),
              const SizedBox(height: 14),
              _StatusRow(
                label: 'فائتة',
                value: stats.missed,
                total: stats.total,
                color: AppColors.danger,
                icon: Icons.missed_video_call,
              ),
              const Divider(height: 32, color: AppColors.border),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'معدل الإنجاز',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: stats.completionRate >= 80
                          ? const Color(0xFFDCFCE7)
                          : stats.completionRate >= 50
                              ? const Color(0xFFFEF3C7)
                              : const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${stats.completionRate.toStringAsFixed(1)}%',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: stats.completionRate >= 80
                            ? AppColors.success
                            : stats.completionRate >= 50
                                ? AppColors.warning
                                : AppColors.danger,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

// ============================================================
// DEBTS TAB — الديون
// ============================================================

class _DebtsTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(debtsProvider);
    final currency = ref.watch(currencyProvider);

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(debtsProvider),
      color: AppColors.primary,
      backgroundColor: Colors.white,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _buildDebtsSummary(ref),
            const SizedBox(height: 16),
            async.when(
              loading: () => const _GlassCard(
                title: 'الديون المتبقية',
                subtitle: 'مستحقات المرضى',
                icon: Icons.account_balance_wallet,
                child: Column(
                  children: [
                    _DebtShimmer(),
                    _DebtShimmer(),
                    _DebtShimmer(),
                  ],
                ),
              ),
              error: (e, _) => _GlassCard(
                title: 'الديون المتبقية',
                subtitle: 'مستحقات المرضى',
                icon: Icons.account_balance_wallet,
                child: _ErrorWidget(message: 'خطأ: ${e}'),
              ),
              data: (debts) {
                if (debts.isEmpty) {
                  return const _GlassCard(
                    title: 'الديون المتبقية',
                    subtitle: 'مستحقات المرضى',
                    icon: Icons.account_balance_wallet,
                    child: _EmptyState(
                      icon: Icons.money_off,
                      message: 'لا توجد ديون مستحقة',
                    ),
                  );
                }
                return _DebtsList(debts: debts, currency: currency);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDebtsSummary(WidgetRef ref) {
    final async = ref.watch(debtsProvider);
    final currency = ref.watch(currencyProvider);

    return async.when(
      loading: () => const _GlassCard(
        title: 'ملخص الديون',
        subtitle: 'إجمالي المستحقات',
        icon: Icons.summarize,
        child: SizedBox(height: 100, child: _ChartShimmer()),
      ),
      error: (e, _) => const SizedBox(),
      data: (debts) {
        final total = debts.fold(0.0, (s, d) => s + d.amount);
        final overdue =
            debts.where((d) => d.dueDate.isBefore(DateTime.now())).length;
        final upcoming =
            debts.where((d) => !d.dueDate.isBefore(DateTime.now())).length;

        return _GlassCard(
          title: 'ملخص الديون',
          subtitle: 'إجمالي المستحقات',
          icon: Icons.summarize,
          child: Row(
            children: [
              Expanded(
                child: _DebtSummaryItem(
                  label: 'إجمالي الديون',
                  value: CurrencyService.format(total, currency),
                  color: AppColors.danger,
                  icon: Icons.account_balance_wallet,
                ),
              ),
              Container(width: 1, height: 60, color: AppColors.border),
              Expanded(
                child: _DebtSummaryItem(
                  label: 'متأخرة',
                  value: '${overdue}',
                  color: AppColors.danger,
                  icon: Icons.warning,
                ),
              ),
              Container(width: 1, height: 60, color: AppColors.border),
              Expanded(
                child: _DebtSummaryItem(
                  label: 'قادمة',
                  value: '${upcoming}',
                  color: AppColors.warning,
                  icon: Icons.schedule,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ============================================================
// DETAILED CARD WIDGETS
// ============================================================

class _RevenueChartCard extends StatelessWidget {
  final List<MonthlyRevenue> data;
  final String currency;
  const _RevenueChartCard({required this.data, required this.currency});

  @override
  Widget build(BuildContext context) {
    final maxV = data
        .map((e) => e.revenue > e.target ? e.revenue : e.target)
        .reduce((a, b) => a > b ? a : b);

    return _GlassCard(
      title: 'الإيرادات الشهرية',
      subtitle: 'مقارنة مع الأهداف',
      icon: Icons.bar_chart,
      child: SizedBox(
        height: 300,
        child: BarChart(
          BarChartData(
            alignment: BarChartAlignment.spaceAround,
            maxY: maxV * 1.2,
            barTouchData: BarTouchData(
              enabled: true,
              touchTooltipData: BarTouchTooltipData(
                tooltipRoundedRadius: 16,
                tooltipPadding: const EdgeInsets.all(14),
                getTooltipColor: (_) => AppColors.textPrimary,
                getTooltipItem: (group, idx, rod, rodIdx) {
                  final item = data[idx];
                  final text = rodIdx == 0
                      ? 'إيرادات: ${NumberFormat('#,###').format(item.revenue)}'
                      : 'هدف: ${NumberFormat('#,###').format(item.target)}';
                  return BarTooltipItem(
                    item.month,
                    const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                    children: [
                      TextSpan(
                        text: ' ${text}',
                        style: TextStyle(
                          color: rodIdx == 0
                              ? AppColors.primaryLighter
                              : AppColors.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            titlesData: FlTitlesData(
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (v, meta) {
                    final idx = v.toInt();
                    if (idx >= 0 && idx < data.length) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          data[idx].month,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      );
                    }
                    return const SizedBox();
                  },
                  reservedSize: 36,
                ),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (v, meta) => Text(
                    '${(v.toDouble() / 1000).toStringAsFixed(0)}K',
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 10,
                    ),
                  ),
                  reservedSize: 44,
                ),
              ),
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
            ),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: maxV > 0 ? maxV / 5 : 1000,
              getDrawingHorizontalLine: (v) => FlLine(
                color: AppColors.border,
                strokeWidth: 1,
                dashArray: [5, 5],
              ),
            ),
            borderData: FlBorderData(show: false),
            barGroups: data.asMap().entries.map((e) {
              final i = e.key;
              final item = e.value;
              return BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: item.revenue,
                    color: AppColors.primary,
                    width: 18,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(10),
                    ),
                    backDrawRodData: BackgroundBarChartRodData(
                      show: true,
                      toY: item.target,
                      color: AppColors.primary.withValues(alpha: 0.06),
                    ),
                  ),
                  BarChartRodData(
                    toY: item.target,
                    color: AppColors.border,
                    width: 14,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(10),
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}

class _PatientStatsCard extends StatelessWidget {
  final PatientStats stats;
  const _PatientStatsCard({required this.stats});

  @override
  Widget build(BuildContext context) {
    final total = stats.newPatients + stats.returningPatients;

    return _GlassCard(
      title: 'إحصائيات المرضى',
      subtitle: 'مرضى جدد vs زيارات متكررة',
      icon: Icons.pie_chart,
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: SizedBox(
              height: 220,
              child: PieChart(
                PieChartData(
                  sectionsSpace: 6,
                  centerSpaceRadius: 50,
                  sections: [
                    PieChartSectionData(
                      value: stats.newPatients.toDouble(),
                      color: AppColors.primary,
                      radius: 60,
                      title: '${stats.newPatients}',
                      titleStyle: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                      titlePositionPercentageOffset: 0.5,
                      badgeWidget: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(
                          Icons.person_add,
                          color: Colors.white,
                          size: 14,
                        ),
                      ),
                      badgePositionPercentageOffset: 1.1,
                    ),
                    PieChartSectionData(
                      value: stats.returningPatients.toDouble(),
                      color: AppColors.secondaryLight,
                      radius: 60,
                      title: '${stats.returningPatients}',
                      titleStyle: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                      titlePositionPercentageOffset: 0.5,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _LegendItem(
                  color: AppColors.primary,
                  label: 'مرضى جدد',
                  value: stats.newPatients,
                  percentage: total > 0
                      ? ((stats.newPatients / total) * 100).toStringAsFixed(1)
                      : '0',
                ),
                const SizedBox(height: 20),
                _LegendItem(
                  color: AppColors.secondaryLight,
                  label: 'زيارات متكررة',
                  value: stats.returningPatients,
                  percentage: total > 0
                      ? ((stats.returningPatients / total) * 100)
                          .toStringAsFixed(1)
                      : '0',
                ),
                const SizedBox(height: 20),
                _LegendItem(
                  color: AppColors.success,
                  label: 'إجمالي الزيارات',
                  value: stats.totalVisits,
                  percentage: '100',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TreatmentsCard extends StatelessWidget {
  final List<TreatmentStat> treatments;
  const _TreatmentsCard({required this.treatments});

  @override
  Widget build(BuildContext context) {
    return _GlassCard(
      title: 'أكثر العلاجات طلباً',
      subtitle: 'الأكثر شيوعاً في الفترة المحددة',
      icon: Icons.favorite,
      child: Column(
        children: treatments.asMap().entries.map((entry) {
          final i = entry.key;
          final t = entry.value;
          final isTop = i == 0;
          return Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isTop
                  ? Color(t.colorHex).withValues(alpha: 0.06)
                  : AppColors.borderLight,
              borderRadius: BorderRadius.circular(18),
              border: isTop
                  ? Border.all(
                      color: Color(t.colorHex).withValues(alpha: 0.2),
                      width: 1.5,
                    )
                  : null,
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    if (isTop)
                      Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: Color(t.colorHex),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.star,
                          color: Colors.white,
                          size: 14,
                        ),
                      ),
                    if (isTop) const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Color(t.colorHex).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        t.icon,
                        style: const TextStyle(fontSize: 24),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.treatmentName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${t.count} حالة',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Color(t.colorHex).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${t.percentage.toStringAsFixed(1)}%',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: Color(t.colorHex),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: (t.percentage / 100).clamp(0.0, 1.0),
                    backgroundColor: AppColors.border,
                    valueColor: AlwaysStoppedAnimation(Color(t.colorHex)),
                    minHeight: 10,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _AppointmentsCard extends StatelessWidget {
  final AppointmentStats stats;
  const _AppointmentsCard({required this.stats});

  @override
  Widget build(BuildContext context) {
    return _GlassCard(
      title: 'حالة المواعيد',
      subtitle: 'ملخص حالة المواعيد',
      icon: Icons.event,
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 200,
              child: PieChart(
                PieChartData(
                  sectionsSpace: 4,
                  centerSpaceRadius: 40,
                  sections: [
                    PieChartSectionData(
                      value: stats.completed.toDouble(),
                      color: AppColors.success,
                      radius: 55,
                      title: '${stats.completed}',
                      titleStyle: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                      badgeWidget: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: AppColors.success,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check,
                          color: Colors.white,
                          size: 12,
                        ),
                      ),
                      badgePositionPercentageOffset: 1.15,
                    ),
                    PieChartSectionData(
                      value: stats.cancelled.toDouble(),
                      color: AppColors.warning,
                      radius: 48,
                      title: '${stats.cancelled}',
                      titleStyle: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    PieChartSectionData(
                      value: stats.missed.toDouble(),
                      color: AppColors.danger,
                      radius: 42,
                      title: '${stats.missed}',
                      titleStyle: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _LegendItem(
                  color: AppColors.success,
                  label: 'منجزة',
                  value: stats.completed,
                  percentage: stats.total > 0
                      ? ((stats.completed / stats.total) * 100)
                          .toStringAsFixed(1)
                      : '0',
                ),
                const SizedBox(height: 18),
                _LegendItem(
                  color: AppColors.warning,
                  label: 'ملغاة',
                  value: stats.cancelled,
                  percentage: stats.total > 0
                      ? ((stats.cancelled / stats.total) * 100)
                          .toStringAsFixed(1)
                      : '0',
                ),
                const SizedBox(height: 18),
                _LegendItem(
                  color: AppColors.danger,
                  label: 'فائتة',
                  value: stats.missed,
                  percentage: stats.total > 0
                      ? ((stats.missed / stats.total) * 100).toStringAsFixed(1)
                      : '0',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// DEBTS LIST
// ============================================================

class _DebtsList extends StatelessWidget {
  final List<DebtInfo> debts;
  final String currency;
  const _DebtsList({required this.debts, required this.currency});

  @override
  Widget build(BuildContext context) {
    return _GlassCard(
      title: 'الديون المتبقية',
      subtitle: 'المرضى الذين لديهم مستحقات مالية',
      icon: Icons.account_balance_wallet,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            decoration: BoxDecoration(
              color: AppColors.borderLight,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    'المريض',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'المبلغ',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'التاريخ',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          ...debts.map((d) {
            final overdue = d.dueDate.isBefore(DateTime.now());
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            d.patientName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            d.phone,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        CurrencyService.format(d.amount, currency),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: overdue
                              ? AppColors.danger
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: overdue
                              ? const Color(0xFFFEF2F2)
                              : const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: overdue
                                ? const Color(0xFFFCA5A5)
                                : const Color(0xFF86EFAC),
                          ),
                        ),
                        child: Text(
                          DateFormat('yyyy/MM/dd').format(d.dueDate),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color:
                                overdue ? AppColors.danger : AppColors.success,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _DebtSummaryItem extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final IconData icon;
  const _DebtSummaryItem({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: color, size: 22),
        ),
        const SizedBox(height: 10),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

// ============================================================
// DAILY REPORT CARD
// ============================================================

class _DailyReportCard extends StatelessWidget {
  final DailyReport report;
  final String currency;
  const _DailyReportCard({required this.report, required this.currency});

  @override
  Widget build(BuildContext context) {
    return _GlassCard(
      title: 'التقرير اليومي',
      subtitle: 'ملخص يومي - ${DateFormat('yyyy/MM/dd').format(report.date)}',
      icon: Icons.today,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.primary, AppColors.primaryLight],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.3),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _DailyStatItem(
                  icon: Icons.calendar_today_rounded,
                  value: '${report.totalAppointments}',
                  label: 'المواعيد',
                ),
                Container(
                  width: 1,
                  height: 55,
                  color: Colors.white.withValues(alpha: 0.3),
                ),
                _DailyStatItem(
                  icon: Icons.check_circle_rounded,
                  value: '${report.completed}',
                  label: 'منجزة',
                ),
                Container(
                  width: 1,
                  height: 55,
                  color: Colors.white.withValues(alpha: 0.3),
                ),
                _DailyStatItem(
                  icon: Icons.payments_rounded,
                  value: CurrencyService.format(report.revenue, currency),
                  label: 'الإيرادات',
                ),
                Container(
                  width: 1,
                  height: 55,
                  color: Colors.white.withValues(alpha: 0.3),
                ),
                _DailyStatItem(
                  icon: Icons.person_add_alt_1,
                  value: '${report.newPatients}',
                  label: 'جدد',
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (report.topTreatments.isNotEmpty) ...[
            const Align(
              alignment: Alignment.centerRight,
              child: Text(
                'العلاجات اليوم:',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: report.topTreatments
                  .map((t) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0FDFA),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: const Color(0xFF99F6E4)),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.06),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Text(
                          t,
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ))
                  .toList(),
            ),
          ],
          if (report.doctorNotes.isNotEmpty) ...[
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.borderLight,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.notes_rounded,
                    color: AppColors.textSecondary,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      report.doctorNotes,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DailyStatItem extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  const _DailyStatItem({
    required this.icon,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(
          icon,
          color: Colors.white.withValues(alpha: 0.9),
          size: 26,
        ),
        const SizedBox(height: 10),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.8),
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}

// ============================================================
// REUSABLE ROW WIDGETS
// ============================================================

class _ComparisonRow extends StatelessWidget {
  final String title;
  final double current;
  final double previous;
  final String unit;
  final Color color;
  final IconData icon;
  const _ComparisonRow({
    required this.title,
    required this.current,
    required this.previous,
    required this.unit,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final maxV = current > previous ? current : previous;
    final currP = maxV > 0 ? (current / maxV).clamp(0.0, 1.0) : 0.0;
    final prevP = maxV > 0 ? (previous / maxV).clamp(0.0, 1.0) : 0.0;
    final change = previous > 0 ? ((current - previous) / previous * 100) : 0.0;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.borderLight,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, color: color, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              _TrendBadge(value: change),
            ],
          ),
          const SizedBox(height: 20),
          _ProgressBar(
            label: 'الشهر الحالي',
            value: current,
            percent: currP,
            color: color,
            isCurrent: true,
          ),
          const SizedBox(height: 14),
          _ProgressBar(
            label: 'الشهر الماضي',
            value: previous,
            percent: prevP,
            color: AppColors.textMuted,
            isCurrent: false,
          ),
          const SizedBox(height: 16),
          const Divider(color: AppColors.border),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'الفرق: ${NumberFormat('#,###').format(current - previous)} $unit',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: change >= 0 ? AppColors.success : AppColors.danger,
                ),
              ),
              Text(
                'إجمالي: ${NumberFormat('#,###').format(current)} $unit',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  final String label;
  final double value;
  final double percent;
  final Color color;
  final bool isCurrent;
  const _ProgressBar({
    required this.label,
    required this.value,
    required this.percent,
    required this.color,
    required this.isCurrent,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: isCurrent ? color : AppColors.textSecondary,
                fontWeight: isCurrent ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
            Text(
              NumberFormat('#,###').format(value),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: isCurrent ? color : AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: percent,
            backgroundColor: AppColors.border,
            valueColor: AlwaysStoppedAnimation(color),
            minHeight: 10,
          ),
        ),
      ],
    );
  }
}

class _TrendBadge extends StatelessWidget {
  final double value;
  const _TrendBadge({required this.value});

  @override
  Widget build(BuildContext context) {
    final isPositive = value >= 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isPositive ? const Color(0xFFDCFCE7) : const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isPositive ? const Color(0xFF86EFAC) : const Color(0xFFFCA5A5),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isPositive ? Icons.trending_up : Icons.trending_down,
            size: 16,
            color: isPositive ? AppColors.success : AppColors.danger,
          ),
          const SizedBox(width: 4),
          Text(
            '${value.abs().toStringAsFixed(1)}%',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: isPositive ? AppColors.success : AppColors.danger,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  final String label;
  final int value;
  final int total;
  final Color color;
  final IconData icon;
  const _MetricRow({
    required this.label,
    required this.value,
    required this.total,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final percent = total > 0 ? (value / total).clamp(0.0, 1.0) : 0.0;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: color, size: 22),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: percent,
                  backgroundColor: AppColors.border,
                  valueColor: AlwaysStoppedAnimation(color),
                  minHeight: 8,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Text(
          '$value',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 20,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _StatusRow extends StatelessWidget {
  final String label;
  final int value;
  final int total;
  final Color color;
  final IconData icon;
  const _StatusRow({
    required this.label,
    required this.value,
    required this.total,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final percent = total > 0 ? (value / total).clamp(0.0, 1.0) : 0.0;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  Text(
                    '$value',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: percent,
                  backgroundColor: AppColors.border,
                  valueColor: AlwaysStoppedAnimation(color),
                  minHeight: 8,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;
  final int value;
  final String percentage;
  const _LegendItem({
    required this.color,
    required this.label,
    required this.value,
    this.percentage = '',
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),
              if (percentage.isNotEmpty)
                Text(
                  '$percentage%',
                  style: TextStyle(
                    fontSize: 12,
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ),
        Text(
          '$value',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

// ============================================================
// ACTION BUTTONS & CHIPS
// ============================================================

class _QuickActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const Icon(
              Icons.chevron_left,
              size: 20,
              color: AppColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickStatChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool highlight;
  const _QuickStatChip({
    required this.icon,
    required this.label,
    required this.value,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Icon(
            icon,
            color: highlight ? const Color(0xFFFFD700) : Colors.white70,
            size: 14,
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: highlight ? const Color(0xFFFFD700) : Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white60,
              fontSize: 9,
            ),
          ),
        ],
      ),
    );
  }
}

class _CurrencyToggleGroup extends ConsumerWidget {
  final String currency;
  const _CurrencyToggleGroup({required this.currency});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _CurrencyToggle(currency: 'USD', isSelected: currency == 'USD'),
          _CurrencyToggle(currency: 'SYP', isSelected: currency == 'SYP'),
        ],
      ),
    );
  }
}

class _CurrencyToggle extends ConsumerWidget {
  final String currency;
  final bool isSelected;
  const _CurrencyToggle({required this.currency, required this.isSelected});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GestureDetector(
      onTap: () => ref.read(currencyProvider.notifier).state = currency,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? Colors.white.withValues(alpha: 0.25)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          currency,
          style: TextStyle(
            color: Colors.white,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

class _RefreshButton extends StatelessWidget {
  final VoidCallback onRefresh;
  const _RefreshButton({required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onRefresh,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Icon(
          Icons.refresh_rounded,
          color: Colors.white,
          size: 20,
        ),
      ),
    );
  }
}

// ============================================================
// REPORT SECTION — قسم بسيط بدل البطاقات الثقيلة
// ============================================================

class _GlassCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Widget child;
  const _GlassCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
            child: Row(
              children: [
                Icon(icon, size: 18, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (subtitle.isNotEmpty)
                        Text(
                          subtitle,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 20, thickness: 1, color: AppColors.border),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: child,
          ),
        ],
      ),
    );
  }
}

// ============================================================
// COMPACT STATS — إحصائيات مضغوطة بدل البطاقات الكبيرة
// ============================================================

class _StatsPanel extends StatelessWidget {
  final List<Widget> children;
  const _StatsPanel({required this.children});

  @override
  Widget build(BuildContext context) {
    assert(children.length == 4, 'Stats panel expects exactly 4 children');
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(child: children[0]),
                const VerticalDivider(width: 1, color: AppColors.border),
                Expanded(child: children[1]),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(child: children[2]),
                const VerticalDivider(width: 1, color: AppColors.border),
                Expanded(child: children[3]),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String? badge;
  final bool badgePositive;
  const _StatCell({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.badge,
    this.badgePositive = true,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          if (badge != null) ...[
            const SizedBox(height: 4),
            Text(
              badge!,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: badgePositive ? AppColors.success : AppColors.danger,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatCellShimmer extends StatefulWidget {
  const _StatCellShimmer();
  @override
  State<_StatCellShimmer> createState() => _StatCellShimmerState();
}

class _StatCellShimmerState extends State<_StatCellShimmer>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ShimmerBox(
              width: 60, height: 12, controller: _controller, radius: 4),
          const SizedBox(height: 8),
          _ShimmerBox(
              width: 80, height: 18, controller: _controller, radius: 4),
        ],
      ),
    );
  }
}

// ============================================================
// SHIMMER WIDGETS
// ============================================================

class _ShimmerBox extends StatelessWidget {
  final double width;
  final double height;
  final AnimationController controller;
  final double radius;
  const _ShimmerBox({
    required this.width,
    required this.height,
    required this.controller,
    required this.radius,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        final gradient = LinearGradient(
          colors: [
            Colors.grey.shade200,
            Colors.grey.shade100,
            Colors.grey.shade200,
          ],
          stops: const [0.0, 0.5, 1.0],
          begin: Alignment(-1.0 + controller.value * 2, 0),
          end: Alignment(1.0 + controller.value * 2, 0),
        );
        return Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            gradient: gradient,
            borderRadius: BorderRadius.circular(radius),
          ),
        );
      },
    );
  }
}

class _ChartShimmer extends StatefulWidget {
  const _ChartShimmer();
  @override
  State<_ChartShimmer> createState() => _ChartShimmerState();
}

class _ChartShimmerState extends State<_ChartShimmer>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.grey.shade200,
                Colors.grey.shade100,
                Colors.grey.shade200,
              ],
              stops: const [0.0, 0.5, 1.0],
              begin: Alignment(-1.0 + _controller.value * 2, 0),
              end: Alignment(1.0 + _controller.value * 2, 0),
            ),
            borderRadius: BorderRadius.circular(16),
          ),
        );
      },
    );
  }
}

class _ComparisonShimmer extends StatefulWidget {
  const _ComparisonShimmer();
  @override
  State<_ComparisonShimmer> createState() => _ComparisonShimmerState();
}

class _ComparisonShimmerState extends State<_ComparisonShimmer>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Container(
          height: 160,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.borderLight,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _ShimmerBox(
                    width: 100,
                    height: 16,
                    controller: _controller,
                    radius: 8,
                  ),
                  _ShimmerBox(
                    width: 60,
                    height: 24,
                    controller: _controller,
                    radius: 20,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _ShimmerBox(
                width: double.infinity,
                height: 10,
                controller: _controller,
                radius: 6,
              ),
              const SizedBox(height: 12),
              _ShimmerBox(
                width: double.infinity,
                height: 10,
                controller: _controller,
                radius: 6,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TreatmentShimmer extends StatefulWidget {
  const _TreatmentShimmer();
  @override
  State<_TreatmentShimmer> createState() => _TreatmentShimmerState();
}

class _TreatmentShimmerState extends State<_TreatmentShimmer>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(
            children: [
              Row(
                children: [
                  _ShimmerBox(
                    width: 44,
                    height: 44,
                    controller: _controller,
                    radius: 12,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      children: [
                        _ShimmerBox(
                          width: double.infinity,
                          height: 16,
                          controller: _controller,
                          radius: 6,
                        ),
                        const SizedBox(height: 8),
                        _ShimmerBox(
                          width: 100,
                          height: 12,
                          controller: _controller,
                          radius: 6,
                        ),
                      ],
                    ),
                  ),
                  _ShimmerBox(
                    width: 60,
                    height: 28,
                    controller: _controller,
                    radius: 20,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _ShimmerBox(
                width: double.infinity,
                height: 8,
                controller: _controller,
                radius: 4,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DebtShimmer extends StatefulWidget {
  const _DebtShimmer();
  @override
  State<_DebtShimmer> createState() => _DebtShimmerState();
}

class _DebtShimmerState extends State<_DebtShimmer>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _ShimmerBox(
                      width: 120,
                      height: 16,
                      controller: _controller,
                      radius: 6,
                    ),
                    const SizedBox(height: 6),
                    _ShimmerBox(
                      width: 80,
                      height: 12,
                      controller: _controller,
                      radius: 6,
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 2,
                child: _ShimmerBox(
                  width: 80,
                  height: 16,
                  controller: _controller,
                  radius: 6,
                ),
              ),
              Expanded(
                flex: 2,
                child: _ShimmerBox(
                  width: 70,
                  height: 24,
                  controller: _controller,
                  radius: 20,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ============================================================
// EMPTY & ERROR STATES
// ============================================================

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  const _EmptyState({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.borderLight,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.border),
            ),
            child: Icon(
              icon,
              size: 44,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            message,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorWidget extends StatelessWidget {
  final String message;
  const _ErrorWidget({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 100,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFCA5A5)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.danger, size: 24),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.danger,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
