import 'package:supabase_flutter/supabase_flutter.dart';

class WhatsAppService {
  final _supabase = Supabase.instance.client;

  /// إرسال رسالة (يدوي أو تلقائي)
  Future<bool> sendMessage({
    required String phone,
    required String message,
    required String instanceId, // ← جديد: Instance ID تبع الدكتور
    required String token, // ← جديد: Token تبع الدكتور
  }) async {
    try {
      final response = await _supabase.functions.invoke(
        'send-whatsapp',
        body: {
          'to': phone,
          'message': message,
          'instance_id': instanceId, // ← نرسل مع الطلب
          'token': token, // ← نرسل مع الطلب
        },
      );

      return response.data['success'] == true;
    } catch (e) {
      print('WhatsApp Error: $e');
      return false;
    }
  }

  /// إرسال تذكير موعد
  Future<bool> sendAppointmentReminder({
    required String phone,
    required String patientName,
    required DateTime appointmentTime,
    required String instanceId, // ← جديد
    required String token, // ← جديد
  }) async {
    final formattedTime = '${appointmentTime.day}/${appointmentTime.month} '
        'الساعة ${appointmentTime.hour}:${appointmentTime.minute.toString().padLeft(2, '0')}';

    final message = 'مرحباً $patientName،\n'
        'نذكرك بموعدك في عيادة DentalCare يوم $formattedTime.\n'
        'نرجو الحضور في الموعد.';

    return sendMessage(
      phone: phone,
      message: message,
      instanceId: instanceId,
      token: token,
    );
  }

  /// إرسال فاتورة
  Future<bool> sendInvoice({
    required String phone,
    required String patientName,
    required double amount,
    required String invoiceId,
    required String instanceId, // ← جديد
    required String token, // ← جديد
  }) async {
    final message = 'مرحباً $patientName،\n'
        'فاتورتك رقم: $invoiceId\n'
        'المبلغ المستحق: ${amount.toStringAsFixed(2)} ل.س\n'
        'شكراً لثقتكم بعيادة DentalCare.';

    return sendMessage(
      phone: phone,
      message: message,
      instanceId: instanceId,
      token: token,
    );
  }
}
