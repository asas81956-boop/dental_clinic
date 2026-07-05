import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// ═══════════════════════════════════════════════════════════════════════════════
//  PROVIDERS
// ═══════════════════════════════════════════════════════════════════════════════

final icd10CodesProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final response = await Supabase.instance.client
      .from('icd10_codes')
      .select('*')
      .order('code');
  return List<Map<String, dynamic>>.from(response);
});

final cdtCodesProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final response = await Supabase.instance.client
      .from('cdt_codes')
      .select('*')
      .order('code');
  return List<Map<String, dynamic>>.from(response);
});

final patientIcd10Provider =
    FutureProvider.family<List<Map<String, dynamic>>, String>(
        (ref, patientId) async {
  final response = await Supabase.instance.client
      .from('patient_icd10')
      .select('*, icd10_codes(*)')
      .eq('patient_id', patientId);
  return List<Map<String, dynamic>>.from(response);
});

final patientCdtProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>(
        (ref, patientId) async {
  final response = await Supabase.instance.client
      .from('patient_cdt')
      .select('*, cdt_codes(*)')
      .eq('patient_id', patientId);
  return List<Map<String, dynamic>>.from(response);
});

// ═══════════════════════════════════════════════════════════════════════════════
//  ICD-10 / CDT SELECTOR WIDGET
// ═══════════════════════════════════════════════════════════════════════════════

class IcdCdtSelector extends ConsumerStatefulWidget {
  final String patientId;
  final int? toothNumber;
  final bool isDark;

  const IcdCdtSelector({
    super.key,
    required this.patientId,
    this.toothNumber,
    required this.isDark,
  });

  @override
  ConsumerState<IcdCdtSelector> createState() => _IcdCdtSelectorState();
}

