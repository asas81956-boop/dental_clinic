import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// إرسال واتساب / SMS / إيميل / اتصال للمرضى
class PatientCommunicationService {
  static const String defaultCountryCode = '963';

  /// تنسيق رقم الهاتف لروابط wa.me (سوريا افتراضياً)
  static String normalizePhone(String phone) {
    var p = phone.replaceAll(RegExp(r'[^\d+]'), '');
    if (p.startsWith('+')) p = p.substring(1);
    if (p.startsWith('00')) p = p.substring(2);
    if (p.startsWith('0')) p = '$defaultCountryCode${p.substring(1)}';
    if (p.length <= 10 && !p.startsWith(defaultCountryCode)) {
      p = '$defaultCountryCode$p';
    }
    return p;
  }

  static Future<bool> sendWhatsApp({
    required String phone,
    required String message,
  }) async {
    final normalized = normalizePhone(phone);
    final uri = Uri.parse(
      'https://wa.me/$normalized?text=${Uri.encodeComponent(message)}',
    );
    if (await canLaunchUrl(uri)) {
      return launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    final fallback = Uri.parse(
      'whatsapp://send?phone=$normalized&text=${Uri.encodeComponent(message)}',
    );
    if (await canLaunchUrl(fallback)) {
      return launchUrl(fallback, mode: LaunchMode.externalApplication);
    }
    return false;
  }

  static Future<bool> sendSms({
    required String phone,
    required String message,
  }) async {
    final normalized = normalizePhone(phone);
    final uri = Uri.parse(
      'sms:$normalized?body=${Uri.encodeComponent(message)}',
    );
    if (await canLaunchUrl(uri)) {
      return launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    return false;
  }

  static Future<bool> sendEmail({
    required String email,
    required String subject,
    required String body,
  }) async {
    final uri = Uri(
      scheme: 'mailto',
      path: email,
      query: _encodeQuery({
        'subject': subject,
        'body': body,
      }),
    );
    if (await canLaunchUrl(uri)) {
      return launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    return false;
  }

  static Future<bool> callPhone({required String phone}) async {
    final normalized = normalizePhone(phone);
    final uri = Uri.parse('tel:+$normalized');
    if (await canLaunchUrl(uri)) {
      return launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    return false;
  }

  static String? _encodeQuery(Map<String, String> params) {
    return params.entries
        .map((e) =>
            '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}')
        .join('&');
  }

  /// يطلب البريد من المستخدم إذا لم يكن متوفراً
  static Future<String?> promptForEmail(BuildContext context) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('البريد الإلكتروني'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            hintText: 'patient@email.com',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              final email = controller.text.trim();
              if (email.contains('@')) Navigator.pop(ctx, email);
            },
            child: const Text('إرسال'),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  static void showResultSnackBar(BuildContext context, bool success,
      {String? channel}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'تم فتح ${channel ?? 'التطبيق'} بنجاح'
              : 'تعذّر فتح ${channel ?? 'التطبيق'}. تأكد من تثبيته.',
          textAlign: TextAlign.center,
        ),
        backgroundColor: success ? Colors.green.shade600 : Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }
}
