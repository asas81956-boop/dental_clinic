import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';

class MedicalRecordTab extends ConsumerStatefulWidget {
  final Map<String, dynamic> patient;
  const MedicalRecordTab({super.key, required this.patient});

  @override
  ConsumerState<MedicalRecordTab> createState() => _MedicalRecordTabState();
}

class _MedicalRecordTabState extends ConsumerState<MedicalRecordTab>
    with SingleTickerProviderStateMixin {
  // ─── Controllers ───
  late TextEditingController _chronicController;
  late TextEditingController _allergiesController;
  late TextEditingController _bloodController;
  late TextEditingController _notesController;
  late TextEditingController _medicationsController;
  late TextEditingController _surgeriesController;

  // ─── State ───
  bool _isSaving = false;
  bool _isLoading = true;
  bool _isDarkMode = false;

  // ─── Animation ───
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  // ─── Data ───
  List<Map<String, dynamic>> _visitsHistory = [];

  // ─── Blood Types ───
  static const List<String> _bloodTypes = [
    'A+',
    'A-',
    'B+',
    'B-',
    'AB+',
    'AB-',
    'O+',
    'O-'
  ];

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutCubic,
    );

    // Initialize with correct patient data fields
    _chronicController =
        TextEditingController(text: widget.patient['chronic_diseases'] ?? '');
    _allergiesController =
        TextEditingController(text: widget.patient['allergies'] ?? '');
    _bloodController =
        TextEditingController(text: widget.patient['blood_type'] ?? '');
    _notesController =
        TextEditingController(text: widget.patient['medical_notes'] ?? '');
    _medicationsController =
        TextEditingController(text: widget.patient['medications'] ?? '');
    _surgeriesController =
        TextEditingController(text: widget.patient['surgeries'] ?? '');

    _loadVisitsHistory();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _chronicController.dispose();
    _allergiesController.dispose();
    _bloodController.dispose();
    _notesController.dispose();
    _medicationsController.dispose();
    _surgeriesController.dispose();
    super.dispose();
  }

  // ═════════════════════════════════════════════════════════════════════════
  // THEME HELPERS
  // ═════════════════════════════════════════════════════════════════════════
  Color get _bgColor =>
      _isDarkMode ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
  Color get _cardColor => _isDarkMode ? const Color(0xFF1E293B) : Colors.white;
  Color get _textColor => _isDarkMode ? Colors.white : const Color(0xFF1E293B);
  Color get _subTextColor =>
      _isDarkMode ? Colors.grey.shade400 : const Color(0xFF64748B);
  Color get _borderColor =>
      _isDarkMode ? Colors.grey.shade700 : const Color(0xFFE2E8F0);
  Color get _inputBg =>
      _isDarkMode ? const Color(0xFF334155) : const Color(0xFFF1F5F9);
  Color get _sectionBg =>
      _isDarkMode ? const Color(0xFF1E293B).withAlpha(180) : Colors.white;

  // ═════════════════════════════════════════════════════════════════════════
  // DATA LOADING
  // ═════════════════════════════════════════════════════════════════════════
  Future<void> _loadVisitsHistory() async {
    try {
      final data = await Supabase.instance.client
          .from('visits')
          .select('*')
          .eq('patient_id', widget.patient['id'])
          .order('visit_date', ascending: false)
          .limit(10);

      if (mounted) {
        setState(() {
          _visitsHistory = List<Map<String, dynamic>>.from(data);
          _isLoading = false;
        });
        _animationController.forward();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _saveData() async {
    setState(() => _isSaving = true);
    try {
      await Supabase.instance.client.from('patients').update({
        'chronic_diseases': _chronicController.text.trim(),
        'allergies': _allergiesController.text.trim(),
        'blood_type': _bloodController.text.trim(),
        'medical_notes': _notesController.text.trim(),
        'medications': _medicationsController.text.trim(),
        'surgeries': _surgeriesController.text.trim(),
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', widget.patient['id']);

      if (mounted) {
        _showSuccessSnackBar('تم تحديث السجل الطبي بنجاح!');
      }
    } catch (e) {
      if (mounted) {
        _showErrorSnackBar('خطأ في الحفظ: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  void _showSuccessSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white),
            const SizedBox(width: 8),
            Text(message),
          ],
        ),
        backgroundColor: const Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 2),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.white),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: const Color(0xFFEF4444),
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
    if (_isLoading) {
      return Container(
        color: _bgColor,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(
                strokeWidth: 3,
                valueColor:
                    const AlwaysStoppedAnimation<Color>(Color(0xFF2563EB)),
              ),
              const SizedBox(height: 16),
              Text(
                'جاري تحميل السجل الطبي...',
                style: TextStyle(
                  color: _subTextColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return FadeTransition(
      opacity: _fadeAnimation,
      child: Container(
        color: _bgColor,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ─── Dark Mode Toggle ───
              _buildDarkModeToggle(),
              const SizedBox(height: 20),

              // ─── Patient Header ───
              _buildPatientHeader(),
              const SizedBox(height: 24),

              // ─── Vital Info Card ───
              _buildVitalInfoCard(),
              const SizedBox(height: 24),

              // ─── Blood Type Selector ───
              _buildBloodTypeSection(),
              const SizedBox(height: 24),

              // ─── Medical History ───
              _buildSectionHeader(
                  'التاريخ الطبي', Icons.history_edu, const Color(0xFFEF4444)),
              const SizedBox(height: 16),
              _buildMedicalHistorySection(),
              const SizedBox(height: 24),

              // ─── Medications & Surgeries ───
              _buildSectionHeader('الأدوية والعمليات', Icons.medication,
                  const Color(0xFF3B82F6)),
              const SizedBox(height: 16),
              _buildMedicationsSection(),
              const SizedBox(height: 24),

              // ─── Doctor Notes ───
              _buildSectionHeader(
                  'ملاحظات الطبيب', Icons.notes, const Color(0xFF10B981)),
              const SizedBox(height: 16),
              _buildNotesSection(),
              const SizedBox(height: 24),

              // ─── Visits History ───
              if (_visitsHistory.isNotEmpty) ...[
                _buildSectionHeader('تاريخ الزيارات', Icons.event_note,
                    const Color(0xFFF59E0B)),
                const SizedBox(height: 16),
                _buildVisitsHistory(),
                const SizedBox(height: 24),
              ],

              // ─── Save Button ───
              _buildSaveButton(),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════════════════
  // WIDGETS
  // ═════════════════════════════════════════════════════════════════════════

  Widget _buildDarkModeToggle() {
    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        onTap: () => setState(() => _isDarkMode = !_isDarkMode),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color:
                _isDarkMode ? const Color(0xFF334155) : const Color(0xFFEEF2FF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _isDarkMode
                  ? Colors.grey.shade600
                  : const Color(0xFF3B82F6).withAlpha(50),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _isDarkMode ? Icons.light_mode : Icons.dark_mode,
                color: _isDarkMode ? Colors.amber : const Color(0xFF3B82F6),
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                _isDarkMode ? 'الوضع النهاري' : 'الوضع الليلي',
                style: TextStyle(
                  color: _isDarkMode ? Colors.amber : const Color(0xFF3B82F6),
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPatientHeader() {
    final fullName =
        "${widget.patient['first_name'] ?? ''} ${widget.patient['last_name'] ?? ''}"
            .trim();
    final age = widget.patient['age']?.toString();
    final gender = widget.patient['gender']?.toString();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: _isDarkMode
              ? [const Color(0xFF1E3A5F), const Color(0xFF0F172A)]
              : [const Color(0xFF2563EB), const Color(0xFF3B82F6)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: (_isDarkMode
                    ? const Color(0xFF2563EB)
                    : const Color(0xFF2563EB))
                .withAlpha(_isDarkMode ? 40 : 76),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(30),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    fullName.isNotEmpty ? fullName[0] : '?',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 24,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fullName.isNotEmpty ? fullName : 'مريض جديد',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (age != null) ...[
                          _buildHeaderChip('$age سنة', Icons.cake_outlined),
                          const SizedBox(width: 8),
                        ],
                        _buildHeaderChip(
                          gender == 'male'
                              ? 'ذكر'
                              : gender == 'female'
                                  ? 'أنثى'
                                  : 'غير محدد',
                          gender == 'female' ? Icons.female : Icons.male,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderChip(String label, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(40),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white70, size: 14),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVitalInfoCard() {
    final phone = widget.patient['phone']?.toString();
    final createdAt = widget.patient['created_at']?.toString();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(_isDarkMode ? 30 : 10),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color:
                      const Color(0xFFEF4444).withAlpha(_isDarkMode ? 40 : 20),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.favorite,
                  color: Color(0xFFEF4444),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'المعلومات الحيوية',
                style: TextStyle(
                  color: _textColor,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _buildVitalItem(
                  label: 'زمرة الدم',
                  value: _bloodController.text.isEmpty
                      ? 'غير محدد'
                      : _bloodController.text,
                  icon: Icons.bloodtype,
                  color: const Color(0xFFEF4444),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildVitalItem(
                  label: 'العمر',
                  value: widget.patient['age']?.toString() ?? 'غير محدد',
                  icon: Icons.cake,
                  color: const Color(0xFFF59E0B),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildVitalItem(
                  label: 'الجنس',
                  value: widget.patient['gender']?.toString() == 'male'
                      ? 'ذكر'
                      : widget.patient['gender']?.toString() == 'female'
                          ? 'أنثى'
                          : 'غير محدد',
                  icon: Icons.person,
                  color: const Color(0xFF3B82F6),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildVitalItem(
                  label: 'الهاتف',
                  value: phone?.isNotEmpty == true ? phone! : 'غير محدد',
                  icon: Icons.phone,
                  color: const Color(0xFF10B981),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildVitalItem({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _inputBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor.withAlpha(100)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: _subTextColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              color: _textColor,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // ─── Blood Type Selector ───
  Widget _buildBloodTypeSection() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(_isDarkMode ? 30 : 10),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color:
                      const Color(0xFFEF4444).withAlpha(_isDarkMode ? 40 : 20),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.bloodtype_outlined,
                  color: Color(0xFFEF4444),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'الزمرة الدموية',
                style: TextStyle(
                  color: _textColor,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.start,
            children: _bloodTypes.map((type) {
              final isSelected = _bloodController.text == type;
              return InkWell(
                onTap: () {
                  setState(() {
                    _bloodController.text = isSelected ? '' : type;
                  });
                },
                borderRadius: BorderRadius.circular(14),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFFEF4444)
                            .withAlpha(_isDarkMode ? 50 : 30)
                        : _inputBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color:
                          isSelected ? const Color(0xFFEF4444) : _borderColor,
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: Text(
                    type,
                    style: TextStyle(
                      color: isSelected ? const Color(0xFFEF4444) : _textColor,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.w500,
                      fontSize: 15,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ─── Medical History ───
  Widget _buildMedicalHistorySection() {
    return Column(
      children: [
        _buildTextField(
          label: 'الأمراض المزمنة',
          controller: _chronicController,
          icon: Icons.local_hospital,
          iconColor: const Color(0xFFEF4444),
          hint: 'مثال: سكري، ضغط، قلب...',
        ),
        const SizedBox(height: 16),
        _buildTextField(
          label: 'الحساسية',
          controller: _allergiesController,
          icon: Icons.warning_amber_rounded,
          iconColor: const Color(0xFFF59E0B),
          hint: 'مثال: بنسلين، لاتكس، مواد تخدير...',
        ),
      ],
    );
  }

  // ─── Medications & Surgeries ───
  Widget _buildMedicationsSection() {
    return Column(
      children: [
        _buildTextField(
          label: 'الأدوية الحالية',
          controller: _medicationsController,
          icon: Icons.medication,
          iconColor: const Color(0xFF3B82F6),
          hint: 'قائمة الأدوية التي يتناولها المريض حالياً...',
        ),
        const SizedBox(height: 16),
        _buildTextField(
          label: 'العمليات السابقة',
          controller: _surgeriesController,
          icon: Icons.healing,
          iconColor: const Color(0xFF8B5CF6),
          hint: 'سجل العمليات الجراحية السابقة...',
        ),
      ],
    );
  }

  // ─── Doctor Notes ───
  Widget _buildNotesSection() {
    return _buildTextField(
      label: 'ملاحظات الطبيب',
      controller: _notesController,
      icon: Icons.notes,
      iconColor: const Color(0xFF10B981),
      maxLines: 5,
      hint: 'أي ملاحظات إضافية عن حالة المريض...',
    );
  }

  // ─── Visits History ───
  Widget _buildVisitsHistory() {
    return Column(
      children: _visitsHistory.map((visit) => _buildVisitCard(visit)).toList(),
    );
  }

  Widget _buildVisitCard(Map<String, dynamic> visit) {
    final dateStr = visit['visit_date']?.toString() ?? '';
    final date = DateTime.tryParse(dateStr);
    final formattedDate =
        date != null ? DateFormat('yyyy/MM/dd').format(date) : 'غير محدد';
    final reason = visit['reason']?.toString() ?? 'زيارة دورية';
    final notes = visit['notes']?.toString() ?? '';
    final diagnosis = visit['diagnosis']?.toString() ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(_isDarkMode ? 30 : 10),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color:
                      const Color(0xFF2563EB).withAlpha(_isDarkMode ? 40 : 20),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.event,
                  color: Color(0xFF2563EB),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formattedDate,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: _textColor,
                      ),
                    ),
                    Text(
                      reason,
                      style: TextStyle(
                        fontSize: 13,
                        color: _subTextColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (diagnosis.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _inputBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.local_hospital,
                      size: 16, color: Color(0xFFEF4444)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'التشخيص: $diagnosis',
                      style: TextStyle(
                        fontSize: 13,
                        color: _textColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _inputBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                notes,
                style: TextStyle(
                  fontSize: 13,
                  color: _subTextColor,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ─── Save Button ───
  Widget _buildSaveButton() {
    return SizedBox(
      width: double.infinity,
      height: 55,
      child: ElevatedButton(
        onPressed: _isSaving ? null : _saveData,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF2563EB),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 0,
          shadowColor: const Color(0xFF2563EB).withAlpha(128),
        ),
        child: _isSaving
            ? const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2.5,
                    ),
                  ),
                  SizedBox(width: 12),
                  Text(
                    'جاري الحفظ...',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              )
            : const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.save),
                  SizedBox(width: 10),
                  Text(
                    'حفظ السجل الطبي',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  // ─── Section Header ───
  Widget _buildSectionHeader(String title, IconData icon, Color color) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withAlpha(_isDarkMode ? 40 : 15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 22),
        ),
        const SizedBox(width: 12),
        Text(
          title,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: _textColor,
          ),
        ),
      ],
    );
  }

  // ─── Text Field ───
  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    required Color iconColor,
    int maxLines = 1,
    String? hint,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(_isDarkMode ? 20 : 8),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        style: TextStyle(
          fontSize: 14,
          color: _textColor,
        ),
        textAlign: TextAlign.right,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          hintStyle: TextStyle(
            color: _subTextColor.withAlpha(150),
            fontSize: 13,
          ),
          labelStyle: TextStyle(
            color: _subTextColor,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
          prefixIcon: Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withAlpha(_isDarkMode ? 40 : 15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          filled: true,
          fillColor: Colors.transparent,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(
              color: iconColor.withAlpha(100),
              width: 1.5,
            ),
          ),
        ),
      ),
    );
  }
}
