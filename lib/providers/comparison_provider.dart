import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/report_models.dart';

final supabase = Supabase.instance.client;

Future<double> _getRevenueForPeriod(DateTime start, DateTime end) async {
  final response = await supabase
      .from('payments')
      .select('amount')
      .gte('created_at', start.toIso8601String())
      .lte('created_at', end.toIso8601String());

  return response.fold<double>(
      0, (sum, row) => sum + (row['amount'] as num? ?? 0).toDouble());
}

Future<int> _getNewPatientsForPeriod(DateTime start, DateTime end) async {
  final response = await supabase
      .from('patients')
      .select('id')
      .gte('created_at', start.toIso8601String())
      .lte('created_at', end.toIso8601String());

  return response.length;
}

Future<AppointmentStats> _getAppointmentStatsForPeriod(
    DateTime start, DateTime end) async {
  final response = await supabase
      .from('appointments')
      .select('status')
      .gte('created_at', start.toIso8601String())
      .lte('created_at', end.toIso8601String());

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
}

final revenueComparisonProvider =
    FutureProvider<ComparisonData<double>>((ref) async {
  final now = DateTime.now();
  final currentStart = DateTime(now.year, now.month, 1);
  final currentEnd = now;
  final previousStart = DateTime(now.year, now.month - 1, 1);
  final previousEnd = DateTime(now.year, now.month, 0);

  final currentRevenue = await _getRevenueForPeriod(currentStart, currentEnd);
  final previousRevenue =
      await _getRevenueForPeriod(previousStart, previousEnd);

  return ComparisonData(
    current: currentRevenue,
    previous: previousRevenue,
    change: previousRevenue > 0
        ? ((currentRevenue - previousRevenue) / previousRevenue * 100)
        : 0,
    isPositive: currentRevenue >= previousRevenue,
  );
});

final patientComparisonProvider =
    FutureProvider<ComparisonData<int>>((ref) async {
  final now = DateTime.now();
  final currentStart = DateTime(now.year, now.month, 1);
  final previousStart = DateTime(now.year, now.month - 1, 1);
  final previousEnd = DateTime(now.year, now.month, 0);

  final currentPatients = await _getNewPatientsForPeriod(currentStart, now);
  final previousPatients =
      await _getNewPatientsForPeriod(previousStart, previousEnd);

  return ComparisonData(
    current: currentPatients,
    previous: previousPatients,
    change: previousPatients > 0
        ? ((currentPatients - previousPatients) / previousPatients * 100)
        : 0,
    isPositive: currentPatients >= previousPatients,
  );
});

final appointmentComparisonProvider =
    FutureProvider<ComparisonData<AppointmentStats>>((ref) async {
  final now = DateTime.now();
  final currentStart = DateTime(now.year, now.month, 1);
  final previousStart = DateTime(now.year, now.month - 1, 1);
  final previousEnd = DateTime(now.year, now.month, 0);

  final currentStats = await _getAppointmentStatsForPeriod(currentStart, now);
  final previousStats =
      await _getAppointmentStatsForPeriod(previousStart, previousEnd);

  final currentRate = currentStats.total > 0
      ? (currentStats.completed / currentStats.total * 100)
      : 0;
  final previousRate = previousStats.total > 0
      ? (previousStats.completed / previousStats.total * 100)
      : 0;

  return ComparisonData(
    current: currentStats,
    previous: previousStats,
    change: previousRate > 0
        ? ((currentRate - previousRate) / previousRate * 100)
        : 0,
    isPositive: currentRate >= previousRate,
  );
});
