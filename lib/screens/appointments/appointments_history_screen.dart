import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import '../../providers/auth_provider.dart';

class AppointmentsHistoryScreen extends ConsumerStatefulWidget {
  const AppointmentsHistoryScreen({super.key});

  @override
  ConsumerState<AppointmentsHistoryScreen> createState() =>
      _AppointmentsHistoryScreenState();
}

class _AppointmentsHistoryScreenState
    extends ConsumerState<AppointmentsHistoryScreen> {
  List<Map<String, dynamic>> _allAppointments = [];
  List<Map<String, dynamic>> _patients = [];
  List<Map<String, dynamic>> _filteredAppointments = [];
  bool _loading = true;
  bool _isDarkMode = false;

  // فلاتر البحث
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _statusFilter;
  DateTime? _dateFrom;
  DateTime? _dateTo;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final user = ref.read(authStateProvider).valueOrNull;
      if (user == null) return;

      final client = Supabase.instance.client;

      final results = await Future.wait([
        client
            .from('appointments')
            .select('*, patients(first_name, last_name, phone)')
            .eq('doctor_id', user.doctorId as String)
            .order('appointment_date', ascending: false),
        client
            .from('patients')
            .select('id, first_name, last_name, phone')
            .eq('doctor_id', user.doctorId as String)
      ]);

      if (mounted) {
        setState(() {
          _allAppointments = List<Map<String, dynamic>>.from(results[0]);
          _patients = List<Map<String, dynamic>>.from(results[1]);
          _applyFilters();
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading history: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  void _applyFilters() {
    _filteredAppointments = _allAppointments.where((a) {
      // بحث حسب اسم المريض أو نوع الموعد
      if (_searchQuery.isNotEmpty) {
        final patientName =
            _getPatientName(a['patient_id']?.toString()).toLowerCase();
        final type = (a['appointment_type'] ?? '').toString().toLowerCase();
        final query = _searchQuery.toLowerCase();
        if (!patientName.contains(query) && !type.contains(query)) return false;
      }

      // فلترة حسب الحالة
      if (_statusFilter != null && _statusFilter!.isNotEmpty) {
        if (a['status'] != _statusFilter) return false;
      }

      // فلترة حسب التاريخ
      final dateStr = a['appointment_date'] ?? a['appointment_time'];
      if (dateStr != null) {
        final date = DateTime.parse(dateStr.toString());
        if (_dateFrom != null && date.isBefore(_dateFrom!)) return false;
        if (_dateTo != null &&
            date.isAfter(_dateTo!.add(const Duration(days: 1)))) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  String _getPatientName(String? id) {
    final p = _patients.firstWhere((x) => x['id'] == id, orElse: () => {});
    if (p.isEmpty) return 'مريض غير معروف';
    return "${p['first_name'] ?? ''} ${p['last_name'] ?? ''}".trim();
  }

  String _getPatientPhone(String? id) {
    final p = _patients.firstWhere((x) => x['id'] == id, orElse: () => {});
    return p['phone']?.toString() ?? '';
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null) return '';
    try {
      final date = DateTime.parse(dateStr.toString());
      return DateFormat("yyyy/MM/dd").format(date);
    } catch (_) {
      return dateStr.toString();
    }
  }

  String _formatTime(String? dateStr) {
    if (dateStr == null) return '';
    try {
      final date = DateTime.parse(dateStr.toString());
      return DateFormat("hh:mm a").format(date);
    } catch (_) {
      return '';
    }
  }

  String _formatDayName(String? dateStr) {
    if (dateStr == null) return '';
    try {
      final date = DateTime.parse(dateStr.toString());
      return DateFormat("EEEE", "ar").format(date);
    } catch (_) {
      return '';
    }
  }

  Color _statusColor(String? status) {
    switch (status) {
      case 'completed':
      case 'تم':
        return Colors.green.shade600;
      case 'cancelled':
      case 'ملغى':
        return Colors.red.shade600;
      case 'in_progress':
        return Colors.blue.shade600;
      case 'pending':
        return Colors.orange.shade600;
      case 'scheduled':
      default:
        return Colors.grey.shade600;
    }
  }

  String _statusLabel(String? status) {
    switch (status) {
      case 'completed':
      case 'تم':
        return 'مكتمل';
      case 'cancelled':
      case 'ملغى':
        return 'ملغى';
      case 'in_progress':
        return 'قيد التنفيذ';
      case 'pending':
        return 'معلق';
      case 'scheduled':
        return 'مجدول';
      default:
        return status ?? 'غير معروف';
    }
  }

  IconData _statusIcon(String? status) {
    switch (status) {
      case 'completed':
        return Icons.check_circle;
      case 'cancelled':
        return Icons.cancel;
      case 'in_progress':
        return Icons.directions_walk;
      case 'pending':
        return Icons.hourglass_empty;
      case 'scheduled':
      default:
        return Icons.schedule;
    }
  }

  // إحصائيات
  int get _totalCount => _filteredAppointments.length;
  int get _completedCount =>
      _filteredAppointments.where((a) => a['status'] == 'completed').length;
  int get _cancelledCount =>
      _filteredAppointments.where((a) => a['status'] == 'cancelled').length;
  int get _pendingCount => _filteredAppointments
      .where((a) => a['status'] == 'pending' || a['status'] == 'scheduled')
      .length;

  Future<void> _pickDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDateRange: _dateFrom != null && _dateTo != null
          ? DateTimeRange(start: _dateFrom!, end: _dateTo!)
          : null,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(primary: Color(0xFF3B82F6)),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _dateFrom = picked.start;
        _dateTo = picked.end;
        _applyFilters();
      });
    }
  }

  void _clearFilters() {
    setState(() {
      _searchQuery = '';
      _searchController.clear();
      _statusFilter = null;
      _dateFrom = null;
      _dateTo = null;
      _applyFilters();
    });
  }

  void _showAppointmentDetail(Map<String, dynamic> appointment) {
    final patientName = _getPatientName(appointment['patient_id']?.toString());
    final patientPhone =
        _getPatientPhone(appointment['patient_id']?.toString());
    final dateStr =
        appointment['appointment_date'] ?? appointment['appointment_time'];
    final status = appointment['status']?.toString();
    final notes = appointment['notes']?.toString() ?? '';
    final type = appointment['appointment_type']?.toString() ?? 'استشارة';
    final duration = appointment['duration_minutes']?.toString() ?? '30';

    final cardColor = _isDarkMode ? const Color(0xFF1E293B) : Colors.white;
    final textColor = _isDarkMode ? Colors.white : Colors.black;
    final subTextColor =
        _isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color:
                      _isDarkMode ? Colors.grey.shade700 : Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _statusColor(status).withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(_statusIcon(status),
                      color: _statusColor(status), size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        patientName,
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: textColor),
                      ),
                      const SizedBox(height: 4),
                      Chip(
                        label: Text(
                          _statusLabel(status),
                          style: const TextStyle(
                              color: Colors.white, fontSize: 12),
                        ),
                        backgroundColor: _statusColor(status),
                        padding: EdgeInsets.zero,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Divider(
                height: 32,
                color:
                    _isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200),
            _buildDetailRow(Icons.medical_services, 'نوع الموعد', type),
            _buildDetailRow(Icons.calendar_today, 'التاريخ',
                '${_formatDayName(dateStr)} ${_formatDate(dateStr)}'),
            _buildDetailRow(Icons.access_time, 'الوقت', _formatTime(dateStr)),
            _buildDetailRow(Icons.timer, 'المدة', '$duration دقيقة'),
            if (patientPhone.isNotEmpty)
              _buildDetailRow(Icons.phone, 'الهاتف', patientPhone),
            if (notes.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _isDarkMode
                      ? const Color(0xFF451A03)
                      : Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: _isDarkMode
                          ? Colors.amber.shade800
                          : Colors.amber.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.notes,
                            size: 18, color: Colors.amber.shade700),
                        const SizedBox(width: 8),
                        Text(
                          'ملاحظات',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _isDarkMode
                                ? Colors.amber.shade200
                                : Colors.amber.shade900,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      notes,
                      style: TextStyle(
                          color: _isDarkMode
                              ? Colors.amber.shade100
                              : Colors.amber.shade900,
                          height: 1.5),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إغلاق'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    final subTextColor =
        _isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600;
    final textColor = _isDarkMode ? Colors.white : Colors.black;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: subTextColor),
          const SizedBox(width: 12),
          Text(
            '$label: ',
            style: TextStyle(fontSize: 14, color: subTextColor),
          ),
          Text(
            value,
            style: TextStyle(
                fontSize: 14, fontWeight: FontWeight.w600, color: textColor),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool hasFilters =
        _searchQuery.isNotEmpty || _statusFilter != null || _dateFrom != null;

    final bgColor =
        _isDarkMode ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final cardColor = _isDarkMode ? const Color(0xFF1E293B) : Colors.white;
    final textColor = _isDarkMode ? Colors.white : Colors.black;
    final subTextColor =
        _isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600;
    final dividerColor =
        _isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: const Text('سجل المواعيد'),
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
          if (hasFilters)
            IconButton(
              icon: const Icon(Icons.clear_all, color: Colors.red),
              tooltip: 'مسح الفلاتر',
              onPressed: _clearFilters,
            ),
        ],
      ),
      body: Column(
        children: [
          // ─── شريط البحث والفلاتر ───
          Container(
            padding: const EdgeInsets.all(16),
            color: cardColor,
            child: Column(
              children: [
                // بحث
                TextField(
                  controller: _searchController,
                  style: TextStyle(color: textColor),
                  decoration: InputDecoration(
                    hintText: 'ابحث باسم المريض أو نوع الموعد...',
                    hintStyle: TextStyle(color: subTextColor),
                    prefixIcon: Icon(Icons.search, color: subTextColor),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: Icon(Icons.clear,
                                size: 20, color: subTextColor),
                            onPressed: () {
                              setState(() {
                                _searchController.clear();
                                _searchQuery = '';
                                _applyFilters();
                              });
                            },
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                      borderSide: BorderSide.none,
                    ),
                    filled: true,
                    fillColor: _isDarkMode
                        ? const Color(0xFF334155)
                        : Colors.grey.shade100,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onChanged: (value) {
                    setState(() {
                      _searchQuery = value;
                      _applyFilters();
                    });
                  },
                ),
                const SizedBox(height: 12),
                // فلاتر سريعة
                Row(
                  children: [
                    // فلتر الحالة
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: _isDarkMode
                              ? const Color(0xFF334155)
                              : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            isExpanded: true,
                            hint: Text('كل الحالات',
                                style: TextStyle(
                                    fontSize: 13, color: subTextColor)),
                            value: _statusFilter,
                            icon: Icon(Icons.arrow_drop_down,
                                size: 20, color: subTextColor),
                            dropdownColor: cardColor,
                            style: TextStyle(color: textColor),
                            items: [
                              DropdownMenuItem(
                                  value: null,
                                  child: Text('كل الحالات',
                                      style: TextStyle(
                                          fontSize: 13, color: textColor))),
                              DropdownMenuItem(
                                  value: 'scheduled',
                                  child: Row(
                                    children: [
                                      Icon(Icons.schedule,
                                          size: 16,
                                          color: Colors.grey.shade600),
                                      const SizedBox(width: 8),
                                      Text('مجدول',
                                          style: TextStyle(
                                              fontSize: 13, color: textColor)),
                                    ],
                                  )),
                              DropdownMenuItem(
                                  value: 'pending',
                                  child: Row(
                                    children: [
                                      Icon(Icons.hourglass_empty,
                                          size: 16,
                                          color: Colors.orange.shade600),
                                      const SizedBox(width: 8),
                                      Text('معلق',
                                          style: TextStyle(
                                              fontSize: 13, color: textColor)),
                                    ],
                                  )),
                              DropdownMenuItem(
                                  value: 'in_progress',
                                  child: Row(
                                    children: [
                                      Icon(Icons.directions_walk,
                                          size: 16,
                                          color: Colors.blue.shade600),
                                      const SizedBox(width: 8),
                                      Text('قيد التنفيذ',
                                          style: TextStyle(
                                              fontSize: 13, color: textColor)),
                                    ],
                                  )),
                              DropdownMenuItem(
                                  value: 'completed',
                                  child: Row(
                                    children: [
                                      Icon(Icons.check_circle,
                                          size: 16,
                                          color: Colors.green.shade600),
                                      const SizedBox(width: 8),
                                      Text('مكتمل',
                                          style: TextStyle(
                                              fontSize: 13, color: textColor)),
                                    ],
                                  )),
                              DropdownMenuItem(
                                  value: 'cancelled',
                                  child: Row(
                                    children: [
                                      Icon(Icons.cancel,
                                          size: 16, color: Colors.red.shade600),
                                      const SizedBox(width: 8),
                                      Text('ملغى',
                                          style: TextStyle(
                                              fontSize: 13, color: textColor)),
                                    ],
                                  )),
                            ],
                            onChanged: (v) {
                              setState(() {
                                _statusFilter = v;
                                _applyFilters();
                              });
                            },
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    // فلتر التاريخ
                    Expanded(
                      child: InkWell(
                        onTap: _pickDateRange,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 14),
                          decoration: BoxDecoration(
                            color: _isDarkMode
                                ? const Color(0xFF334155)
                                : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.date_range,
                                  size: 18, color: subTextColor),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _dateFrom != null && _dateTo != null
                                      ? "${DateFormat("MM/dd").format(_dateFrom!)} - ${DateFormat("MM/dd").format(_dateTo!)}"
                                      : 'كل الفترات',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: subTextColor,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (_dateFrom != null)
                                GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _dateFrom = null;
                                      _dateTo = null;
                                      _applyFilters();
                                    });
                                  },
                                  child: Icon(Icons.close,
                                      size: 16, color: Colors.red.shade400),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // ─── إحصائيات سريعة ───
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: bgColor,
            child: Row(
              children: [
                _buildStatCard('الكل', _totalCount.toString(), Colors.blue),
                _buildStatCard(
                    'مكتمل', _completedCount.toString(), Colors.green),
                _buildStatCard('ملغى', _cancelledCount.toString(), Colors.red),
                _buildStatCard(
                    'مجدول', _pendingCount.toString(), Colors.orange),
              ],
            ),
          ),

          // ─── قائمة المواعيد ───
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: _filteredAppointments.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.folder_open,
                                    size: 64, color: subTextColor),
                                const SizedBox(height: 16),
                                Text(
                                  hasFilters
                                      ? 'لا توجد نتائج مطابقة'
                                      : 'لا توجد مواعيد مسجلة',
                                  style: TextStyle(
                                      color: subTextColor, fontSize: 16),
                                ),
                                if (hasFilters) ...[
                                  const SizedBox(height: 8),
                                  TextButton.icon(
                                    onPressed: _clearFilters,
                                    icon: const Icon(Icons.clear),
                                    label: const Text('مسح الفلاتر'),
                                  ),
                                ],
                              ],
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.only(bottom: 24),
                            itemCount: _filteredAppointments.length,
                            itemBuilder: (_, i) {
                              final a = _filteredAppointments[i];
                              final patientName =
                                  _getPatientName(a['patient_id']?.toString());
                              final dateStr = a['appointment_date'] ??
                                  a['appointment_time'];
                              final status = a['status']?.toString();
                              final type = a['appointment_type']?.toString() ??
                                  'استشارة';
                              final hasNotes = a['notes'] != null &&
                                  a['notes'].toString().isNotEmpty;

                              return Card(
                                margin: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 6),
                                elevation: 0.5,
                                color: cardColor,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  side:
                                      BorderSide(color: dividerColor, width: 1),
                                ),
                                child: InkWell(
                                  onTap: () => _showAppointmentDetail(a),
                                  borderRadius: BorderRadius.circular(16),
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Row(
                                      children: [
                                        // التاريخ
                                        Container(
                                          width: 60,
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 10),
                                          decoration: BoxDecoration(
                                            color: _statusColor(status)
                                                .withValues(alpha: 0.1),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Column(
                                            children: [
                                              Text(
                                                DateFormat("dd").format(
                                                    DateTime.parse(
                                                        dateStr.toString())),
                                                style: TextStyle(
                                                  fontSize: 20,
                                                  fontWeight: FontWeight.bold,
                                                  color: _statusColor(status),
                                                ),
                                              ),
                                              Text(
                                                DateFormat("MMM", "ar").format(
                                                    DateTime.parse(
                                                        dateStr.toString())),
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: _statusColor(status)
                                                      .withValues(alpha: 0.8),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        // المعلومات
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      patientName,
                                                      style: TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        fontSize: 15,
                                                        color: textColor,
                                                      ),
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                  if (hasNotes)
                                                    Icon(Icons.notes,
                                                        size: 16,
                                                        color: Colors
                                                            .amber.shade600),
                                                ],
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                '$type • ${_formatTime(dateStr)}',
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  color: subTextColor,
                                                ),
                                              ),
                                              const SizedBox(height: 6),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 3),
                                                decoration: BoxDecoration(
                                                  color: _statusColor(status)
                                                      .withValues(alpha: 0.1),
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                ),
                                                child: Text(
                                                  _statusLabel(status),
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold,
                                                    color: _statusColor(status),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        // سهم
                                        Icon(Icons.chevron_left,
                                            color: subTextColor),
                                      ],
                                    ),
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

  Widget _buildStatCard(String label, String value, Color color) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: color.withValues(alpha: 0.8),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
