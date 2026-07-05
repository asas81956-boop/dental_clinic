import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

// ─── Models ───
class AppointmentStats {
  final int completed;
  final int cancelled;
  final int missed;
  final int total;
  final double completionRate;
  AppointmentStats(
      {required this.completed,
      required this.cancelled,
      required this.missed,
      required this.total,
      required this.completionRate});
}

class ComparisonData<T> {
  final T current;
  final T previous;
  final double change;
  final bool isPositive;
  ComparisonData(
      {required this.current,
      required this.previous,
      required this.change,
      required this.isPositive});
}

// ─── Providers ───
final revenueComparisonProvider =
    FutureProvider<ComparisonData<double>>((ref) async {
  await Future.delayed(const Duration(milliseconds: 300));
  return ComparisonData(
      current: 28000, previous: 22000, change: 27.3, isPositive: true);
});

final patientComparisonProvider =
    FutureProvider<ComparisonData<int>>((ref) async {
  await Future.delayed(const Duration(milliseconds: 300));
  return ComparisonData(
      current: 45, previous: 38, change: 18.4, isPositive: true);
});

final appointmentComparisonProvider =
    FutureProvider<ComparisonData<AppointmentStats>>((ref) async {
  await Future.delayed(const Duration(milliseconds: 300));
  return ComparisonData(
    current: AppointmentStats(
        completed: 245,
        cancelled: 32,
        missed: 18,
        total: 295,
        completionRate: 83.1),
    previous: AppointmentStats(
        completed: 210,
        cancelled: 28,
        missed: 22,
        total: 260,
        completionRate: 80.8),
    change: 2.8,
    isPositive: true,
  );
});

// ─── Widgets ───
class ComparisonBadge extends StatelessWidget {
  final double value;
  final bool isPositive;
  final String? label;

  const ComparisonBadge({
    super.key,
    required this.value,
    required this.isPositive,
    this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isPositive ? const Color(0xFFF0FDF4) : const Color(0xFFFEF2F2),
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
            size: 14,
            color:
                isPositive ? const Color(0xFF10B981) : const Color(0xFFEF4444),
          ),
          const SizedBox(width: 4),
          Text(
            '${value.abs().toStringAsFixed(1)}%',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: isPositive
                  ? const Color(0xFF10B981)
                  : const Color(0xFFEF4444),
            ),
          ),
          if (label != null) ...[
            const SizedBox(width: 4),
            Text(
              label!,
              style: TextStyle(
                fontSize: 11,
                color: isPositive
                    ? const Color(0xFF10B981)
                    : const Color(0xFFEF4444),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class ComparisonChart extends StatelessWidget {
  final String title;
  final double currentValue;
  final double previousValue;
  final String unit;
  final Color color;

  const ComparisonChart({
    super.key,
    required this.title,
    required this.currentValue,
    required this.previousValue,
    required this.unit,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final maxValue =
        currentValue > previousValue ? currentValue : previousValue;
    final currentPercent = maxValue > 0 ? (currentValue / maxValue) : 0.0;
    final previousPercent = maxValue > 0 ? (previousValue / maxValue) : 0.0;
    final change = previousValue > 0
        ? ((currentValue - previousValue) / previousValue * 100)
        : 0.0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: Color(0xFF475569),
                ),
              ),
              ComparisonBadge(
                value: change,
                isPositive: change >= 0,
                label: 'عن الشهر الماضي',
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildBar('الشهر الحالي', currentValue, currentPercent, color, true),
          const SizedBox(height: 12),
          _buildBar('الشهر الماضي', previousValue, previousPercent,
              const Color(0xFFCBD5E1), false),
          const SizedBox(height: 12),
          Divider(color: Colors.grey.shade200),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'الفرق: ${NumberFormat('#,###').format((currentValue - previousValue).toDouble())} $unit',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: change >= 0
                      ? const Color(0xFF10B981)
                      : const Color(0xFFEF4444),
                ),
              ),
              Text(
                'إجمالي: ${NumberFormat('#,###').format(currentValue)} $unit',
                style: const TextStyle(
                  fontSize: 13,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBar(String label, double value, double percent, Color barColor,
      bool isCurrent) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: isCurrent ? barColor : const Color(0xFF64748B),
                fontWeight: isCurrent ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
            Text(
              NumberFormat('#,###').format(value),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: isCurrent ? barColor : const Color(0xFF64748B),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: percent,
            backgroundColor: const Color(0xFFF1F5F9),
            valueColor: AlwaysStoppedAnimation(barColor),
            minHeight: 8,
          ),
        ),
      ],
    );
  }
}

class RevenueComparisonSection extends ConsumerWidget {
  const RevenueComparisonSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final comparisonAsync = ref.watch(revenueComparisonProvider);

    return comparisonAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Text('خطأ: $err'),
      data: (data) => ComparisonChart(
        title: 'مقارنة الإيرادات',
        currentValue: data.current,
        previousValue: data.previous,
        unit: 'ر.س',
        color: const Color(0xFF4F46E5),
      ),
    );
  }
}

class PatientComparisonSection extends ConsumerWidget {
  const PatientComparisonSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final comparisonAsync = ref.watch(patientComparisonProvider);

    return comparisonAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Text('خطأ: $err'),
      data: (data) => ComparisonChart(
        title: 'مقارنة المرضى الجدد',
        currentValue: data.current.toDouble(),
        previousValue: data.previous.toDouble(),
        unit: 'مريض',
        color: const Color(0xFF06B6D4),
      ),
    );
  }
}
