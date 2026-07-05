import 'package:intl/intl.dart';

/// قوالب رسائل جاهزة للعيادة — سهلة التعديل والاستخدام
class ClinicMessageTemplates {
  static String appointmentReminder({
    required String patientName,
    required DateTime appointmentDate,
    required String doctorName,
    required String clinicName,
    String? appointmentType,
  }) {
    final date = DateFormat('EEEE d MMMM yyyy', 'ar').format(appointmentDate);
    final time = DateFormat('HH:mm').format(appointmentDate);
    final type = appointmentType != null && appointmentType.isNotEmpty
        ? '\nنوع الموعد: $appointmentType'
        : '';
    return 'مرحباً $patientName،\n'
        'نود تذكيرك بموعدك في عيادة $clinicName.\n'
        '📅 $date\n'
        '🕐 الساعة $time\n'
        '👨‍⚕️ الدكتور $doctorName$type\n'
        'نتطلع لرؤيتك. للاستفسار راسلنا على هذا الرقم.';
  }

  static String appointmentConfirmation({
    required String patientName,
    required DateTime appointmentDate,
    required String doctorName,
    required String clinicName,
    String? appointmentType,
  }) {
    final date = DateFormat('EEEE d MMMM yyyy', 'ar').format(appointmentDate);
    final time = DateFormat('HH:mm').format(appointmentDate);
    final type = appointmentType != null && appointmentType.isNotEmpty
        ? '\nنوع الموعد: $appointmentType'
        : '';
    return 'مرحباً $patientName،\n'
        'تم تأكيد حجز موعدك في عيادة $clinicName بنجاح ✅\n'
        '📅 $date\n'
        '🕐 الساعة $time\n'
        '👨‍⚕️ الدكتور $doctorName$type\n'
        'يرجى الحضور قبل الموعد بـ 10 دقائق.';
  }

  static String invoiceNotification({
    required String patientName,
    required String invoiceNumber,
    required double totalAmount,
    required double paidAmount,
    required double remaining,
    required String currencySymbol,
    required String clinicName,
    String? dueDate,
  }) {
    final due = dueDate != null ? '\n📆 تاريخ الاستحقاق: $dueDate' : '';
    return 'مرحباً $patientName،\n'
        'فاتورة من عيادة $clinicName 🧾\n'
        'رقم الفاتورة: $invoiceNumber\n'
        '💰 الإجمالي: $totalAmount $currencySymbol\n'
        '✅ المدفوع: $paidAmount $currencySymbol\n'
        '📌 المتبقي: $remaining $currencySymbol$due\n'
        'للاستفسار أو الدفع تواصل معنا.';
  }

  static String paymentReminder({
    required String patientName,
    required String invoiceNumber,
    required double remaining,
    required String currencySymbol,
    required String clinicName,
    String? dueDate,
  }) {
    final due = dueDate != null ? '\nتاريخ الاستحقاق: $dueDate' : '';
    return 'مرحباً $patientName،\n'
        'تذكير ودي من عيادة $clinicName بخصوص المبلغ المتبقي على فاتورتك.\n'
        'رقم الفاتورة: $invoiceNumber\n'
        'المبلغ المتبقي: $remaining $currencySymbol$due\n'
        'نرجو التواصل لتسوية المبلغ. شكراً لتفهمكم.';
  }
}
