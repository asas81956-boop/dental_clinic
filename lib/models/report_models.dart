enum DateFilter {
  today,
  week,
  month,
  quarter,
  year,
  custom,
}

extension DateFilterExtension on DateFilter {
  String get label {
    switch (this) {
      case DateFilter.today:
        return 'اليوم';
      case DateFilter.week:
        return 'هذا الأسبوع';
      case DateFilter.month:
        return 'هذا الشهر';
      case DateFilter.quarter:
        return 'هذا الربع';
      case DateFilter.year:
        return 'هذا العام';
      case DateFilter.custom:
        return 'مخصص';
    }
  }
}

class MonthlyRevenue {
  final String month;
  final double revenue;
  final double target;

  MonthlyRevenue({
    required this.month,
    required this.revenue,
    required this.target,
  });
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
    required this.newPatientsGrowth,
    required this.returningGrowth,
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

class ComparisonData<T> {
  final T current;
  final T previous;
  final double change;
  final bool isPositive;

  ComparisonData({
    required this.current,
    required this.previous,
    required this.change,
    required this.isPositive,
  });
}
