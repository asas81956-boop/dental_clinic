import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' as intl;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dental_chart_tab.dart';
import 'medical_record_tab.dart';
import 'radiology_tab.dart';
import 'finance_tab.dart';
import 'edit_patient_screen.dart';
// ✅ صح — حسب مسار screens
import '../icd_cdt/icd_cdt_selector.dart';
import '../icd_cdt/icd_cdt_report.dart';

final patientAgeTypeProvider =
    StateProvider<PatientAgeType>((ref) => PatientAgeType.adult);

enum PatientAgeType { adult, child }

class PatientDetailsScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> patient;
  const PatientDetailsScreen({super.key, required this.patient});

  @override
  ConsumerState<PatientDetailsScreen> createState() =>
      _PatientDetailsScreenState();
}

class _PatientDetailsScreenState extends ConsumerState<PatientDetailsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _selectedIndex = 0;
  late TextEditingController _notesController;
  bool _isEditingNotes = false;
  String? _savedNotes;
  bool _notesLoading = false;
  bool _isDarkMode = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _tabController.addListener(() {
      if (mounted) {
        setState(() {
          _selectedIndex = _tabController.index;
        });
      }
    });
    _notesController = TextEditingController();
    _loadNotes();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  // ═════════════════════════════════════════════════════════════════════════
  // THEME HELPERS
  // ═════════════════════════════════════════════════════════════════════════
  Color get _bgColor =>
      _isDarkMode ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9);
  Color get _cardColor => _isDarkMode ? const Color(0xFF1E293B) : Colors.white;
  Color get _textColor => _isDarkMode ? Colors.white : const Color(0xFF1E293B);
  Color get _subTextColor =>
      _isDarkMode ? Colors.grey.shade400 : const Color(0xFF64748B);
  Color get _borderColor =>
      _isDarkMode ? Colors.grey.shade700 : const Color(0xFFE2E8F0);
  Color get _appBarBg =>
      _isDarkMode ? const Color(0xFF0F172A) : const Color(0xFF0F172A);

  // ═════════════════════════════════════════════════════════════════════════
  // DATA LOADING
  // ═════════════════════════════════════════════════════════════════════════
  Future<void> _loadNotes() async {
    setState(() => _notesLoading = true);
    try {
      final data = await Supabase.instance.client
          .from('patient_notes')
          .select('notes')
          .eq('patient_id', widget.patient['id'])
          .maybeSingle();

      if (data != null && mounted) {
        setState(() {
          _savedNotes = data['notes'] ?? '';
          _notesController.text = _savedNotes!;
        });
      }
    } catch (e) {
      debugPrint('Error loading notes: $e');
    } finally {
      if (mounted) setState(() => _notesLoading = false);
    }
  }

  Future<void> _saveNotes() async {
    try {
      await Supabase.instance.client.from('patient_notes').upsert({
        'patient_id': widget.patient['id'],
        'notes': _notesController.text.trim(),
        'updated_at': DateTime.now().toIso8601String(),
      });

      if (mounted) {
        setState(() {
          _savedNotes = _notesController.text;
          _isEditingNotes = false;
        });
        _showSnackBar('تم حفظ الملاحظات بنجاح');
      }
    } catch (e) {
      debugPrint('Error saving notes: $e');
      if (mounted) _showSnackBar('فشل حفظ الملاحظات', isError: true);
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle,
              color: Colors.white,
            ),
            const SizedBox(width: 10),
            Text(message),
          ],
        ),
        backgroundColor:
            isError ? const Color(0xFFEF4444) : const Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════════════════
  // BUILD
  // ═════════════════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    final fullName =
        '${widget.patient['first_name'] ?? ''} ${widget.patient['last_name'] ?? ''}'
            .trim();

    final phone = widget.patient['phone']?.toString() ?? '';
    final age = widget.patient['age']?.toString() ?? '';
    final gender = widget.patient['gender'] ?? 'male';
    final createdAt = widget.patient['created_at'] as String?;
    final avatarUrl = widget.patient['avatar_url']?.toString();

    return Scaffold(
      backgroundColor: _bgColor,
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) {
          return [
            SliverAppBar(
              expandedHeight: 340,
              floating: false,
              pinned: true,
              elevation: 0,
              backgroundColor: _appBarBg,
              leading: Padding(
                padding: const EdgeInsets.all(8),
                child: GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(20),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withAlpha(40),
                        width: 1,
                      ),
                    ),
                    child: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                ),
              ),
              actions: [
                // Dark Mode Toggle
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: GestureDetector(
                    onTap: () => setState(() => _isDarkMode = !_isDarkMode),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(20),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.white.withAlpha(40),
                          width: 1,
                        ),
                      ),
                      padding: const EdgeInsets.all(10),
                      child: Icon(
                        _isDarkMode ? Icons.light_mode : Icons.dark_mode,
                        color: _isDarkMode ? Colors.amber : Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                ),
                // Edit Button
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: GestureDetector(
                    onTap: () async {
                      final result = await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              EditPatientScreen(patient: widget.patient),
                        ),
                      );
                      if (result == true && mounted) {
                        _showSnackBar('تم تحديث البيانات');
                        Navigator.pop(context, true);
                      }
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(20),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.white.withAlpha(40),
                          width: 1,
                        ),
                      ),
                      padding: const EdgeInsets.all(10),
                      child: const Icon(
                        Icons.edit_outlined,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              flexibleSpace: FlexibleSpaceBar(
                background: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: _isDarkMode
                          ? [
                              const Color(0xFF0F172A),
                              const Color(0xFF1E293B),
                              const Color(0xFF334155),
                            ]
                          : [
                              const Color(0xFF0F172A),
                              const Color(0xFF1E293B),
                              const Color(0xFF334155),
                            ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      stops: const [0.0, 0.5, 1.0],
                    ),
                  ),
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.only(
                          left: 20, right: 20, top: 60, bottom: 20),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Avatar
                          Container(
                            width: 90,
                            height: 90,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: gender == 'female'
                                    ? [
                                        const Color(0xFFEC4899),
                                        const Color(0xFFF472B6),
                                      ]
                                    : [
                                        const Color(0xFF3B82F6),
                                        const Color(0xFF8B5CF6),
                                      ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withAlpha(80),
                                width: 3,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: (gender == 'female'
                                          ? const Color(0xFFEC4899)
                                          : const Color(0xFF3B82F6))
                                      .withAlpha(100),
                                  blurRadius: 24,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                              image: (avatarUrl != null && avatarUrl.isNotEmpty)
                                  ? DecorationImage(
                                      image: NetworkImage(avatarUrl),
                                      fit: BoxFit.cover,
                                    )
                                  : null,
                            ),
                            child: (avatarUrl == null || avatarUrl.isEmpty)
                                ? const Icon(
                                    Icons.person_rounded,
                                    color: Colors.white,
                                    size: 45,
                                  )
                                : null,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            fullName.isEmpty ? 'مريض جديد' : fullName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 10),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (phone.isNotEmpty) ...[
                                  _buildInfoChip(
                                    icon: Icons.phone_iphone_rounded,
                                    text: phone,
                                  ),
                                  const SizedBox(width: 10),
                                ],
                                if (age.isNotEmpty)
                                  _buildInfoChip(
                                    icon: Icons.cake_rounded,
                                    text: '$age سنة',
                                  ),
                                const SizedBox(width: 10),
                                _buildInfoChip(
                                  icon: gender == 'female'
                                      ? Icons.female
                                      : Icons.male,
                                  text: gender == 'female' ? 'أنثى' : 'ذكر',
                                ),
                              ],
                            ),
                          ),
                          if (createdAt != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              'مسجل منذ: ${_formatDate(createdAt)}',
                              style: TextStyle(
                                color: Colors.white.withAlpha(150),
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(56),
                child: Container(
                  decoration: BoxDecoration(
                    color: _appBarBg,
                    border: Border(
                      top: BorderSide(
                        color: Colors.white.withAlpha(15),
                        width: 1,
                      ),
                    ),
                  ),
                  child: TabBar(
                    controller: _tabController,
                    indicator: const BoxDecoration(
                      border: Border(
                        top: BorderSide(
                          color: Color(0xFF3B82F6),
                          width: 3,
                        ),
                      ),
                    ),
                    labelColor: Colors.white,
                    unselectedLabelColor: Colors.white.withAlpha(120),
                    labelStyle: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                    unselectedLabelStyle: const TextStyle(
                      fontWeight: FontWeight.normal,
                      fontSize: 12,
                    ),
                    tabs: [
                      _buildTab(
                        icon: Icons.grid_on_rounded,
                        label: 'المخطط',
                        index: 0,
                      ),
                      _buildTab(
                        icon: Icons.medical_information_outlined,
                        label: 'الطبي',
                        index: 1,
                      ),
                      _buildTab(
                        icon: Icons.camera_roll_outlined,
                        label: 'الأشعة',
                        index: 2,
                      ),
                      _buildTab(
                        icon: Icons.payments_outlined,
                        label: 'المالية',
                        index: 3,
                      ),
                      _buildTab(
                          icon: Icons.health_and_safety,
                          label: 'التأمين',
                          index: 4),
                    ],
                  ),
                ),
              ),
            ),
          ];
        },
        body: Stack(
          children: [
            TabBarView(
              controller: _tabController,
              children: [
                DentalChartTab(patient: widget.patient),
                MedicalRecordTab(patient: widget.patient),
                RadiologyTab(patient: widget.patient),
                FinanceTab(patient: widget.patient),
                _buildInsuranceTab(),
              ],
            ),
            // ═══════════════════════════════════════════════════════════
            // BEAUTIFUL FLOATING NOTES
            // ═══════════════════════════════════════════════════════════
            Positioned(
              bottom: 20,
              right: 20,
              left: 20,
              child: _buildQuickNotes(),
            ),
          ],
        ),
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════════════════
  // QUICK NOTES - BEAUTIFUL DESIGN
  // ═════════════════════════════════════════════════════════════════════════
  Widget _buildQuickNotes() {
    if (_notesLoading) {
      return _buildNotesContainer(
        child: const Center(
          child: SizedBox(
            height: 20,
            width: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Color(0xFF6C5DD3),
            ),
          ),
        ),
      );
    }

    if (_isEditingNotes) {
      return _buildNotesContainer(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF6C5DD3)
                            .withAlpha(_isDarkMode ? 40 : 20),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.edit_note,
                        size: 18,
                        color: Color(0xFF6C5DD3),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'ملاحظات سريعة',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: _textColor,
                      ),
                    ),
                  ],
                ),
                GestureDetector(
                  onTap: () => setState(() {
                    _isEditingNotes = false;
                    _notesController.text = _savedNotes ?? '';
                  }),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.grey.withAlpha(_isDarkMode ? 40 : 20),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.close,
                      size: 18,
                      color: _subTextColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _notesController,
              maxLines: 3,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: _textColor,
                fontSize: 14,
              ),
              decoration: InputDecoration(
                hintText: 'أضف ملاحظات مهمة عن المريض...',
                hintStyle: TextStyle(
                  color: _subTextColor.withAlpha(150),
                  fontSize: 13,
                ),
                filled: true,
                fillColor: _isDarkMode
                    ? const Color(0xFF0F172A)
                    : const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: _borderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: _borderColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: Color(0xFF6C5DD3),
                    width: 2,
                  ),
                ),
                contentPadding: const EdgeInsets.all(14),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() {
                      _isEditingNotes = false;
                      _notesController.text = _savedNotes ?? '';
                    }),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _subTextColor,
                      side: BorderSide(color: _borderColor),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text('إلغاء'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _saveNotes,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF6C5DD3),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      elevation: 0,
                    ),
                    child: const Text(
                      'حفظ',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    // Display saved notes or add button
    final hasNotes = _savedNotes != null && _savedNotes!.isNotEmpty;

    return GestureDetector(
      onTap: () => setState(() => _isEditingNotes = true),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          color: _cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: hasNotes
                ? const Color(0xFF6C5DD3).withAlpha(_isDarkMode ? 80 : 40)
                : _borderColor,
            width: hasNotes ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: hasNotes
                  ? const Color(0xFF6C5DD3).withAlpha(_isDarkMode ? 30 : 15)
                  : Colors.black.withAlpha(_isDarkMode ? 40 : 10),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                gradient: hasNotes
                    ? const LinearGradient(
                        colors: [Color(0xFF6C5DD3), Color(0xFF8B5CF6)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : null,
                color: hasNotes
                    ? null
                    : _isDarkMode
                        ? const Color(0xFF334155)
                        : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                hasNotes ? Icons.sticky_note_2 : Icons.add_circle_outline,
                color: hasNotes ? Colors.white : const Color(0xFF6C5DD3),
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    hasNotes ? 'ملاحظات سريعة' : 'إضافة ملاحظة',
                    style: TextStyle(
                      color: _textColor,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hasNotes ? _savedNotes! : 'اضغط لإضافة ملاحظات عن المريض',
                    style: TextStyle(
                      color: _subTextColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (hasNotes)
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color:
                      const Color(0xFF6C5DD3).withAlpha(_isDarkMode ? 40 : 20),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.edit_rounded,
                  color: Color(0xFF6C5DD3),
                  size: 16,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotesContainer({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(_isDarkMode ? 40 : 10),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }

  // ═════════════════════════════════════════════════════════════════════════
  // HELPERS
  // ═════════════════════════════════════════════════════════════════════════
  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      return intl.DateFormat('dd MMMM yyyy', 'ar_SA').format(date);
    } catch (e) {
      return dateString;
    }
  }

  Widget _buildTab({
    required IconData icon,
    required String label,
    required int index,
  }) {
    final isSelected = _selectedIndex == index;
    return Tab(
      height: 52,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: isSelected
                  ? const Color(0xFF3B82F6).withAlpha(30)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              size: isSelected ? 22 : 20,
              color: isSelected ? const Color(0xFF3B82F6) : null,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoChip({
    required IconData icon,
    required String text,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withAlpha(30),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: Colors.white.withAlpha(180),
            size: 13,
          ),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              color: Colors.white.withAlpha(200),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════════════════
// INSURANCE TAB (ICD-10 / CDT)
// ═════════════════════════════════════════════════════════════════════════
  Widget _buildInsuranceTab() {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ملخص الأكواد
            PatientIcdCdtSummary(
              patientId: widget.patient['id'].toString(),
              isDark: _isDarkMode,
            ),
            const SizedBox(height: 16),

            // زر فتح الـ Selector
            ElevatedButton.icon(
              onPressed: () {
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  builder: (context) => IcdCdtSelector(
                    patientId: widget.patient['id'].toString(),
                    toothNumber: null, // أو حط رقم السن إذا بدك
                    isDark: _isDarkMode,
                  ),
                );
              },
              icon: const Icon(Icons.add_circle_outline),
              label: const Text('إضافة أكواد تشخيص/إجراء'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 16),

            // زر تقرير التأمين
            OutlinedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => Scaffold(
                      appBar: AppBar(
                        title: const Text('تقرير التأمين الطبي'),
                        backgroundColor: _appBarBg,
                      ),
                      body: IcdCdtInsuranceReport(
                        patientId: widget.patient['id'].toString(),
                        patientName:
                            '${widget.patient['first_name'] ?? ''} ${widget.patient['last_name'] ?? ''}'
                                .trim(),
                        patientPhone: widget.patient['phone']?.toString(),
                        isDark: _isDarkMode,
                      ),
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.description_outlined),
              label: const Text('عرض تقرير التأمين'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF2563EB),
                side: const BorderSide(color: Color(0xFF2563EB)),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
