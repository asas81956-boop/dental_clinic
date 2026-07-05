import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import '../../providers/auth_provider.dart';
import '../../services/clinic_message_templates.dart';
import '../../widgets/communication_bottom_sheet.dart';
import 'appointments_history_screen.dart';

class AppointmentsScreen extends ConsumerStatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  ConsumerState<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends ConsumerState<AppointmentsScreen> {
  List<Map<String, dynamic>> _allAppointments = [];
  List<Map<String, dynamic>> _patients = [];
  DateTime _selectedDate = DateTime.now();
  bool _loading = true;
  bool _isDarkMode = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<String?> _resolveDoctorId() async {
    final user = ref.read(authStateProvider).valueOrNull;
    if (user == null) return null;
    return ref.read(authServiceProvider).doctorQueryId(
          user.authId,
          user.doctorId,
        );
  }

  bool _isSameDay(DateTime a, DateTime b) {
    final localA = a.toLocal();
    final localB = b.toLocal();
    return localA.year == localB.year &&
        localA.month == localB.month &&
        localA.day == localB.day;
  }

  Future<void> _load() async {
    if (!mounted) return;
    try {
      final doctorId = await _resolveDoctorId();
      if (doctorId == null || !mounted) return;

      final client = Supabase.instance.client;
      final startOfYesterday = DateTime.now()
          .subtract(const Duration(days: 1))
          .copyWith(hour: 0, minute: 0, second: 0, millisecond: 0);

      final results = await Future.wait([
        client
            .from('appointments')
            .select('*, patients(first_name, last_name, phone)')
            .eq('doctor_id', doctorId)
            .gte('appointment_date', startOfYesterday.toIso8601String())
            .order('appointment_date', ascending: true),
        client
            .from('patients')
            .select('id, first_name, last_name, phone')
            .eq('doctor_id', doctorId),
      ]);

      if (mounted) {
        setState(() {
          _allAppointments = List<Map<String, dynamic>>.from(results[0]);
          _patients = List<Map<String, dynamic>>.from(results[1]);
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading appointments: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<Map<String, dynamic>?> _insertAppointment({
    required String doctorId,
    required String patientId,
    required DateTime dateTime,
    required String appointmentType,
    required String notes,
  }) async {
    final client = Supabase.instance.client;
    final data = {
      'doctor_id': doctorId,
      'patient_id': patientId,
      'appointment_date': dateTime.toIso8601String(),
      'status': 'scheduled',
      'appointment_type': appointmentType,
      'duration_minutes': 30,
      'reminder_sent': false,
      'related_id': null,
      if (notes.isNotEmpty) 'notes': notes,
    };

    try {
      final result = await client
          .from('appointments')
          .insert(data)
          .select('*, patients(first_name, last_name, phone)')
          .single();
      return Map<String, dynamic>.from(result);
    } catch (e) {
      debugPrint('Insert error: $e');
      rethrow;
    }
  }

  Future<void> _updateStatus(String appointmentId, String newStatus) async {
    try {
      final client = Supabase.instance.client;

      await client
          .from('appointments')
          .update({'status': newStatus}).eq('id', appointmentId);

      if (mounted) {
        setState(() {
          final index = _allAppointments
              .indexWhere((element) => element['id'] == appointmentId);
          if (index != -1) {
            _allAppointments[index]['status'] = newStatus;
          }
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('تم تحديث حالة الموعد بنجاح',
                textAlign: TextAlign.center),
            backgroundColor: Colors.green.shade600,
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error updating status: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('فشل تحديث الحالة: $e'),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    }
  }

  String? _getPatientPhone(Map<String, dynamic> appointment) {
    if (appointment['patients'] != null) {
      final phone = appointment['patients']['phone']?.toString();
      if (phone != null && phone.isNotEmpty) return phone;
    }
    final p = _patients.firstWhere(
      (x) => x['id'] == appointment['patient_id'],
      orElse: () => {},
    );
    final phone = p['phone']?.toString();
    return (phone != null && phone.isNotEmpty) ? phone : null;
  }

  String? _getPatientEmail(Map<String, dynamic> appointment) {
    if (appointment['patients'] != null) {
      final email = appointment['patients']['email']?.toString();
      if (email != null && email.isNotEmpty) return email;
    }
    final p = _patients.firstWhere(
      (x) => x['id'] == appointment['patient_id'],
      orElse: () => {},
    );
    final email = p['email']?.toString();
    return (email != null && email.isNotEmpty) ? email : null;
  }

  Future<void> _markReminderSent(String appointmentId) async {
    try {
      await Supabase.instance.client
          .from('appointments')
          .update({'reminder_sent': true}).eq('id', appointmentId);
      final index =
          _allAppointments.indexWhere((a) => a['id'] == appointmentId);
      if (index != -1) _allAppointments[index]['reminder_sent'] = true;
    } catch (e) {
      debugPrint('Failed to update reminder status: $e');
    }
  }

  Future<void> _sendAppointmentMessage(
    Map<String, dynamic> appointment, {
    required bool isConfirmation,
  }) async {
    final dateStr =
        appointment['appointment_date'] ?? appointment['appointment_time'];
    if (dateStr == null) return;

    final appTime = DateTime.parse(dateStr.toString());
    final user = ref.read(authStateProvider).valueOrNull;
    final patientName = _getPatientName(appointment['patient_id']?.toString());
    final clinicName = user?.clinicName ?? 'العيادة';
    final doctorName = user?.fullName ?? 'الطبيب';
    final type = appointment['appointment_type']?.toString();

    final message = isConfirmation
        ? ClinicMessageTemplates.appointmentConfirmation(
            patientName: patientName,
            appointmentDate: appTime,
            doctorName: doctorName,
            clinicName: clinicName,
            appointmentType: type,
          )
        : ClinicMessageTemplates.appointmentReminder(
            patientName: patientName,
            appointmentDate: appTime,
            doctorName: doctorName,
            clinicName: clinicName,
            appointmentType: type,
          );

    await showCommunicationBottomSheet(
      context,
      title: isConfirmation ? 'تأكيد الموعد' : 'تذكير بالموعد',
      message: message,
      phone: _getPatientPhone(appointment),
      email: _getPatientEmail(appointment),
      emailSubject: isConfirmation
          ? 'تأكيد موعد - $clinicName'
          : 'تذكير بموعد - $clinicName',
    );

    if (!isConfirmation) {
      await _markReminderSent(appointment['id'].toString());
    }
  }

  Future<void> _sendBulkReminders() async {
    final now = DateTime.now();
    final upcoming = _dayAppointments.where((a) {
      final status = a['status']?.toString() ?? '';
      if (status == 'completed' || status == 'cancelled') return false;
      final dateStr = a['appointment_date'] ?? a['appointment_time'];
      if (dateStr == null) return false;
      final dt = DateTime.parse(dateStr.toString());
      return dt.isAfter(now);
    }).toList();

    if (upcoming.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('لا توجد مواعيد قادمة اليوم لإرسال تذكير',
              textAlign: TextAlign.center),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final choice = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إرسال تذكيرات'),
        content: Text(
          'إرسال تذكير لـ ${upcoming.length} موعد قادم اليوم؟\n'
          'سيتم فتح قناة التواصل لكل موعد على حدة.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('متابعة'),
          ),
        ],
      ),
    );

    if (choice != true || !mounted) return;

    for (final app in upcoming) {
      if (!mounted) break;
      await _sendAppointmentMessage(app, isConfirmation: false);
    }
  }

  Future<void> _offerConfirmationAfterBooking(
    Map<String, dynamic> appointmentData,
  ) async {
    final phone = _getPatientPhone(appointmentData);
    final email = _getPatientEmail(appointmentData);
    if (phone == null && email == null) return;

    final send = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إرسال تأكيد للمريض؟'),
        content: const Text(
          'هل تريد إرسال رسالة تأكيد الموعد عبر واتساب أو SMS أو البريد؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('لاحقاً'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('إرسال'),
          ),
        ],
      ),
    );

    if (send == true && mounted) {
      await _sendAppointmentMessage(appointmentData, isConfirmation: true);
    }
  }

  List<Map<String, dynamic>> get _dayAppointments {
    return _allAppointments.where((a) {
      final dateStr = a['appointment_date'] ?? a['appointment_time'];
      if (dateStr == null) return false;
      final date = DateTime.parse(dateStr.toString());
      return _isSameDay(date, _selectedDate);
    }).toList()
      ..sort((a, b) {
        final dateA = a['appointment_date'] ?? a['appointment_time'] ?? '';
        final dateB = b['appointment_date'] ?? b['appointment_time'] ?? '';
        return dateA.toString().compareTo(dateB.toString());
      });
  }

  String _getPatientName(String? id) {
    final p = _patients.firstWhere((x) => x['id'] == id, orElse: () => {});
    if (p.isEmpty) return 'مريض غير معروف';
    return "${p['first_name'] ?? ''} ${p['last_name'] ?? ''}".trim();
  }

  Future<void> _add() async {
    if (_patients.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('أضف مريضاً أولاً قبل حجز موعد',
              textAlign: TextAlign.center),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final doctorId = await _resolveDoctorId();
    if (doctorId == null || !mounted) return;

    String? selectedPatientId;
    DateTime pickedDate = _selectedDate;
    TimeOfDay pickedTime = TimeOfDay.now();
    String appointmentType = 'فحص عام';
    final notesController = TextEditingController();

    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (sheetCtx) => StatefulBuilder(
          builder: (sheetCtx, setS) => Material(
            color: _isDarkMode ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            child: Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(sheetCtx).viewInsets.bottom + 24,
                left: 24,
                right: 24,
                top: 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'حجز موعد جديد',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: _isDarkMode ? Colors.white : Colors.black,
                    ),
                  ),
                  const SizedBox(height: 20),
                  DropdownButtonFormField<String>(
                    decoration: InputDecoration(
                      labelText: 'اختر المريض',
                      labelStyle: TextStyle(
                        color: _isDarkMode
                            ? Colors.grey.shade400
                            : Colors.grey.shade700,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                        borderSide: BorderSide(
                          color: _isDarkMode
                              ? Colors.grey.shade700
                              : Colors.grey.shade300,
                        ),
                      ),
                    ),
                    style: TextStyle(
                      color: _isDarkMode ? Colors.white : Colors.black,
                    ),
                    dropdownColor:
                        _isDarkMode ? const Color(0xFF1E293B) : Colors.white,
                    items: _patients
                        .map(
                          (p) => DropdownMenuItem(
                            value: p['id'] as String,
                            child: Text(
                              "${p['first_name']} ${p['last_name']}",
                              style: TextStyle(
                                color:
                                    _isDarkMode ? Colors.white : Colors.black,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setS(() => selectedPatientId = v),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: appointmentType,
                    decoration: InputDecoration(
                      labelText: 'نوع الموعد',
                      labelStyle: TextStyle(
                        color: _isDarkMode
                            ? Colors.grey.shade400
                            : Colors.grey.shade700,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                        borderSide: BorderSide(
                          color: _isDarkMode
                              ? Colors.grey.shade700
                              : Colors.grey.shade300,
                        ),
                      ),
                    ),
                    style: TextStyle(
                      color: _isDarkMode ? Colors.white : Colors.black,
                    ),
                    dropdownColor:
                        _isDarkMode ? const Color(0xFF1E293B) : Colors.white,
                    items: [
                      'فحص عام',
                      'تنظيف',
                      'خلع',
                      'حشوة',
                      'تقويم',
                      'زراعة',
                      'تبييض',
                    ]
                        .map((t) => DropdownMenuItem(
                              value: t,
                              child: Text(
                                t,
                                style: TextStyle(
                                  color:
                                      _isDarkMode ? Colors.white : Colors.black,
                                ),
                              ),
                            ))
                        .toList(),
                    onChanged: (v) => setS(() => appointmentType = v!),
                  ),
                  const SizedBox(height: 12),
                  Material(
                    color: _isDarkMode
                        ? const Color(0xFF334155)
                        : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(15),
                    child: ListTile(
                      title: Text(
                        'التاريخ: ${DateFormat("yyyy-MM-dd").format(pickedDate)}',
                        style: TextStyle(
                          color: _isDarkMode ? Colors.white : Colors.black,
                        ),
                      ),
                      trailing: Icon(
                        Icons.calendar_today,
                        color: _isDarkMode
                            ? Colors.grey.shade400
                            : Colors.grey.shade700,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      onTap: () async {
                        final d = await showDatePicker(
                          context: sheetCtx,
                          initialDate: pickedDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2100),
                        );
                        if (d != null) setS(() => pickedDate = d);
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  Material(
                    color: _isDarkMode
                        ? const Color(0xFF334155)
                        : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(15),
                    child: ListTile(
                      title: Text(
                        'الوقت: ${pickedTime.format(sheetCtx)}',
                        style: TextStyle(
                          color: _isDarkMode ? Colors.white : Colors.black,
                        ),
                      ),
                      trailing: Icon(
                        Icons.access_time,
                        color: _isDarkMode
                            ? Colors.grey.shade400
                            : Colors.grey.shade700,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      onTap: () async {
                        final t = await showTimePicker(
                          context: sheetCtx,
                          initialTime: pickedTime,
                        );
                        if (t != null) setS(() => pickedTime = t);
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: notesController,
                    style: TextStyle(
                      color: _isDarkMode ? Colors.white : Colors.black,
                    ),
                    decoration: InputDecoration(
                      labelText: 'ملاحظات (اختياري)',
                      labelStyle: TextStyle(
                        color: _isDarkMode
                            ? Colors.grey.shade400
                            : Colors.grey.shade700,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                        borderSide: BorderSide(
                          color: _isDarkMode
                              ? Colors.grey.shade700
                              : Colors.grey.shade300,
                        ),
                      ),
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    onPressed: selectedPatientId == null
                        ? null
                        : () async {
                            try {
                              final finalDateTime = DateTime(
                                pickedDate.year,
                                pickedDate.month,
                                pickedDate.day,
                                pickedTime.hour,
                                pickedTime.minute,
                              );

                              final newAppointment = await _insertAppointment(
                                doctorId: doctorId,
                                patientId: selectedPatientId!,
                                dateTime: finalDateTime,
                                appointmentType: appointmentType,
                                notes: notesController.text.trim(),
                              );

                              if (!mounted) return;
                              Navigator.pop(sheetCtx);

                              setState(() {
                                _selectedDate = DateTime(
                                  pickedDate.year,
                                  pickedDate.month,
                                  pickedDate.day,
                                );
                                if (newAppointment != null) {
                                  _allAppointments.add(newAppointment);
                                  _allAppointments.sort((a, b) {
                                    final dateA = a['appointment_date'] ??
                                        a['appointment_time'] ??
                                        '';
                                    final dateB = b['appointment_date'] ??
                                        b['appointment_time'] ??
                                        '';
                                    return dateA
                                        .toString()
                                        .compareTo(dateB.toString());
                                  });
                                }
                              });

                              await _load();

                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'تم حجز الموعد ${DateFormat("yyyy-MM-dd HH:mm").format(finalDateTime)}',
                                    textAlign: TextAlign.center,
                                  ),
                                  backgroundColor: Colors.green.shade600,
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );

                              if (newAppointment != null) {
                                await _offerConfirmationAfterBooking(
                                    newAppointment);
                              }
                            } catch (e) {
                              debugPrint('Save Error: $e');
                              if (sheetCtx.mounted) {
                                ScaffoldMessenger.of(sheetCtx).showSnackBar(
                                  SnackBar(
                                    content: Text('خطأ في الحجز: $e'),
                                    backgroundColor: Colors.red,
                                  ),
                                );
                              }
                            }
                          },
                    child: const Text(
                      'تأكيد الحجز',
                      style: TextStyle(fontSize: 16),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } finally {
      notesController.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final dayApps = _dayAppointments;
    final completedCount =
        dayApps.where((a) => a['status'] == 'completed').length;
    final pendingCount = dayApps
        .where((a) => a['status'] == 'scheduled' || a['status'] == 'pending')
        .length;

    final bgColor =
        _isDarkMode ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final cardColor = _isDarkMode ? const Color(0xFF1E293B) : Colors.white;
    final textColor = _isDarkMode ? Colors.white : Colors.black;
    final subTextColor =
        _isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: const Text('جدول المواعيد'),
        centerTitle: true,
        elevation: 0,
        backgroundColor: cardColor,
        foregroundColor: textColor,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: Icon(
              _isDarkMode ? Icons.light_mode : Icons.dark_mode,
              color: _isDarkMode ? Colors.amber : Colors.grey.shade700,
            ),
            tooltip: _isDarkMode ? 'الوضع النهاري' : 'الوضع الليلي',
            onPressed: () {
              setState(() {
                _isDarkMode = !_isDarkMode;
              });
            },
          ),
          IconButton(
            icon: Icon(Icons.notifications_active_outlined, color: textColor),
            tooltip: 'إرسال تذكيرات اليوم',
            onPressed: _sendBulkReminders,
          ),
          IconButton(
            icon: Icon(Icons.history, color: textColor),
            tooltip: 'سجل المواعيد',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const AppointmentsHistoryScreen(),
                ),
              );
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        backgroundColor: Colors.blue,
        label: const Text('موعد جديد'),
        icon: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          // ─── اختيار التاريخ ───
          Container(
            padding: const EdgeInsets.all(16),
            color: cardColor,
            child: Column(
              children: [
                InkWell(
                  onTap: () async {
                    final d = await showDatePicker(
                        context: context,
                        initialDate: _selectedDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100));
                    if (d != null) setState(() => _selectedDate = d);
                  },
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.calendar_month, color: Colors.blue),
                      const SizedBox(width: 10),
                      Text(
                        DateFormat('EEEE, yyyy-MM-dd', 'ar')
                            .format(_selectedDate),
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: textColor),
                      ),
                      Icon(Icons.arrow_drop_down, color: subTextColor),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // إحصائيات يومية سريعة
                Row(
                  children: [
                    _buildDayStat(
                        'الكل', dayApps.length.toString(), Colors.blue),
                    _buildDayStat(
                        'مجدول', pendingCount.toString(), Colors.orange),
                    _buildDayStat(
                        'مكتمل', completedCount.toString(), Colors.green),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: dayApps.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.event_available,
                                    size: 64, color: subTextColor),
                                const SizedBox(height: 16),
                                Text(
                                  'لا توجد مواعيد لهذا اليوم',
                                  style: TextStyle(
                                      color: subTextColor, fontSize: 16),
                                ),
                              ],
                            ),
                          )
                        : ListView.builder(
                            itemCount: dayApps.length,
                            padding: const EdgeInsets.only(bottom: 80),
                            itemBuilder: (_, i) {
                              final a = dayApps[i];
                              final dateStr = a['appointment_date'] ??
                                  a['appointment_time'];
                              final dt = DateTime.parse(dateStr.toString());
                              final isPast = dt.isBefore(DateTime.now());

                              final reminderSent = a['reminder_sent'] == true;

                              return Card(
                                margin: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 8),
                                elevation: isPast ? 0 : 2,
                                color: cardColor,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(15)),
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 8),
                                  leading: Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                        color: isPast
                                            ? (_isDarkMode
                                                ? Colors.grey.shade800
                                                : Colors.grey.shade100)
                                            : (_isDarkMode
                                                ? Colors.blue.shade900
                                                    .withValues(alpha: 0.3)
                                                : Colors.blue.shade50),
                                        borderRadius:
                                            BorderRadius.circular(12)),
                                    child: Text(
                                      DateFormat('HH:mm').format(dt),
                                      style: TextStyle(
                                          color: isPast
                                              ? subTextColor
                                              : Colors.blue,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14),
                                    ),
                                  ),
                                  title: Text(
                                      _getPatientName(
                                          a['patient_id']?.toString()),
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                          color: textColor)),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          a['appointment_type'] ?? 'استشارة',
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: subTextColor,
                                          ),
                                        ),
                                        if (reminderSent)
                                          Padding(
                                            padding:
                                                const EdgeInsets.only(top: 4),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Icons.check_circle,
                                                    size: 12,
                                                    color:
                                                        Colors.green.shade600),
                                                const SizedBox(width: 4),
                                                Text(
                                                  'تم إرسال التذكير',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    color:
                                                        Colors.green.shade600,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: Icon(Icons.send_outlined,
                                            color: Colors.teal.shade700),
                                        tooltip: 'إرسال تذكير / تأكيد',
                                        onPressed: () =>
                                            _sendAppointmentMessage(
                                          a,
                                          isConfirmation: false,
                                        ),
                                      ),
                                      _buildStatusDropdown(
                                          a['id'].toString(), a['status']),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildDayStat(String label, String value, Color color) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(value,
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.bold, color: color)),
            Text(label,
                style: TextStyle(
                    fontSize: 11, color: color.withValues(alpha: 0.8))),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusDropdown(String appointmentId, String? currentStatus) {
    Color color = Colors.orange;
    String text = 'منتظر';

    if (currentStatus == 'completed' || currentStatus == 'تم') {
      color = Colors.green;
      text = 'تم';
    } else if (currentStatus == 'active' || currentStatus == 'in_progress') {
      color = Colors.blue;
      text = 'حالياً';
    } else if (currentStatus == 'cancelled' || currentStatus == 'ملغى') {
      color = Colors.red;
      text = 'ملغى';
    } else if (currentStatus == 'scheduled') {
      color = Colors.orange;
      text = 'مجدول';
    }

    return PopupMenuButton<String>(
      onSelected: (String nextStatus) =>
          _updateStatus(appointmentId, nextStatus),
      itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
        const PopupMenuItem<String>(
          value: 'scheduled',
          child: Row(
            children: [
              Icon(Icons.schedule, color: Colors.orange, size: 18),
              SizedBox(width: 8),
              Text('مجدول'),
            ],
          ),
        ),
        const PopupMenuItem<String>(
          value: 'in_progress',
          child: Row(
            children: [
              Icon(Icons.directions_walk, color: Colors.blue, size: 18),
              SizedBox(width: 8),
              Text('دخل العيادة'),
            ],
          ),
        ),
        const PopupMenuItem<String>(
          value: 'completed',
          child: Row(
            children: [
              Icon(Icons.check_circle, color: Colors.green, size: 18),
              SizedBox(width: 8),
              Text('اكتمل'),
            ],
          ),
        ),
        const PopupMenuItem<String>(
          value: 'cancelled',
          child: Row(
            children: [
              Icon(Icons.cancel, color: Colors.red, size: 18),
              SizedBox(width: 8),
              Text('إلغاء'),
            ],
          ),
        ),
      ],
      child: Chip(
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold)),
            const SizedBox(width: 4),
            const Icon(Icons.arrow_drop_down, color: Colors.white, size: 14),
          ],
        ),
        backgroundColor: color,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
      ),
    );
  }
}
