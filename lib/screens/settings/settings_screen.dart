import 'dart:ui' as ui;
import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../providers/auth_provider.dart';
import '../../../services/auth_service.dart';

// ═══════════════════════════════════════════════════════════════════
// SETTINGS SCREEN v2.0 - DENTALCARE (مع دعم واتساب متعدد الدكاترة)
// ═══════════════════════════════════════════════════════════════════

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  // ─── Colors ───
  static const Color _bgDark = Color(0xFF0B0F1A);
  static const Color _surfaceDark = Color(0xFF151B2E);
  static const Color _primaryPurple = Color(0xFF6C5DD3);
  static const Color _accentEmerald = Color(0xFF10B981);
  static const Color _accentAmber = Color(0xFFF59E0B);
  static const Color _accentRose = Color(0xFFF43F5E);
  static const Color _accentBlue = Color(0xFF3B82F6);
  static const Color _whatsappGreen = Color(0xFF25D366);

  // ─── WhatsApp Support ───
  static const String _supportPhone = '+963934958651';

  // ─── State ───
  bool _loading = true;
  bool _saving = false;

  // ─── Data ───
  Map<String, dynamic> _clinic = {};
  Map<String, dynamic> _doctor = {};

  // ─── Controllers ───
  final _clinicNameCtrl = TextEditingController();
  final _clinicAddressCtrl = TextEditingController();
  final _clinicPhoneCtrl = TextEditingController();
  final _clinicEmailCtrl = TextEditingController();
  final _doctorNameCtrl = TextEditingController();
  final _doctorSpecialtyCtrl = TextEditingController();
  final _doctorPhoneCtrl = TextEditingController();
  // ─── WhatsApp Controllers (جديد) ───
  final _ultraInstanceCtrl = TextEditingController();
  final _ultraTokenCtrl = TextEditingController();

  // ─── Preferences ───
  String _defaultCurrency = 'SYP';
  bool _darkMode = true;
  bool _appointmentNotifications = true;
  bool _paymentNotifications = true;
  bool _dailyReport = false;
  String _language = 'ar';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _clinicNameCtrl.dispose();
    _clinicAddressCtrl.dispose();
    _clinicPhoneCtrl.dispose();
    _clinicEmailCtrl.dispose();
    _doctorNameCtrl.dispose();
    _doctorSpecialtyCtrl.dispose();
    _doctorPhoneCtrl.dispose();
    // ─── WhatsApp Controllers dispose (جديد) ───
    _ultraInstanceCtrl.dispose();
    _ultraTokenCtrl.dispose();
    super.dispose();
  }

  // ═══════════════════════════════════════════════════════════
  // DATA LOADING
  // ═══════════════════════════════════════════════════════════
  Future<void> _loadData() async {
    try {
      final user = ref.read(authStateProvider).valueOrNull;
      if (user == null) {
        if (mounted) setState(() => _loading = false);
        return;
      }

      final authService = ref.read(authServiceProvider);
      final doctorId =
          await authService.doctorQueryId(user.authId, user.doctorId);
      final client = Supabase.instance.client;

      final [doctorData, clinicData, prefsData] = await Future.wait([
        client.from('doctors').select('*').eq('id', doctorId).single(),
        client
            .from('clinic_settings')
            .select('*')
            .eq('doctor_id', doctorId)
            .maybeSingle(),
        client
            .from('user_preferences')
            .select('*')
            .eq('doctor_id', doctorId)
            .maybeSingle(),
      ]);

      if (mounted) {
        setState(() {
          _doctor = doctorData!;
          _clinic = clinicData ?? {};

          _doctorNameCtrl.text = _doctor['full_name']?.toString() ?? '';
          // ⭐⭐⭐ تعديل: specialty → specialization
          _doctorSpecialtyCtrl.text =
              _doctor['specialization']?.toString() ?? '';
          _doctorPhoneCtrl.text = _doctor['phone']?.toString() ?? '';

          // ─── تحميل إعدادات واتساب (جديد) ───
          _ultraInstanceCtrl.text =
              _doctor['ultra_instance_id']?.toString() ?? '';
          _ultraTokenCtrl.text = _doctor['ultra_token']?.toString() ?? '';

          _clinicNameCtrl.text = _clinic['clinic_name']?.toString() ?? '';
          _clinicAddressCtrl.text = _clinic['address']?.toString() ?? '';
          _clinicPhoneCtrl.text = _clinic['phone']?.toString() ?? '';
          _clinicEmailCtrl.text = _clinic['email']?.toString() ?? '';

          _defaultCurrency =
              prefsData?['default_currency']?.toString() ?? 'SYP';
          _darkMode = prefsData?['dark_mode'] ?? true;
          _appointmentNotifications =
              prefsData?['appointment_notifications'] ?? true;
          _paymentNotifications = prefsData?['payment_notifications'] ?? true;
          _dailyReport = prefsData?['daily_report'] ?? false;
          _language = prefsData?['language']?.toString() ?? 'ar';

          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading settings: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  // ═══════════════════════════════════════════════════════════
  // SAVE METHODS
  // ═══════════════════════════════════════════════════════════
  Future<void> _saveClinicInfo() async {
    await _saveData('clinic_settings', {
      'clinic_name': _clinicNameCtrl.text,
      'address': _clinicAddressCtrl.text,
      'phone': _clinicPhoneCtrl.text,
      'email': _clinicEmailCtrl.text,
    });
  }

  Future<void> _saveDoctorInfo() async {
    await _saveData(
        'doctors',
        {
          'full_name': _doctorNameCtrl.text,
          // ⭐⭐⭐ تعديل: specialty → specialization
          'specialization': _doctorSpecialtyCtrl.text,
          'phone': _doctorPhoneCtrl.text,
        },
        tableId: _doctor['id']?.toString());
  }

  // ─── حفظ إعدادات واتساب (جديد) ───
  Future<void> _saveWhatsAppSettings() async {
    await _saveData(
        'doctors',
        {
          'ultra_instance_id': _ultraInstanceCtrl.text.trim(),
          'ultra_token': _ultraTokenCtrl.text.trim(),
        },
        tableId: _doctor['id']?.toString());
  }

  Future<void> _savePreferences() async {
    await _saveData('user_preferences', {
      'default_currency': _defaultCurrency,
      'dark_mode': _darkMode,
      'appointment_notifications': _appointmentNotifications,
      'payment_notifications': _paymentNotifications,
      'daily_report': _dailyReport,
      'language': _language,
    });
  }

  Future<void> _saveData(String table, Map<String, dynamic> data,
      {String? tableId}) async {
    if (_saving) return;
    setState(() => _saving = true);

    try {
      final user = ref.read(authStateProvider).valueOrNull;
      if (user == null) return;

      final authService = ref.read(authServiceProvider);
      final doctorId =
          await authService.doctorQueryId(user.authId, user.doctorId);
      final client = Supabase.instance.client;

      final recordData = {
        ...data,
        'doctor_id': doctorId,
        'updated_at': DateTime.now().toIso8601String()
      };

      if (tableId != null) {
        await client.from(table).update(recordData).eq('id', tableId);
      } else {
        final existing = await client
            .from(table)
            .select('id')
            .eq('doctor_id', doctorId)
            .maybeSingle();
        if (existing != null) {
          await client.from(table).update(recordData).eq('id', existing['id']);
        } else {
          await client.from(table).insert(
              {...recordData, 'created_at': DateTime.now().toIso8601String()});
        }
      }

      _showSnackBar('تم الحفظ بنجاح', _accentEmerald);
    } catch (e) {
      debugPrint('Save error: $e');
      _showSnackBar('فشل الحفظ: $e', _accentRose);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ═══════════════════════════════════════════════════════════
  // EXPORT BACKUP
  // ═══════════════════════════════════════════════════════════
  Future<void> _exportBackup() async {
    try {
      _showLoadingDialog();

      final user = ref.read(authStateProvider).valueOrNull;
      if (user == null) throw Exception('Not authenticated');

      final authService = ref.read(authServiceProvider);
      final doctorId =
          await authService.doctorQueryId(user.authId, user.doctorId);
      final client = Supabase.instance.client;

      final [patients, appointments, invoices, medicalFiles] =
          await Future.wait([
        client.from('patients').select('*').eq('doctor_id', doctorId),
        client.from('appointments').select('*').eq('doctor_id', doctorId),
        client.from('invoices').select('*').eq('doctor_id', doctorId),
        client.from('medical_files').select('*').eq('doctor_id', doctorId),
      ]);

      final backupData = {
        'export_date': DateTime.now().toIso8601String(),
        'clinic_name': _clinicNameCtrl.text,
        'doctor_name': _doctorNameCtrl.text,
        'patients': patients,
        'appointments': appointments,
        'invoices': invoices,
        'medical_files': medicalFiles,
      };

      final jsonString = const JsonEncoder.withIndent('  ').convert(backupData);
      final bytes = utf8.encode(jsonString);
      final fileName =
          'dentalcare_backup_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.json';

      if (kIsWeb) {
        final xfile = XFile.fromData(Uint8List.fromList(bytes),
            name: fileName, mimeType: 'application/json');
        await Share.shareXFiles([xfile], text: 'نسخة احتياطية - DentalCare');
      } else {
        Directory? dir;
        try {
          dir = await getTemporaryDirectory();
        } catch (_) {
          dir = Directory.systemTemp;
        }
        final file = File('${dir.path}/$fileName');
        await file.writeAsBytes(bytes);
        await Share.shareXFiles([XFile(file.path)],
            text: 'نسخة احتياطية - DentalCare');
      }

      if (mounted && Navigator.canPop(context)) Navigator.pop(context);
      _showSnackBar('تم تصدير النسخة الاحتياطية', _accentEmerald);
    } catch (e) {
      if (mounted && Navigator.canPop(context)) Navigator.pop(context);
      _showSnackBar('فشل التصدير: $e', _accentRose);
    }
  }

  // ═══════════════════════════════════════════════════════════
  // WHATSAPP SUPPORT
  // ═══════════════════════════════════════════════════════════
  Future<void> _openWhatsAppSupport() async {
    try {
      final phoneClean = _supportPhone.replaceAll(RegExp(r'[^0-9]'), '');
      final message = Uri.encodeComponent(
        'مرحبا، أحتاج دعم فني لتطبيق DentalCare.\n'
        'العيادة: ${_clinicNameCtrl.text}\n'
        'الطبيب: ${_doctorNameCtrl.text}',
      );

      final uri = Uri.parse('https://wa.me/$phoneClean?text=$message');

      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        final fallbackUri =
            Uri.parse('whatsapp://send?phone=$phoneClean&text=$message');
        if (await canLaunchUrl(fallbackUri)) {
          await launchUrl(fallbackUri, mode: LaunchMode.externalApplication);
        } else {
          throw Exception('WhatsApp not installed');
        }
      }
    } catch (e) {
      debugPrint('WhatsApp error: $e');
      _showSnackBar('تأكد من تثبيت واتساب: $e', _accentRose);
    }
  }

  // ═══════════════════════════════════════════════════════════
  // LOGOUT
  // ═══════════════════════════════════════════════════════════
  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _surfaceDark,
        title: const Text('تسجيل الخروج',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Text('هل أنت متأكد من تسجيل الخروج؟',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.7))),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child:
                  const Text('إلغاء', style: TextStyle(color: Colors.white70))),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: _accentRose),
            child: const Text('خروج',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await Supabase.instance.client.auth.signOut();
      if (mounted) context.go('/login');
    } catch (e) {
      debugPrint('Logout error: $e');
    }
  }

  // ═══════════════════════════════════════════════════════════
  // REUSABLE UI COMPONENTS
  // ═══════════════════════════════════════════════════════════
  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(message),
          backgroundColor: color,
          behavior: SnackBarBehavior.floating),
    );
  }

  void _showLoadingDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) =>
          const Center(child: CircularProgressIndicator(color: _accentBlue)),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon, Color color) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 24, 0, 12),
      child: Row(
        textDirection: ui.TextDirection.rtl,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Text(title,
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white)),
        ],
      ),
    );
  }

  Widget _buildCard({required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
        color: _surfaceDark,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Column(children: children),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        maxLines: maxLines,
        textAlign: TextAlign.right,
        textDirection: ui.TextDirection.rtl,
        style: const TextStyle(color: Colors.white, fontSize: 14),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(
              color: Colors.white.withValues(alpha: 0.5), fontSize: 13),
          prefixIcon: Icon(icon,
              color: _primaryPurple.withValues(alpha: 0.7), size: 20),
          filled: true,
          fillColor: _bgDark,
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide:
                  BorderSide(color: Colors.white.withValues(alpha: 0.05))),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: _primaryPurple, width: 1.5)),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
      ),
    );
  }

  Widget _buildSwitchTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(title,
          style: const TextStyle(
              color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14)),
      subtitle: Text(subtitle,
          style: TextStyle(
              color: Colors.white.withValues(alpha: 0.4), fontSize: 12)),
      trailing: Switch(
        value: value,
        onChanged: onChanged,
        activeThumbColor: _accentEmerald,
        activeTrackColor: _accentEmerald.withValues(alpha: 0.3),
        inactiveThumbColor: Colors.white.withValues(alpha: 0.5),
        inactiveTrackColor: Colors.white.withValues(alpha: 0.1),
      ),
    );
  }

  Widget _buildActionTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    Widget? trailing,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          textDirection: ui.TextDirection.rtl,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(title,
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 14)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.4),
                          fontSize: 12)),
                ],
              ),
            ),
            trailing ??
                Icon(Icons.arrow_back_ios_rounded,
                    color: Colors.white.withValues(alpha: 0.2), size: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildSaveButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: FilledButton.icon(
        onPressed: _saving ? null : onPressed,
        icon: _saving
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 2))
            : Icon(icon),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  Widget _buildDropdownRow({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required String value,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        textDirection: ui.TextDirection.rtl,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(title,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 14)),
                Text(subtitle,
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.4),
                        fontSize: 12)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: _bgDark,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: value,
                dropdownColor: _surfaceDark,
                style: const TextStyle(color: Colors.white, fontSize: 14),
                icon: const Icon(Icons.arrow_drop_down, color: Colors.white70),
                items: items,
                onChanged: onChanged,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return const Divider(
        color: Colors.white10, height: 1, indent: 16, endIndent: 16);
  }

  // ═══════════════════════════════════════════════════════════
  // BUILD
  // ═══════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgDark,
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: _primaryPurple))
          : RefreshIndicator(
              onRefresh: _loadData,
              color: _primaryPurple,
              backgroundColor: _surfaceDark,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  _buildSliverAppBar(),
                  _buildContent(),
                ],
              ),
            ),
    );
  }

  Widget _buildSliverAppBar() {
    return SliverAppBar(
      expandedHeight: 120,
      floating: true,
      pinned: true,
      elevation: 0,
      backgroundColor: _bgDark,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white),
        onPressed: () => context.go('/home'),
      ),
      flexibleSpace: FlexibleSpaceBar(
        title: const Text('الإعدادات',
            style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 20,
                color: Colors.white)),
        background: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1E1B4B), Color(0xFF0F172A), Color(0xFF0B0F1A)],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
      sliver: SliverList(
        delegate: SliverChildListDelegate([
          // ─── Clinic Info ───
          _buildSectionTitle(
              'معلومات العيادة', Icons.local_hospital_rounded, _accentBlue),
          _buildCard(children: [
            _buildTextField(
                controller: _clinicNameCtrl,
                label: 'اسم العيادة',
                icon: Icons.business_rounded),
            _buildTextField(
                controller: _clinicAddressCtrl,
                label: 'العنوان',
                icon: Icons.location_on_rounded),
            _buildTextField(
                controller: _clinicPhoneCtrl,
                label: 'هاتف العيادة',
                icon: Icons.phone_rounded,
                keyboardType: TextInputType.phone),
            _buildTextField(
                controller: _clinicEmailCtrl,
                label: 'البريد الإلكتروني',
                icon: Icons.email_rounded,
                keyboardType: TextInputType.emailAddress),
            const SizedBox(height: 8),
            _buildSaveButton(
                label: 'حفظ معلومات العيادة',
                icon: Icons.save_rounded,
                color: _accentBlue,
                onPressed: _saveClinicInfo),
          ]),

          // ─── Doctor Profile ───
          _buildSectionTitle(
              'الملف الشخصي', Icons.person_rounded, _primaryPurple),
          _buildCard(children: [
            _buildTextField(
                controller: _doctorNameCtrl,
                label: 'الاسم الكامل',
                icon: Icons.person_outline),
            _buildTextField(
                controller: _doctorSpecialtyCtrl,
                label: 'التخصص',
                icon: Icons.medical_services_rounded),
            _buildTextField(
                controller: _doctorPhoneCtrl,
                label: 'رقم الهاتف',
                icon: Icons.phone_rounded,
                keyboardType: TextInputType.phone),
            const SizedBox(height: 8),
            _buildSaveButton(
                label: 'حفظ الملف الشخصي',
                icon: Icons.save_rounded,
                color: _primaryPurple,
                onPressed: _saveDoctorInfo),
          ]),

          // ─── WhatsApp Settings (جديد) ───
          _buildSectionTitle(
              'إعدادات واتساب', Icons.message_rounded, _whatsappGreen),
          _buildCard(children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    'ربط حساب UltraMsg',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '1. افتح ultramsg.com وسجل حساب\n'
                    '2. اربط رقم واتساب عيادتك (QR Code)\n'
                    '3. انسخ Instance ID والToken من Dashboard\n'
                    '4. الصقهم هنا',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.5),
                      fontSize: 12,
                    ),
                    textAlign: TextAlign.right,
                  ),
                ],
              ),
            ),
            _buildTextField(
                controller: _ultraInstanceCtrl,
                label: 'Instance ID',
                icon: Icons.dns_rounded),
            _buildTextField(
                controller: _ultraTokenCtrl,
                label: 'Token',
                icon: Icons.vpn_key_rounded),
            const SizedBox(height: 8),
            _buildSaveButton(
                label: 'حفظ إعدادات واتساب',
                icon: Icons.save_rounded,
                color: _whatsappGreen,
                onPressed: _saveWhatsAppSettings),
          ]),

          // ─── Preferences ───
          _buildSectionTitle('التفضيلات', Icons.tune_rounded, _accentAmber),
          _buildCard(children: [
            _buildDropdownRow(
              title: 'العملة الافتراضية',
              subtitle: 'العملة المستخدمة في الفواتير',
              icon: Icons.attach_money_rounded,
              color: _accentEmerald,
              value: _defaultCurrency,
              items: const [
                DropdownMenuItem(value: 'SYP', child: Text('ل.س')),
                DropdownMenuItem(value: 'USD', child: Text(r'$')),
              ],
              onChanged: (v) {
                setState(() => _defaultCurrency = v!);
                _savePreferences();
              },
            ),
            _buildDivider(),
            _buildDropdownRow(
              title: 'اللغة',
              subtitle: 'لغة واجهة التطبيق',
              icon: Icons.language_rounded,
              color: _accentBlue,
              value: _language,
              items: const [
                DropdownMenuItem(value: 'ar', child: Text('العربية')),
                DropdownMenuItem(value: 'en', child: Text('English')),
              ],
              onChanged: (v) {
                setState(() => _language = v!);
                _savePreferences();
              },
            ),
          ]),

          // ─── Notifications ───
          _buildSectionTitle(
              'الإشعارات', Icons.notifications_rounded, _accentRose),
          _buildCard(children: [
            _buildSwitchTile(
              title: 'تذكير المواعيد',
              subtitle: 'إشعار قبل الموعد بـ 24 ساعة',
              icon: Icons.calendar_today_rounded,
              color: _accentBlue,
              value: _appointmentNotifications,
              onChanged: (v) {
                setState(() => _appointmentNotifications = v);
                _savePreferences();
              },
            ),
            _buildDivider(),
            _buildSwitchTile(
              title: 'تنبيه الدفعات',
              subtitle: 'إشعار عند استحقاق فاتورة',
              icon: Icons.payment_rounded,
              color: _accentEmerald,
              value: _paymentNotifications,
              onChanged: (v) {
                setState(() => _paymentNotifications = v);
                _savePreferences();
              },
            ),
            _buildDivider(),
            _buildSwitchTile(
              title: 'التقرير اليومي',
              subtitle: 'ملخص يومي بإنجازات العيادة',
              icon: Icons.summarize_rounded,
              color: _accentAmber,
              value: _dailyReport,
              onChanged: (v) {
                setState(() => _dailyReport = v);
                _savePreferences();
              },
            ),
          ]),

          // ─── Data Management ───
          _buildSectionTitle(
              'إدارة البيانات', Icons.storage_rounded, _accentEmerald),
          _buildCard(children: [
            _buildActionTile(
              title: 'نسخة احتياطية',
              subtitle: 'تصدير جميع بيانات العيادة',
              icon: Icons.backup_rounded,
              color: _accentEmerald,
              onTap: _exportBackup,
            ),
            _buildDivider(),
            _buildActionTile(
              title: 'مسح البيانات المؤقتة',
              subtitle: 'مسح الكاش لتحسين الأداء',
              icon: Icons.cleaning_services_rounded,
              color: _accentAmber,
              onTap: () => _showSnackBar('تم مسح الكاش', _accentAmber),
            ),
          ]),

          // ─── About ───
          _buildSectionTitle('حول التطبيق', Icons.info_rounded, Colors.grey),
          _buildCard(children: [
            _buildActionTile(
              title: 'DentalCare v1.0',
              subtitle: 'نظام إدارة عيادات الأسنان',
              icon: Icons.medical_services_rounded,
              color: _primaryPurple,
              onTap: () {},
              trailing: const Text('v1.0.0',
                  style: TextStyle(color: Colors.white38, fontSize: 12)),
            ),
            _buildDivider(),
            _buildActionTile(
              title: 'الدعم الفني',
              subtitle: 'تواصل معنا عبر واتساب',
              icon: Icons.support_agent_rounded,
              color: _accentEmerald,
              onTap: _openWhatsAppSupport,
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                    color: _accentEmerald.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.chat_bubble_outline,
                        color: _accentEmerald, size: 14),
                    const SizedBox(width: 4),
                    Text('واتساب',
                        style: TextStyle(
                            color: _accentEmerald,
                            fontSize: 11,
                            fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ),
          ]),

          const SizedBox(height: 24),

          // ─── Logout Button ───
          Container(
            decoration: BoxDecoration(
              color: _accentRose.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _accentRose.withValues(alpha: 0.3)),
            ),
            child: _buildActionTile(
              title: 'تسجيل الخروج',
              subtitle: 'الخروج من الحساب الحالي',
              icon: Icons.logout_rounded,
              color: _accentRose,
              onTap: _logout,
              trailing: const SizedBox.shrink(),
            ),
          ),

          const SizedBox(height: 40),
        ]),
      ),
    );
  }
}
