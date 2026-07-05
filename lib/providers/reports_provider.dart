import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/report_models.dart';

final supabase = Supabase.instance.client;

final dateFilterProvider = StateProvider<DateFilter>((ref) => DateFilter.month);

final customDateRangeProvider = StateProvider<DateTimeRange?>((ref) => null);

DateTime _getStartDate(DateFilter filter, DateTimeRange? range) {
  final now = DateTime.now();
  switch (filter) {
    case DateFilter.today:
      return DateTime(now.year, now.month, now.day);
    case DateFilter.week:
      return now.subtract(const Duration(days: 7));
    case DateFilter.month:
      return DateTime(now.year, now.month, 1);
    case DateFilter.quarter:
      return DateTime(now.year, ((now.month - 1) ~/ 3) * 3 + 1, 1);
    case DateFilter.year:
      return DateTime(now.year, 1, 1);
    case DateFilter.custom:
      return range?.start ?? now.subtract(const Duration(days: 30));
  }
}

final monthlyRevenueProvider =
    FutureProvider<List<MonthlyRevenue>>((ref) async {
  final filter = ref.watch(dateFilterProvider);
  final range = ref.watch(customDateRangeProvider);
  final startDate = _getStartDate(filter, range);
  final endDate = DateTime.now();

  final response = await supabase
      .from('payments')
      .select('created_at, amount')
      .gte('created_at', startDate.toIso8601String())
      .lte('created_at', endDate.toIso8601String())
      .order('created_at');

  final Map<String, double> monthlyData = {};
  for (final row in response) {
    final date = DateTime.parse(row['created_at'] as String);
    final monthKey = '${date.year}-${date.month.toString().padLeft(2, '0')}';
    monthlyData[monthKey] =
        (monthlyData[monthKey] ?? 0) + (row['amount'] as num).toDouble();
  }

  final monthNames = [
    '',
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر'
  ];

  return monthlyData.entries.map((e) {
    final parts = e.key.split('-');
    return MonthlyRevenue(
      month: monthNames[int.parse(parts[1])],
      revenue: e.value,
      target: e.value * 1.2,
    );
  }).toList();
});

final patientStatsProvider = FutureProvider<PatientStats>((ref) async {
  final filter = ref.watch(dateFilterProvider);
  final range = ref.watch(customDateRangeProvider);
  final startDate = _getStartDate(filter, range);

  final newPatientsResponse = await supabase
      .from('patients')
      .select('id')
      .gte('created_at', startDate.toIso8601String());

  final visitsResponse = await supabase
      .from('appointments')
      .select('patient_id')
      .gte('created_at', startDate.toIso8601String());

  final uniquePatients = visitsResponse.map((v) => v['patient_id']).toSet();
  final returningPatients = uniquePatients.length - newPatientsResponse.length;

  return PatientStats(
    newPatients: newPatientsResponse.length,
    returningPatients: returningPatients > 0 ? returningPatients : 0,
    totalVisits: visitsResponse.length,
    newPatientsGrowth: 12.5,
    returningGrowth: 8.3,
  );
});

final topTreatmentsProvider = FutureProvider<List<TreatmentStat>>((ref) async {
  final filter = ref.watch(dateFilterProvider);
  final range = ref.watch(customDateRangeProvider);
  final startDate = _getStartDate(filter, range);

  final response = await supabase
      .from('treatments')
      .select('name, count, color')
      .gte('created_at', startDate.toIso8601String())
      .order('count', ascending: false)
      .limit(6);

  final total =
      response.fold<int>(0, (sum, r) => sum + (r['count'] as int? ?? 0));

  final colors = [
    0xFF4F46E5,
    0xFF06B6D4,
    0xFF10B981,
    0xFFF59E0B,
    0xFFEF4444,
    0xFF8B5CF6
  ];
  final icons = ['🦷', '🔧', '✨', '🔩', '🩺', '💊'];

  return response.asMap().entries.map((e) {
    final idx = e.key;
    final row = e.value;
    final count = row['count'] as int? ?? 0;
    return TreatmentStat(
      treatmentName: row['name'] as String? ?? 'غير معروف',
      count: count,
      percentage: total > 0 ? (count / total * 100) : 0,
      icon: icons[idx % icons.length],
      colorHex: colors[idx % colors.length],
    );
  }).toList();
});

final appointmentStatsProvider = FutureProvider<AppointmentStats>((ref) async {
  final filter = ref.watch(dateFilterProvider);
  final range = ref.watch(customDateRangeProvider);
  final startDate = _getStartDate(filter, range);

  final response = await supabase
      .from('appointments')
      .select('status')
      .gte('created_at', startDate.toIso8601String());

  final completed = response.where((r) => r['status'] == 'completed').length;
  final cancelled = response.where((r) => r['status'] == 'cancelled').length;
  final missed = response.where((r) => r['status'] == 'missed').length;
  final total = response.length;

  return AppointmentStats(
    completed: completed,
    cancelled: cancelled,
    missed: missed,
    total: total,
    completionRate: total > 0 ? (completed / total * 100) : 0,
  );
});

final debtsProvider = FutureProvider<List<DebtInfo>>((ref) async {
  final response = await supabase
      .from('patients')
      .select('id, name, phone, remaining_balance, last_payment_date')
      .gt('remaining_balance', 0)
      .order('remaining_balance', ascending: false)
      .limit(20);

  return response
      .map<DebtInfo>((r) => DebtInfo(
            patientName: r['name'] as String? ?? 'غير معروف',
            patientId: r['id'] as String? ?? '',
            amount: (r['remaining_balance'] as num? ?? 0).toDouble(),
            dueDate:
                DateTime.tryParse(r['last_payment_date'] as String? ?? '') ??
                    DateTime.now(),
            phone: r['phone'] as String? ?? '',
          ))
      .toList();
});

final dailyReportProvider = FutureProvider<DailyReport>((ref) async {
  final today = DateTime.now();
  final startOfDay = DateTime(today.year, today.month, today.day);
  final endOfDay = startOfDay.add(const Duration(days: 1));

  final appointments = await supabase
      .from('appointments')
      .select('status, treatment_id')
      .gte('appointment_date', startOfDay.toIso8601String())
      .lt('appointment_date', endOfDay.toIso8601String());

  final payments = await supabase
      .from('payments')
      .select('amount')
      .gte('created_at', startOfDay.toIso8601String())
      .lt('created_at', endOfDay.toIso8601String());

  final newPatients = await supabase
      .from('patients')
      .select('id')
      .gte('created_at', startOfDay.toIso8601String())
      .lt('created_at', endOfDay.toIso8601String());

  final treatmentIds = appointments
      .where((a) => a['treatment_id'] != null)
      .map((a) => a['treatment_id'])
      .toList();

  List<String> topTreatments = [];
  if (treatmentIds.isNotEmpty) {
    final treatments = await supabase
        .from('treatments')
        .select('name')
        .inFilter('id', treatmentIds);
    topTreatments = treatments.map<String>((t) => t['name'] as String).toList();
  }

  return DailyReport(
    date: today,
    totalAppointments: appointments.length,
    completed: appointments.where((a) => a['status'] == 'completed').length,
    revenue: payments.fold<double>(
        0, (sum, p) => sum + (p['amount'] as num? ?? 0).toDouble()),
    newPatients: newPatients.length,
    topTreatments: topTreatments,
    doctorNotes: 'ملخص يومي للطبيب - ${today.day}/${today.month}/${today.year}',
  );
});
