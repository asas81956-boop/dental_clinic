import 'package:flutter/material.dart';
import '../services/patient_communication_service.dart';

/// ورقة سفلية لاختيار قناة التواصل مع المريض
Future<void> showCommunicationBottomSheet(
  BuildContext context, {
  required String title,
  required String message,
  String? phone,
  String? email,
  String? emailSubject,
}) async {
  final hasPhone = phone != null && phone.trim().isNotEmpty;
  final hasEmail = email != null && email.trim().isNotEmpty;

  if (!hasPhone && !hasEmail) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'لا يوجد رقم هاتف أو بريد للمريض',
          textAlign: TextAlign.center,
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
    return;
  }

  await showModalBottomSheet<void>(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'اختر طريقة الإرسال',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 20),
            if (hasPhone) ...[
              _ChannelTile(
                icon: Icons.chat,
                color: const Color(0xFF25D366),
                label: 'واتساب',
                subtitle: phone!,
                onTap: () async {
                  Navigator.pop(ctx);
                  final ok = await PatientCommunicationService.sendWhatsApp(
                    phone: phone,
                    message: message,
                  );
                  if (context.mounted) {
                    PatientCommunicationService.showResultSnackBar(
                      context,
                      ok,
                      channel: 'واتساب',
                    );
                  }
                },
              ),
              const SizedBox(height: 8),
              _ChannelTile(
                icon: Icons.sms_outlined,
                color: Colors.blue,
                label: 'رسالة SMS',
                subtitle: phone,
                onTap: () async {
                  Navigator.pop(ctx);
                  final ok = await PatientCommunicationService.sendSms(
                    phone: phone,
                    message: message,
                  );
                  if (context.mounted) {
                    PatientCommunicationService.showResultSnackBar(
                      context,
                      ok,
                      channel: 'الرسائل',
                    );
                  }
                },
              ),
              const SizedBox(height: 8),
              _ChannelTile(
                icon: Icons.phone_outlined,
                color: Colors.teal,
                label: 'اتصال هاتفي',
                subtitle: phone,
                onTap: () async {
                  Navigator.pop(ctx);
                  final ok = await PatientCommunicationService.callPhone(
                    phone: phone,
                  );
                  if (context.mounted) {
                    PatientCommunicationService.showResultSnackBar(
                      context,
                      ok,
                      channel: 'الهاتف',
                    );
                  }
                },
              ),
            ],
            if (hasEmail || hasPhone) ...[
              const SizedBox(height: 8),
              _ChannelTile(
                icon: Icons.email_outlined,
                color: Colors.orange,
                label: 'بريد إلكتروني',
                subtitle: hasEmail ? email! : 'إدخال البريد يدوياً',
                onTap: () async {
                  Navigator.pop(ctx);
                  String? targetEmail = hasEmail ? email : null;
                  if (targetEmail == null && context.mounted) {
                    targetEmail =
                        await PatientCommunicationService.promptForEmail(context);
                  }
                  if (targetEmail == null || !context.mounted) return;
                  final ok = await PatientCommunicationService.sendEmail(
                    email: targetEmail,
                    subject: emailSubject ?? title,
                    body: message,
                  );
                  if (context.mounted) {
                    PatientCommunicationService.showResultSnackBar(
                      context,
                      ok,
                      channel: 'البريد',
                    );
                  }
                },
              ),
            ],
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ChannelTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  const _ChannelTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_left, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }
}
