import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import "package:go_router/go_router.dart";
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../providers/auth_provider.dart';
import '../../services/auth_service.dart';
import 'patient_details_screen.dart';
import '../../screens/patients/edit_patient_screen.dart';
import '../../services/pdf_export_service.dart';

class PatientsScreen extends ConsumerStatefulWidget {
  const PatientsScreen({super.key});

  @override
  ConsumerState<PatientsScreen> createState() => _PatientsScreenState();
}

class _PatientsScreenState extends ConsumerState<PatientsScreen>
    with SingleTickerProviderStateMixin {
  // ─── Data State ───
  List<Map<String, dynamic>> _patients = [];
  List<Map<String, dynamic>> _filtered = [];
  bool _loading = true;
  String _search = '';
  bool _isDarkMode = false;

  // ─── Filter State ───
  String? _filterGender;
  String? _filterAgeRange;
  String? _filterBloodType;
  bool _sortNewest = true;

  // ─── Animation ───
  late AnimationController _animationController;

  // ─── Search Focus ───
  late FocusNode _searchFocus;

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
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _searchFocus = FocusNode();
    _load();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _searchFocus.dispose();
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
      _isDarkMode ? Colors.grey.shade400 : Colors.grey.shade500;
  Color get _borderColor =>
      _isDarkMode ? Colors.grey.shade700 : Colors.grey.shade200;
  Color get _searchBg => _isDarkMode ? const Color(0xFF334155) : Colors.white;
  Color get _inputBorderColor =>
      _isDarkMode ? Colors.grey.shade600 : Colors.grey.shade300;
  Color get _chipActiveBg => _isDarkMode
      ? const Color(0xFF6C5DD3).withAlpha(40)
      : const Color(0xFF6C5DD3).withAlpha(20);
  Color get _gradientStart =>
      _isDarkMode ? const Color(0xFF0F172A) : const Color(0xFF0F172A);
  Color get _gradientMid =>
      _isDarkMode ? const Color(0xFF1E293B) : const Color(0xFF1E293B);
  Color get _gradientEnd =>
      _isDarkMode ? const Color(0xFF334155) : const Color(0xFF334155);

  // ═════════════════════════════════════════════════════════════════════════
  // DATA LOADING & FILTERING
  // ═════════════════════════════════════════════════════════════════════════

  Future<void> _load() async {
    try {
      final user = ref.read(authStateProvider).valueOrNull;
      if (user == null) {
        setState(() => _loading = false);
        return;
      }

      final authService = ref.read(authServiceProvider);
      final doctorId = await authService.doctorQueryId(
        user.authId,
        user.doctorId,
      );

      final data = await Supabase.instance.client
          .from('patients')
          .select(
              'id, first_name, last_name, age, gender, phone, blood_type, created_at, avatar_url')
          .eq('doctor_id', doctorId)
          .order('created_at', ascending: false);

      if (mounted) {
        setState(() {
          _patients = List<Map<String, dynamic>>.from(data);
          _applyFilters();
          _loading = false;
        });
        _animationController.forward();
      }
    } catch (e, stackTrace) {
      debugPrint('Error loading patients: $e');
      debugPrint('Stack trace: $stackTrace');
      if (mounted) {
        setState(() => _loading = false);
        _showErrorSnackBar('فشل تحميل قائمة المرضى');
      }
    }
  }

  /// تطبيق جميع الفلاترز والبحث
  void _applyFilters() {
    _filtered = _patients.where((p) {
      // البحث بالاسم والهاتف
      if (_search.isNotEmpty) {
        final searchLower = _search.toLowerCase();
        final firstName = (p['first_name'] ?? '').toString().toLowerCase();
        final lastName = (p['last_name'] ?? '').toString().toLowerCase();
        final fullName = '$firstName $lastName';
        final phone = (p['phone'] ?? '').toString();

        if (!fullName.contains(searchLower) && !phone.contains(_search)) {
          return false;
        }
      }

      // فلتر الجنس
      if (_filterGender != null && p['gender'] != _filterGender) {
        return false;
      }

      // فلتر الزمرة الدموية
      if (_filterBloodType != null && p['blood_type'] != _filterBloodType) {
        return false;
      }

      // فلتر العمر
      if (_filterAgeRange != null) {
        final age = (p['age'] as num?)?.toInt() ?? 0;
        switch (_filterAgeRange) {
          case 'child':
            if (age >= 13) return false;
            break;
          case 'teen':
            if (age < 13 || age >= 18) return false;
            break;
          case 'adult':
            if (age < 18) return false;
            break;
        }
      }

      return true;
    }).toList();

    // التصفية والترتيب
    if (_sortNewest) {
      _filtered.sort((a, b) =>
          (b['created_at'] as String).compareTo(a['created_at'] as String));
    } else {
      _filtered.sort((a, b) =>
          (a['first_name'] ?? '').toString().compareTo(b['first_name'] ?? ''));
    }
  }

  /// الحصول على إحصائيات المرضى
  Map<String, int> _getStatistics() {
    int totalPatients = _filtered.length;
    int males = _filtered.where((p) => p['gender'] == 'male').length;
    int females = _filtered.where((p) => p['gender'] == 'female').length;
    int children =
        _filtered.where((p) => ((p['age'] as num?)?.toInt() ?? 0) < 13).length;

    return {
      'total': totalPatients,
      'males': males,
      'females': females,
      'children': children,
    };
  }

  // ─── تصفية البحث ───
  void _updateSearch(String value) {
    setState(() {
      _search = value;
      _applyFilters();
    });
  }

  // ─── تحديث الفلاترز ───
  void _updateFilter({
    String? gender,
    String? ageRange,
    String? bloodType,
    bool? sortNewest,
  }) {
    setState(() {
      if (gender != null)
        _filterGender = gender == _filterGender ? null : gender;
      if (ageRange != null)
        _filterAgeRange = ageRange == _filterAgeRange ? null : ageRange;
      if (bloodType != null)
        _filterBloodType = bloodType == _filterBloodType ? null : bloodType;
      if (sortNewest != null) _sortNewest = sortNewest;
      _applyFilters();
    });
  }

  // ─── إعادة تعيين الفلاترز ───
  void _resetFilters() {
    setState(() {
      _search = '';
      _filterGender = null;
      _filterAgeRange = null;
      _filterBloodType = null;
      _sortNewest = true;
      _searchFocus.unfocus();
      _applyFilters();
    });
  }

  // ─── إظهار رسائل الخطأ ───
  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.white),
            const SizedBox(width: 10),
            Text(message),
          ],
        ),
        backgroundColor: const Color(0xFFEF4444),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  void _showSuccessSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white),
            const SizedBox(width: 10),
            Text(message),
          ],
        ),
        backgroundColor: const Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════════════════
  // PATIENT FORM (ADD/EDIT)
  // ═════════════════════════════════════════════════════════════════════════

  Future<void> _showForm({Map<String, dynamic>? patient}) async {
    final isEditing = patient != null;

    final firstNameController = TextEditingController(
        text: isEditing ? (patient['first_name'] ?? '') : '');
    final lastNameController = TextEditingController(
        text: isEditing ? (patient['last_name'] ?? '') : '');
    final ageController = TextEditingController(
        text: isEditing ? (patient['age']?.toString() ?? '') : '');
    final phoneController = TextEditingController(
        text: isEditing ? (patient['phone']?.toString() ?? '') : '');

    String selectedGender = isEditing ? (patient['gender'] ?? 'male') : 'male';
    String? selectedBloodType =
        isEditing ? (patient['blood_type'] as String?) : null;

    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Container(
          decoration: BoxDecoration(
            color: _cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            boxShadow: [
              BoxShadow(
                color:
                    _isDarkMode ? Colors.black.withAlpha(80) : Colors.black12,
                blurRadius: 20,
                offset: const Offset(0, -5),
              ),
            ],
          ),
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 28,
            left: 28,
            right: 28,
            top: 28,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Handle bar
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: _isDarkMode
                          ? Colors.grey.shade700
                          : Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Title
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      isEditing
                          ? Icons.edit_outlined
                          : Icons.person_add_outlined,
                      color: const Color(0xFF6C5DD3),
                      size: 28,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      isEditing ? 'تعديل بيانات المريض' : 'إضافة مريض جديد',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: _textColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  isEditing
                      ? 'قم بتحديث بيانات المريض'
                      : 'أدخل بيانات المريض الكاملة',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _subTextColor,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 24),

                // First Name
                _buildTextField(
                  controller: firstNameController,
                  label: 'الاسم الأول',
                  icon: Icons.person_outline,
                  hint: 'أحمد',
                ),
                const SizedBox(height: 14),

                // Last Name
                _buildTextField(
                  controller: lastNameController,
                  label: 'الاسم الأخير',
                  icon: Icons.person_outline,
                  hint: 'محمد',
                ),
                const SizedBox(height: 14),

                // Age
                _buildTextField(
                  controller: ageController,
                  label: 'العمر',
                  icon: Icons.cake_outlined,
                  hint: '25',
                  inputType: TextInputType.number,
                ),
                const SizedBox(height: 14),

                // Phone
                _buildTextField(
                  controller: phoneController,
                  label: 'رقم الهاتف',
                  icon: Icons.phone_outlined,
                  hint: '+966501234567',
                  inputType: TextInputType.phone,
                ),
                const SizedBox(height: 20),

                // Blood Type Selection
                Text(
                  'الزمرة الدموية',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: _isDarkMode
                        ? Colors.grey.shade300
                        : Colors.grey.shade700,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: _bloodTypes.map((type) {
                    final isSelected = selectedBloodType == type;
                    return InkWell(
                      onTap: () => setModalState(() {
                        selectedBloodType = isSelected ? null : type;
                      }),
                      borderRadius: BorderRadius.circular(12),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFFEF4444).withAlpha(30)
                              : _isDarkMode
                                  ? const Color(0xFF334155)
                                  : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFFEF4444)
                                : _borderColor,
                            width: isSelected ? 2 : 1,
                          ),
                        ),
                        child: Text(
                          type,
                          style: TextStyle(
                            color: isSelected
                                ? const Color(0xFFEF4444)
                                : _textColor,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.normal,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 20),

                // Gender Selection
                Text(
                  'الجنس',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: _isDarkMode
                        ? Colors.grey.shade300
                        : Colors.grey.shade700,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _GenderCard(
                        icon: Icons.male,
                        label: 'ذكر',
                        isSelected: selectedGender == 'male',
                        color: const Color(0xFF3B82F6),
                        onTap: () =>
                            setModalState(() => selectedGender = 'male'),
                        isDarkMode: _isDarkMode,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _GenderCard(
                        icon: Icons.female,
                        label: 'أنثى',
                        isSelected: selectedGender == 'female',
                        color: const Color(0xFFEC4899),
                        onTap: () =>
                            setModalState(() => selectedGender = 'female'),
                        isDarkMode: _isDarkMode,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),

                // Save Button
                ElevatedButton(
                  onPressed: () async {
                    final firstName = firstNameController.text.trim();
                    final lastName = lastNameController.text.trim();
                    final age = int.tryParse(ageController.text.trim());
                    final phone = phoneController.text.trim();

                    if (firstName.isEmpty || lastName.isEmpty) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(
                            content: Text('الرجاء ملء جميع الحقول المطلوبة')),
                      );
                      return;
                    }

                    try {
                      final user = ref.read(authStateProvider).valueOrNull;
                      if (user == null) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(
                              content: Text('خطأ: المستخدم غير مسجل')),
                        );
                        return;
                      }
                      final authService = ref.read(authServiceProvider);
                      final doctorId = await authService.doctorQueryId(
                        user.authId,
                        user.doctorId,
                      );

                      if (isEditing) {
                        await Supabase.instance.client.from('patients').update({
                          'first_name': firstName,
                          'last_name': lastName,
                          'age': age,
                          'phone': phone,
                          'gender': selectedGender,
                          'blood_type': selectedBloodType,
                        }).eq('id', patient['id']);
                      } else {
                        await Supabase.instance.client.from('patients').insert({
                          'first_name': firstName,
                          'last_name': lastName,
                          'age': age,
                          'phone': phone,
                          'gender': selectedGender,
                          'blood_type': selectedBloodType,
                          'doctor_id': doctorId,
                        });
                      }

                      if (mounted) {
                        Navigator.pop(ctx, true);
                        _load();
                        _showSuccessSnackBar(isEditing
                            ? 'تم تحديث بيانات المريض بنجاح'
                            : 'تم إضافة المريض الجديد بنجاح');
                      }
                    } catch (e) {
                      debugPrint('Error: $e');
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        SnackBar(content: Text('حدث خطأ: $e')),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6C5DD3),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    isEditing ? 'تحديث المريض' : 'إضافة المريض',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required String hint,
    TextInputType inputType = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14,
            color: _isDarkMode ? Colors.grey.shade300 : Colors.grey.shade700,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: inputType,
          textAlign: TextAlign.right,
          style: TextStyle(color: _textColor),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: _subTextColor),
            prefixIcon: Icon(icon, color: const Color(0xFF6C5DD3)),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: _inputBorderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: _inputBorderColor),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: Color(0xFF6C5DD3),
                width: 2,
              ),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
          ),
        ),
      ],
    );
  }

  // ─── حذف المريض ───
  Future<void> _delete(String patientId, String patientName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardColor,
        title: Text('حذف المريض', style: TextStyle(color: _textColor)),
        content: Text('هل أنت متأكد من حذف $patientName؟',
            style: TextStyle(color: _subTextColor)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'حذف',
              style: TextStyle(color: Color(0xFFEF4444)),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await Supabase.instance.client
            .from('patients')
            .delete()
            .eq('id', patientId);

        if (mounted) {
          _load();
          _showSuccessSnackBar('تم حذف المريض بنجاح');
        }
      } catch (e) {
        if (mounted) {
          _showErrorSnackBar('فشل حذف المريض');
        }
      }
    }
  }

  // ═════════════════════════════════════════════════════════════════════════
  // BUILD METHOD
  // ═════════════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      body: _loading
          ? _buildLoadingState()
          : RefreshIndicator(
              onRefresh: _load,
              color: const Color(0xFF6C5DD3),
              backgroundColor: _cardColor,
              child: NestedScrollView(
                headerSliverBuilder: (context, innerBoxIsScrolled) {
                  return [
                    SliverAppBar(
                      expandedHeight: 280,
                      floating: false,
                      pinned: true,
                      elevation: 0,
                      backgroundColor: _gradientStart,
                      leading: const SizedBox.shrink(),
                      actions: [
                        IconButton(
                          icon: Icon(
                            _isDarkMode ? Icons.light_mode : Icons.dark_mode,
                            color: _isDarkMode
                                ? Colors.amber
                                : Colors.white.withAlpha(180),
                          ),
                          tooltip:
                              _isDarkMode ? 'الوضع النهاري' : 'الوضع الليلي',
                          onPressed: () {
                            setState(() {
                              _isDarkMode = !_isDarkMode;
                            });
                          },
                        ),
                        const SizedBox(width: 8),
                      ],
                      flexibleSpace: FlexibleSpaceBar(
                        background: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                _gradientStart,
                                _gradientMid,
                                _gradientEnd,
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: SafeArea(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Header Title
                                  const Text(
                                    'المرضى',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 28,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'إدارة بيانات المرضى والسجلات الطبية',
                                    style: TextStyle(
                                      color: Colors.white.withAlpha(150),
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 18),

                                  // Statistics Cards
                                  _buildStatisticsCards(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ];
                },
                body: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Search Bar with Filters
                        _buildSearchAndFilters(),
                        const SizedBox(height: 20),

                        // Patients List or Empty State
                        _filtered.isEmpty
                            ? _buildEmptyState()
                            : _buildPatientsList(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showForm(),
        backgroundColor: const Color(0xFF6C5DD3),
        elevation: 8,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: const Icon(Icons.person_add_rounded, size: 28),
      ),
    );
  }

  // ─── Loading State ───
  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: Color(0xFF6C5DD3)),
          const SizedBox(height: 16),
          Text(
            'جاري تحميل المرضى...',
            style: TextStyle(
              color: _subTextColor,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  // ─── Statistics Cards ───
  Widget _buildStatisticsCards() {
    final stats = _getStatistics();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildStatCard(
            icon: Icons.people_outline,
            label: 'إجمالي',
            value: '${stats['total']}',
            color: const Color(0xFF3B82F6),
            flex: true,
          ),
          const SizedBox(width: 10),
          _buildStatCard(
            icon: Icons.male,
            label: 'ذكور',
            value: '${stats['males']}',
            color: const Color(0xFF3B82F6),
          ),
          const SizedBox(width: 10),
          _buildStatCard(
            icon: Icons.female,
            label: 'إناث',
            value: '${stats['females']}',
            color: const Color(0xFFEC4899),
          ),
          const SizedBox(width: 10),
          _buildStatCard(
            icon: Icons.child_care,
            label: 'أطفال',
            value: '${stats['children']}',
            color: const Color(0xFFF59E0B),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
    bool flex = false,
  }) {
    return Container(
      constraints: BoxConstraints(
        minWidth: flex ? 100 : 80,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: color.withAlpha(30),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withAlpha(20),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: _textColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: _subTextColor,
            ),
          ),
        ],
      ),
    );
  }

  // ─── Search and Filters ───
  Widget _buildSearchAndFilters() {
    final hasActiveFilters = _search.isNotEmpty ||
        _filterGender != null ||
        _filterAgeRange != null ||
        _filterBloodType != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Search Bar
        Container(
          decoration: BoxDecoration(
            color: _searchBg,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: _isDarkMode
                    ? Colors.black.withAlpha(40)
                    : Colors.black.withAlpha(8),
                blurRadius: 12,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: TextField(
            focusNode: _searchFocus,
            onChanged: _updateSearch,
            textAlign: TextAlign.right,
            style: TextStyle(color: _textColor),
            decoration: InputDecoration(
              hintText: 'ابحث عن اسم أو رقم هاتف...',
              hintStyle: TextStyle(color: _subTextColor),
              prefixIcon: Icon(Icons.search, color: _subTextColor),
              suffixIcon: _search.isNotEmpty
                  ? GestureDetector(
                      onTap: () => _updateSearch(''),
                      child: Icon(Icons.close, color: _subTextColor),
                    )
                  : null,
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Filter Chips Row
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              // Gender Filter
              _buildFilterChip(
                icon: Icons.wc,
                label: 'الجنس',
                isActive: _filterGender != null,
                onTap: () {
                  showModalBottomSheet(
                    context: context,
                    backgroundColor: Colors.transparent,
                    builder: (ctx) => Container(
                      decoration: BoxDecoration(
                        color: _cardColor,
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(20)),
                      ),
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'فلترة حسب الجنس',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: _textColor,
                            ),
                          ),
                          const SizedBox(height: 16),
                          _buildFilterOption(
                            icon: Icons.male,
                            label: 'ذكور',
                            isSelected: _filterGender == 'male',
                            onTap: () {
                              _updateFilter(gender: 'male');
                              Navigator.pop(ctx);
                            },
                          ),
                          const SizedBox(height: 12),
                          _buildFilterOption(
                            icon: Icons.female,
                            label: 'إناث',
                            isSelected: _filterGender == 'female',
                            onTap: () {
                              _updateFilter(gender: 'female');
                              Navigator.pop(ctx);
                            },
                          ),
                          const SizedBox(height: 12),
                          if (_filterGender != null)
                            _buildFilterOption(
                              icon: Icons.close,
                              label: 'إزالة الفلتر',
                              isSelected: false,
                              onTap: () {
                                _updateFilter(gender: _filterGender);
                                Navigator.pop(ctx);
                              },
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(width: 8),

              // Blood Type Filter
              _buildFilterChip(
                icon: Icons.bloodtype_outlined,
                label: _filterBloodType ?? 'الزمرة الدموية',
                isActive: _filterBloodType != null,
                onTap: () {
                  showModalBottomSheet(
                    context: context,
                    backgroundColor: Colors.transparent,
                    builder: (ctx) => Container(
                      decoration: BoxDecoration(
                        color: _cardColor,
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(20)),
                      ),
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'فلترة حسب الزمرة الدموية',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: _textColor,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: _bloodTypes.map((type) {
                              final isSelected = _filterBloodType == type;
                              return InkWell(
                                onTap: () {
                                  _updateFilter(bloodType: type);
                                  Navigator.pop(ctx);
                                },
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? const Color(0xFFEF4444).withAlpha(30)
                                        : _isDarkMode
                                            ? const Color(0xFF334155)
                                            : Colors.grey.shade100,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isSelected
                                          ? const Color(0xFFEF4444)
                                          : _borderColor,
                                      width: isSelected ? 2 : 1,
                                    ),
                                  ),
                                  child: Text(
                                    type,
                                    style: TextStyle(
                                      color: isSelected
                                          ? const Color(0xFFEF4444)
                                          : _textColor,
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 12),
                          if (_filterBloodType != null)
                            _buildFilterOption(
                              icon: Icons.close,
                              label: 'إزالة الفلتر',
                              isSelected: false,
                              onTap: () {
                                _updateFilter(bloodType: _filterBloodType);
                                Navigator.pop(ctx);
                              },
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(width: 8),

              // Age Range Filter
              _buildFilterChip(
                icon: Icons.cake_outlined,
                label: 'العمر',
                isActive: _filterAgeRange != null,
                onTap: () {
                  showModalBottomSheet(
                    context: context,
                    backgroundColor: Colors.transparent,
                    builder: (ctx) => Container(
                      decoration: BoxDecoration(
                        color: _cardColor,
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(20)),
                      ),
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'فلترة حسب العمر',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: _textColor,
                            ),
                          ),
                          const SizedBox(height: 16),
                          _buildFilterOption(
                            icon: Icons.child_care,
                            label: 'أطفال (أقل من 13)',
                            isSelected: _filterAgeRange == 'child',
                            onTap: () {
                              _updateFilter(ageRange: 'child');
                              Navigator.pop(ctx);
                            },
                          ),
                          const SizedBox(height: 12),
                          _buildFilterOption(
                            icon: Icons.person,
                            label: 'مراهقين (13-17)',
                            isSelected: _filterAgeRange == 'teen',
                            onTap: () {
                              _updateFilter(ageRange: 'teen');
                              Navigator.pop(ctx);
                            },
                          ),
                          const SizedBox(height: 12),
                          _buildFilterOption(
                            icon: Icons.person_3,
                            label: 'بالغين (18+)',
                            isSelected: _filterAgeRange == 'adult',
                            onTap: () {
                              _updateFilter(ageRange: 'adult');
                              Navigator.pop(ctx);
                            },
                          ),
                          const SizedBox(height: 12),
                          if (_filterAgeRange != null)
                            _buildFilterOption(
                              icon: Icons.close,
                              label: 'إزالة الفلتر',
                              isSelected: false,
                              onTap: () {
                                _updateFilter(ageRange: _filterAgeRange);
                                Navigator.pop(ctx);
                              },
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(width: 8),

              // Sort Filter
              _buildFilterChip(
                icon: _sortNewest ? Icons.sort_by_alpha : Icons.schedule,
                label: _sortNewest ? 'الأحدث' : 'الاسم',
                isActive: false,
                onTap: () {
                  _updateFilter(sortNewest: !_sortNewest);
                },
              ),

              // Reset Button
              if (hasActiveFilters) ...[
                const SizedBox(width: 8),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _resetFilters,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444).withAlpha(20),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: const Color(0xFFEF4444).withAlpha(50),
                        ),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.restart_alt,
                            size: 16,
                            color: Color(0xFFEF4444),
                          ),
                          SizedBox(width: 4),
                          Text(
                            'إعادة تعيين',
                            style: TextStyle(
                              color: Color(0xFFEF4444),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChip({
    required IconData icon,
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            color: isActive ? _chipActiveBg : _cardColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isActive
                  ? const Color(0xFF6C5DD3).withAlpha(50)
                  : _borderColor,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 16,
                color: isActive ? const Color(0xFF6C5DD3) : _subTextColor,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  color: isActive ? const Color(0xFF6C5DD3) : _subTextColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterOption({
    required IconData icon,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? _chipActiveBg : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFF6C5DD3).withAlpha(50)
                  : _borderColor,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                color: isSelected ? const Color(0xFF6C5DD3) : _subTextColor,
              ),
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? const Color(0xFF6C5DD3) : _textColor,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
              const Spacer(),
              if (isSelected)
                const Icon(
                  Icons.check_circle,
                  color: Color(0xFF6C5DD3),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Empty State ───
  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF6C5DD3).withAlpha(20),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.person_search_outlined,
                size: 48,
                color: Color(0xFF6C5DD3),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'لا توجد نتائج',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: _textColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'حاول تغيير البحث أو الفلاترز',
              style: TextStyle(
                color: _subTextColor,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Patients List ───
  Widget _buildPatientsList() {
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _filtered.length,
      itemBuilder: (context, index) {
        final patient = _filtered[index];
        return _buildPatientCard(patient);
      },
    );
  }

  // ─── Patient Card ───
  Widget _buildPatientCard(Map<String, dynamic> patient) {
    final fullName =
        "${patient['first_name'] ?? ''} ${patient['last_name'] ?? ''}".trim();
    final phone = patient['phone']?.toString() ?? '';
    final age = patient['age'];
    final gender = patient['gender'] ?? 'male';
    final bloodType = patient['blood_type']?.toString();
    final avatarUrl = patient['avatar_url']?.toString();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PatientDetailsScreen(patient: patient),
            ),
          );
          if (result == true && mounted) {
            _load();
          }
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _borderColor,
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: _isDarkMode
                    ? Colors.black.withAlpha(20)
                    : Colors.black.withAlpha(4),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            textDirection: ui.TextDirection.rtl,
            children: [
              // Avatar
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: gender == 'female'
                        ? [
                            const Color(0xFFFCE7F3),
                            const Color(0xFFFBCFE8),
                          ]
                        : [
                            const Color(0xFFEEF2FF),
                            const Color(0xFFE0E7FF),
                          ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Center(
                  child: avatarUrl != null && avatarUrl.isNotEmpty
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.network(
                            avatarUrl,
                            width: 56,
                            height: 56,
                            fit: BoxFit.cover,
                            cacheWidth: 112,
                            cacheHeight: 112,
                            errorBuilder: (_, __, ___) =>
                                _buildAvatarFallback(fullName, gender),
                          ),
                        )
                      : _buildAvatarFallback(fullName, gender),
                ),
              ),
              const SizedBox(width: 16),

              // Patient Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      fullName.isEmpty ? 'مريض جديد' : fullName,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: _textColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (bloodType != null && bloodType.isNotEmpty) ...[
                          _InfoChip(
                            icon: Icons.bloodtype_outlined,
                            label: bloodType,
                            color: const Color(0xFFEF4444),
                          ),
                          const SizedBox(width: 8),
                        ],
                        if (age != null) ...[
                          _InfoChip(
                            icon: Icons.cake_outlined,
                            label: '$age سنة',
                            color: const Color(0xFFF59E0B),
                          ),
                          const SizedBox(width: 8),
                        ],
                        _InfoChip(
                          icon: gender == 'female' ? Icons.female : Icons.male,
                          label: gender == 'female' ? 'أنثى' : 'ذكر',
                          color: gender == 'female'
                              ? const Color(0xFFEC4899)
                              : const Color(0xFF3B82F6),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (phone.isNotEmpty)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.phone_outlined,
                            size: 14,
                            color: _subTextColor,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            phone,
                            style: TextStyle(
                              color: _subTextColor,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),

              // Menu
              PopupMenuButton<String>(
                icon: Icon(Icons.more_vert, color: _subTextColor),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                color: _cardColor,
                onSelected: (value) async {
                  if (value == 'edit') {
                    _showForm(patient: patient);
                  } else if (value == 'delete') {
                    _delete(patient['id'], fullName);
                  } else if (value == 'pdf') {
                    await PdfExportService.exportPatientReport(
                      patient: patient,
                      context: context,
                    );
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(
                          Icons.edit_outlined,
                          size: 18,
                          color: Color(0xFF6C5DD3),
                        ),
                        SizedBox(width: 10),
                        Text('تعديل'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'pdf',
                    child: Row(
                      children: [
                        Icon(
                          Icons.picture_as_pdf_outlined,
                          size: 18,
                          color: Color(0xFFF59E0B),
                        ),
                        SizedBox(width: 10),
                        Text('تصدير PDF'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(
                          Icons.delete_outline,
                          size: 18,
                          color: Color(0xFFEF4444),
                        ),
                        SizedBox(width: 10),
                        Text(
                          'حذف',
                          style: TextStyle(color: Color(0xFFEF4444)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAvatarFallback(String fullName, String gender) {
    return Text(
      fullName.isNotEmpty ? fullName[0] : '?',
      style: TextStyle(
        color: gender == 'female'
            ? const Color(0xFFEC4899)
            : const Color(0xFF6C5DD3),
        fontWeight: FontWeight.bold,
        fontSize: 22,
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════
// HELPER WIDGETS
// ═════════════════════════════════════════════════════════════════════════

class _GenderCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final Color color;
  final VoidCallback onTap;
  final bool isDarkMode;

  const _GenderCard({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.color,
    required this.onTap,
    required this.isDarkMode,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        decoration: BoxDecoration(
          color: isSelected ? color.withAlpha(26) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? color
                : (isDarkMode ? Colors.grey.shade700 : Colors.grey.shade300),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: isSelected
                  ? color
                  : (isDarkMode ? Colors.grey.shade500 : Colors.grey.shade400),
              size: 22,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: isSelected
                    ? color
                    : (isDarkMode
                        ? Colors.grey.shade400
                        : Colors.grey.shade500),
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _InfoChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withAlpha(26),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