class _IcdCdtSelectorState extends ConsumerState<IcdCdtSelector>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _searchQuery = '';
  String _selectedCategory = 'all';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: widget.isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          // Handle bar
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: widget.isDark
                  ? const Color(0xFF475569)
                  : Colors.grey.shade300,
              borderRadius: BorderRadius.circular(3),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF2563EB), Color(0xFF3B82F6)],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.medical_information,
                      color: Colors.white, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'أكواد التأمين الطبي',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: widget.isDark
                              ? const Color(0xFFF1F5F9)
                              : const Color(0xFF1E293B),
                        ),
                      ),
                      if (widget.toothNumber != null)
                        Text(
                          'للسن ${widget.toothNumber}',
                          style: TextStyle(
                            fontSize: 13,
                            color: widget.isDark
                                ? const Color(0xFF94A3B8)
                                : const Color(0xFF64748B),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Tab Bar
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: widget.isDark
                  ? const Color(0xFF334155)
                  : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(12),
            ),
            child: TabBar(
              controller: _tabController,
              indicator: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF2563EB), Color(0xFF3B82F6)],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              labelColor: Colors.white,
              unselectedLabelColor: widget.isDark
                  ? const Color(0xFF94A3B8)
                  : const Color(0xFF64748B),
              labelStyle:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              unselectedLabelStyle:
                  const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              dividerColor: Colors.transparent,
              tabs: const [
                Tab(text: 'ICD-10 (أمراض)'),
                Tab(text: 'CDT (إجراءات)'),
              ],
            ),
          ),

          // Search bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: TextField(
              onChanged: (value) => setState(() => _searchQuery = value),
              style: TextStyle(
                color: widget.isDark
                    ? const Color(0xFFF1F5F9)
                    : const Color(0xFF1E293B),
              ),
              decoration: InputDecoration(
                hintText: 'ابحث بالكود أو الاسم...',
                hintStyle: TextStyle(
                  color: widget.isDark
                      ? const Color(0xFF64748B)
                      : const Color(0xFF94A3B8),
                ),
                prefixIcon: Icon(Icons.search,
                    color: widget.isDark
                        ? const Color(0xFF64748B)
                        : const Color(0xFF94A3B8)),
                filled: true,
                fillColor: widget.isDark
                    ? const Color(0xFF334155)
                    : const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ),

          // Content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildIcd10Tab(),
                _buildCdtTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIcd10Tab() {
    final codesAsync = ref.watch(icd10CodesProvider);
    final patientCodesAsync = ref.watch(patientIcd10Provider(widget.patientId));

    return codesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(
        child: Text('خطأ: $err',
            style: TextStyle(
                color: widget.isDark
                    ? const Color(0xFF94A3B8)
                    : const Color(0xFF64748B))),
      ),
      data: (codes) {
        final filtered = _filterCodes(codes);
        return patientCodesAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(child: Text('خطأ: $err')),
          data: (patientCodes) {
            final selectedIds = patientCodes
                .where((pc) => pc['tooth_number'] == widget.toothNumber)
                .map((pc) => pc['icd10_code_id'] as int)
                .toSet();

            return Column(
              children: [
                _buildCategoryChips(_getIcd10Categories(codes)),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final code = filtered[index];
                      final isSelected = selectedIds.contains(code['id']);

                      return _buildCodeCard(
                        code: code['code'] as String,
                        name: code['name_ar'] as String,
                        nameEn: code['name_en'] as String?,
                        category: code['category'] as String?,
                        isSelected: isSelected,
                        onTap: () =>
                            _toggleIcd10(code['id'] as int, isSelected),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildCdtTab() {
    final codesAsync = ref.watch(cdtCodesProvider);
    final patientCodesAsync = ref.watch(patientCdtProvider(widget.patientId));

    return codesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(
        child: Text('خطأ: $err',
            style: TextStyle(
                color: widget.isDark
                    ? const Color(0xFF94A3B8)
                    : const Color(0xFF64748B))),
      ),
      data: (codes) {
        final filtered = _filterCodes(codes);
        return patientCodesAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(child: Text('خطأ: $err')),
          data: (patientCodes) {
            final selectedIds = patientCodes
                .where((pc) => pc['tooth_number'] == widget.toothNumber)
                .map((pc) => pc['cdt_code_id'] as int)
                .toSet();

            return Column(
              children: [
                _buildCategoryChips(_getCdtCategories(codes)),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final code = filtered[index];
                      final isSelected = selectedIds.contains(code['id']);
                      final price = code['default_price'] as num?;

                      return _buildCodeCard(
                        code: code['code'] as String,
                        name: code['name_ar'] as String,
                        nameEn: code['name_en'] as String?,
                        category: code['category'] as String?,
                        isSelected: isSelected,
                        price: price,
                        onTap: () => _toggleCdt(code['id'] as int, isSelected),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildCategoryChips(List<String> categories) {
    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _buildChip('الكل', 'all'),
          ...categories.map((cat) => _buildChip(_getCategoryName(cat), cat)),
        ],
      ),
    );
  }

  Widget _buildChip(String label, String value) {
    final isSelected = _selectedCategory == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        onTap: () => setState(() => _selectedCategory = value),
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0xFF2563EB)
                : widget.isDark
                    ? const Color(0xFF334155)
                    : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFF2563EB)
                  : widget.isDark
                      ? const Color(0xFF475569)
                      : const Color(0xFFE2E8F0),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isSelected
                  ? Colors.white
                  : widget.isDark
                      ? const Color(0xFF94A3B8)
                      : const Color(0xFF64748B),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCodeCard({
    required String code,
    required String name,
    String? nameEn,
    String? category,
    bool isSelected = false,
    num? price,
    required VoidCallback onTap,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isSelected
            ? const Color(0xFF2563EB).withAlpha(widget.isDark ? 30 : 15)
            : widget.isDark
                ? const Color(0xFF334155)
                : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected
              ? const Color(0xFF2563EB)
              : widget.isDark
                  ? const Color(0xFF475569)
                  : const Color(0xFFE2E8F0),
          width: isSelected ? 2 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: isSelected
                      ? const Color(0xFF2563EB)
                      : widget.isDark
                          ? const Color(0xFF475569)
                          : const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(
                  child: Text(
                    code,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: isSelected
                          ? Colors.white
                          : widget.isDark
                              ? const Color(0xFFF1F5F9)
                              : const Color(0xFF1E293B),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: widget.isDark
                            ? const Color(0xFFF1F5F9)
                            : const Color(0xFF1E293B),
                      ),
                    ),
                    if (nameEn != null)
                      Text(
                        nameEn,
                        style: TextStyle(
                          fontSize: 11,
                          color: widget.isDark
                              ? const Color(0xFF64748B)
                              : const Color(0xFF94A3B8),
                        ),
                      ),
                    if (price != null)
                      Text(
                        '${price.toStringAsFixed(0)} ل.س',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF10B981),
                        ),
                      ),
                  ],
                ),
              ),
              Icon(
                isSelected ? Icons.check_circle_rounded : Icons.circle_outlined,
                color: isSelected
                    ? const Color(0xFF2563EB)
                    : widget.isDark
                        ? const Color(0xFF475569)
                        : const Color(0xFFCBD5E1),
                size: 24,
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Map<String, dynamic>> _filterCodes(List<Map<String, dynamic>> codes) {
    return codes.where((code) {
      final matchesSearch = _searchQuery.isEmpty ||
          (code['code'] as String)
              .toLowerCase()
              .contains(_searchQuery.toLowerCase()) ||
          (code['name_ar'] as String).contains(_searchQuery) ||
          (code['name_en'] as String?)
                  ?.toLowerCase()
                  .contains(_searchQuery.toLowerCase()) ==
              true;

      final matchesCategory =
          _selectedCategory == 'all' || code['category'] == _selectedCategory;

      return matchesSearch && matchesCategory;
    }).toList();
  }

  List<String> _getIcd10Categories(List<Map<String, dynamic>> codes) {
    return codes.map((c) => c['category'] as String).toSet().toList()..sort();
  }

  List<String> _getCdtCategories(List<Map<String, dynamic>> codes) {
    return codes.map((c) => c['category'] as String).toSet().toList()..sort();
  }

  String _getCategoryName(String category) {
    final names = {
      'caries': 'تسوس',
      'wear': 'تآكل',
      'periodontal': 'لثوي',
      'endodontics': 'علاج عصب',
      'restoration': 'ترميم',
      'prosthesis': 'تعويضات',
      'surgery': 'جراحة',
      'orthodontic': 'تقويم',
      'trauma': 'إصابات',
      'missing': 'مفقود',
      'other': 'أخرى',
      'examination': 'فحص',
      'radiology': 'أشعة',
      'prevention': 'وقاية',
    };
    return names[category] ?? category;
  }

  Future<void> _toggleIcd10(int codeId, bool isSelected) async {
    try {
      if (isSelected) {
        await Supabase.instance.client
            .from('patient_icd10')
            .delete()
            .eq('patient_id', widget.patientId)
            .eq('icd10_code_id', codeId)
            .filter('tooth_number', 'eq', widget.toothNumber);
      } else {
        await Supabase.instance.client.from('patient_icd10').insert({
          'patient_id': widget.patientId,
          'icd10_code_id': codeId,
          'tooth_number': widget.toothNumber,
        });
      }
      ref.invalidate(patientIcd10Provider(widget.patientId));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _toggleCdt(int codeId, bool isSelected) async {
    try {
      if (isSelected) {
        await Supabase.instance.client
            .from('patient_cdt')
            .delete()
            .eq('patient_id', widget.patientId)
            .eq('cdt_code_id', codeId)
            .filter('tooth_number', 'eq', widget.toothNumber);
      } else {
        final code = await Supabase.instance.client
            .from('cdt_codes')
            .select('default_price')
            .eq('id', codeId)
            .single();

        await Supabase.instance.client.from('patient_cdt').insert({
          'patient_id': widget.patientId,
          'cdt_code_id': codeId,
          'tooth_number': widget.toothNumber,
          'price': code['default_price'],
          'quantity': 1,
        });
      }
      ref.invalidate(patientCdtProvider(widget.patientId));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  PATIENT ICD/CDT SUMMARY — عرض مختصر في ملف المريض
// ═══════════════════════════════════════════════════════════════════════════════

class PatientIcdCdtSummary extends ConsumerWidget {
  final String patientId;
  final bool isDark;

  const PatientIcdCdtSummary({
    super.key,
    required this.patientId,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final icdAsync = ref.watch(patientIcd10Provider(patientId));
    final cdtAsync = ref.watch(patientCdtProvider(patientId));

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(isDark ? 40 : 8),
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
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB).withAlpha(isDark ? 30 : 15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.medical_information,
                    color: Color(0xFF2563EB), size: 20),
              ),
              const SizedBox(width: 10),
              Text(
                'أكواد التأمين الطبي',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isDark
                      ? const Color(0xFFF1F5F9)
                      : const Color(0xFF1E293B),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          icdAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => const SizedBox.shrink(),
            data: (icdList) => cdtAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => const SizedBox.shrink(),
              data: (cdtList) {
                if (icdList.isEmpty && cdtList.isEmpty) {
                  return Text(
                    'لا توجد أكواد مسجلة',
                    style: TextStyle(
                      color: isDark
                          ? const Color(0xFF64748B)
                          : const Color(0xFF94A3B8),
                    ),
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (icdList.isNotEmpty) ...[
                      _buildSectionTitle('ICD-10 (التشخيصات):'),
                      const SizedBox(height: 8),
                      ...icdList.map((item) => _buildIcdItem(item)),
                      const SizedBox(height: 12),
                    ],
                    if (cdtList.isNotEmpty) ...[
                      _buildSectionTitle('CDT (الإجراءات):'),
                      const SizedBox(height: 8),
                      ...cdtList.map((item) => _buildCdtItem(item)),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
      ),
    );
  }

  Widget _buildIcdItem(Map<String, dynamic> item) {
    final code = item['icd10_codes'] as Map<String, dynamic>?;
    if (code == null) return const SizedBox.shrink();

    final tooth = item['tooth_number'] as int?;

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF334155) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFEF4444).withAlpha(isDark ? 30 : 15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              code['code'] as String,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Color(0xFFEF4444),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  code['name_ar'] as String,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? const Color(0xFFF1F5F9)
                        : const Color(0xFF1E293B),
                  ),
                ),
                if (tooth != null)
                  Text(
                    'سن رقم: $tooth',
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark
                          ? const Color(0xFF64748B)
                          : const Color(0xFF94A3B8),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCdtItem(Map<String, dynamic> item) {
    final code = item['cdt_codes'] as Map<String, dynamic>?;
    if (code == null) return const SizedBox.shrink();

    final tooth = item['tooth_number'] as int?;
    final price = item['price'] as num?;
    final qty = item['quantity'] as int? ?? 1;

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF334155) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withAlpha(isDark ? 30 : 15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              code['code'] as String,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Color(0xFF10B981),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  code['name_ar'] as String,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? const Color(0xFFF1F5F9)
                        : const Color(0xFF1E293B),
                  ),
                ),
                if (tooth != null)
                  Text(
                    'سن رقم: $tooth',
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark
                          ? const Color(0xFF64748B)
                          : const Color(0xFF94A3B8),
                    ),
                  ),
              ],
            ),
          ),
          if (price != null)
            Text(
              '${(price * qty).toStringAsFixed(0)} ل.س',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Color(0xFF10B981),
              ),
            ),
        ],
      ),
    );
  }
}
