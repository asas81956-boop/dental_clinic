import 'dart:io';
import 'dart:ui' as ui;
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;

// ═══════════════════════════════════════════════════════════════════
// MEDICAL FILES SCREEN v2.4
// FIXED: SliverFillRemaining empty state overflow | Stat card overflow
// Responsive: Mobile / Tablet / Laptop / Desktop
// Supabase Storage | Real Upload | Image/Doc/Xray | Full UX
// ═══════════════════════════════════════════════════════════════════

class MedicalFilesScreen extends ConsumerStatefulWidget {
  const MedicalFilesScreen({super.key});

  @override
  ConsumerState<MedicalFilesScreen> createState() => _MedicalFilesScreenState();
}

class _MedicalFilesScreenState extends ConsumerState<MedicalFilesScreen>
    with SingleTickerProviderStateMixin {
  // ─── Data ───
  List<Map<String, dynamic>> _files = [];
  List<Map<String, dynamic>> _patients = [];
  List<Map<String, dynamic>> _filtered = [];
  bool _loading = true;
  String _search = '';
  String _filterType = 'all';
  String? _doctorId;

  // ─── Animation ───
  late AnimationController _animCtrl;

  // ─── Dialog State ───
  bool _isUploadDialogOpen = false;

  // ─── Colors ───
  static const Color _bgDark = Color(0xFF0B0F1A);
  static const Color _surfaceDark = Color(0xFF151B2E);
  static const Color _accentBlue = Color(0xFF3B82F6);
  static const Color _accentGreen = Color(0xFF10B981);
  static const Color _accentAmber = Color(0xFFF59E0B);
  static const Color _accentRose = Color(0xFFF43F5E);
  static const Color _accentPurple = Color(0xFF8B5CF6);

  // ─── File Types ───
  final List<Map<String, dynamic>> _fileTypes = [
    {
      'id': 'all',
      'label': 'الكل',
      'icon': Icons.folder_outlined,
      'color': Colors.white
    },
    {
      'id': 'xray',
      'label': 'أشعة',
      'icon': Icons.image_outlined,
      'color': _accentBlue
    },
    {
      'id': 'prescription',
      'label': 'وصفات',
      'icon': Icons.medication_outlined,
      'color': _accentGreen
    },
    {
      'id': 'treatment_plan',
      'label': 'خطط علاج',
      'icon': Icons.edit_note_outlined,
      'color': _accentAmber
    },
    {
      'id': 'photo',
      'label': 'صور',
      'icon': Icons.photo_camera_outlined,
      'color': _accentRose
    },
    {
      'id': 'document',
      'label': 'وثائق',
      'icon': Icons.description_outlined,
      'color': _accentPurple
    },
  ];

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));
    _load();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  // ═══════════════════════════════════════════════════════════
  // DATA LOADING
  // ═══════════════════════════════════════════════════════════
  Future<void> _load() async {
    try {
      setState(() => _loading = true);

      final session = Supabase.instance.client.auth.currentSession;
      if (session == null) {
        if (mounted) setState(() => _loading = false);
        return;
      }

      final doctorRow = await Supabase.instance.client
          .from('doctors')
          .select('id')
          .eq('auth_id', session.user.id)
          .single();

      _doctorId = doctorRow['id'] as String;

      final [filesData, patientsData] = await Future.wait([
        Supabase.instance.client
            .from('medical_files')
            .select('*, patients(id, first_name, last_name, phone)')
            .eq('doctor_id', _doctorId!)
            .order('created_at', ascending: false),
        Supabase.instance.client
            .from('patients')
            .select('id, first_name, last_name')
            .eq('doctor_id', _doctorId!),
      ]);

      if (!mounted) return;

      setState(() {
        _files = List<Map<String, dynamic>>.from(filesData);
        _patients = List<Map<String, dynamic>>.from(patientsData);
        _loading = false;
        _applyFilter();
      });

      _animCtrl.forward(from: 0);
    } catch (e) {
      debugPrint('Error loading: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  void _applyFilter() {
    _filtered = _files.where((f) {
      final patient = f['patients'] as Map<String, dynamic>?;
      final patName =
          '${patient?['first_name'] ?? ''} ${patient?['last_name'] ?? ''}';
      final fileName = f['file_name']?.toString() ?? '';
      final fileType = f['file_type']?.toString() ?? '';

      final matchSearch = _search.isEmpty ||
          patName.toLowerCase().contains(_search.toLowerCase()) ||
          fileName.toLowerCase().contains(_search.toLowerCase());
      final matchType = _filterType == 'all' || fileType == _filterType;

      return matchSearch && matchType;
    }).toList();
  }

  // ═══════════════════════════════════════════════════════════
  // UPLOAD
  // ═══════════════════════════════════════════════════════════
  Future<void> _pickAndUpload({
    required String patientId,
    required String fileType,
    required String description,
    required String notes,
  }) async {
    try {
      Uint8List? fileBytes;
      String fileName = '';

      if (fileType == 'photo' || fileType == 'xray') {
        final picker = ImagePicker();
        final XFile? img = await picker.pickImage(
            source: ImageSource.gallery, imageQuality: 85);
        if (img == null) return;
        fileName = p.basename(img.path);
        fileBytes = await img.readAsBytes();
      } else {
        final result = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['pdf', 'doc', 'docx', 'jpg', 'jpeg', 'png'],
          withData: kIsWeb,
        );
        if (result == null || result.files.isEmpty) return;
        final pf = result.files.first;
        fileName = pf.name;
        fileBytes = kIsWeb ? pf.bytes : await File(pf.path!).readAsBytes();
      }

      if (fileBytes == null) return;

      _isUploadDialogOpen = true;
      if (mounted)
        showDialog(
            context: context,
            barrierDismissible: false,
            builder: (_) => _buildUploadDialog());

      final ext = p.extension(fileName).toLowerCase();
      final storagePath =
          'medical_files/$_doctorId/$patientId/${DateTime.now().millisecondsSinceEpoch}_$fileName';

      await Supabase.instance.client.storage.from('medical-files').uploadBinary(
            storagePath,
            fileBytes,
            fileOptions: const FileOptions(cacheControl: '3600', upsert: false),
          );

      final fileUrl = Supabase.instance.client.storage
          .from('medical-files')
          .getPublicUrl(storagePath);

      await Supabase.instance.client.from('medical_files').insert({
        'doctor_id': _doctorId,
        'patient_id': patientId,
        'file_name': description.isNotEmpty ? description : fileName,
        'file_type': fileType,
        'file_url': fileUrl,
        'file_size': fileBytes.length,
        'file_extension': ext,
        'notes': notes.isEmpty ? null : notes,
        'storage_path': storagePath,
        'created_at': DateTime.now().toIso8601String(),
      });

      if (mounted && _isUploadDialogOpen) {
        _isUploadDialogOpen = false;
        Navigator.of(context, rootNavigator: true).pop();
      }

      _load();
      _showSuccess('تم رفع الملف بنجاح!');
    } catch (e) {
      if (mounted && _isUploadDialogOpen) {
        _isUploadDialogOpen = false;
        Navigator.of(context, rootNavigator: true).pop();
      }
      debugPrint('Upload error: $e');
      _showError('فشل رفع الملف: ${e.toString()}');
    }
  }

  // ═══════════════════════════════════════════════════════════
  // DELETE
  // ═══════════════════════════════════════════════════════════
  Future<void> _deleteFile(Map<String, dynamic> file) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: _surfaceDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                      color: _accentRose.withValues(alpha: 0.12),
                      shape: BoxShape.circle),
                  child: const Icon(Icons.delete_outline,
                      color: _accentRose, size: 32),
                ),
                const SizedBox(height: 16),
                const Text('حذف الملف',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(
                    'هل أنت متأكد من حذف\n"${file['file_name']}"؟\nلا يمكن التراجع!',
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.6),
                        fontSize: 14),
                    textAlign: TextAlign.center),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('إلغاء',
                            style: TextStyle(color: Colors.white60)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        style: ElevatedButton.styleFrom(
                            backgroundColor: _accentRose,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12))),
                        child: const Text('حذف',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (confirmed != true) return;

    try {
      bool isDeleteDialogOpen = true;
      showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => const Center(
              child: CircularProgressIndicator(color: _accentRose)));

      final storagePath = file['storage_path']?.toString();
      if (storagePath != null && storagePath.isNotEmpty) {
        await Supabase.instance.client.storage
            .from('medical-files')
            .remove([storagePath]);
      }

      await Supabase.instance.client
          .from('medical_files')
          .delete()
          .eq('id', file['id']);

      if (mounted && isDeleteDialogOpen) {
        isDeleteDialogOpen = false;
        Navigator.of(context, rootNavigator: true).pop();
      }

      _load();
      _showSuccess('تم حذف الملف');
    } catch (e) {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
      _showError('فشل الحذف: ${e.toString()}');
    }
  }

  // ═══════════════════════════════════════════════════════════
  // SHARE
  // ═══════════════════════════════════════════════════════════
  Future<void> _shareFile(Map<String, dynamic> file) async {
    final url = file['file_url']?.toString() ?? '';
    final name = file['file_name']?.toString() ?? 'ملف طبي';
    await Share.share('ملف طبي: $name\n$url', subject: name);
  }

  // ═══════════════════════════════════════════════════════════
  // BOTTOM SHEETS
  // ═══════════════════════════════════════════════════════════
  void _showUploadSheet() {
    if (_patients.isEmpty) {
      _showError('يجب إضافة مرضى أولاًّ قبل رفع الملفات');
      return;
    }

    final formKey = GlobalKey<FormState>();
    String? selPat = _patients.first['id']?.toString();
    String selType = 'xray';
    final descCtrl = TextEditingController();
    final notesCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => _buildBottomSheetWrapper(
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSheetHeader(
                      icon: Icons.cloud_upload_rounded,
                      title: 'رفع ملف طبي',
                      color: _accentBlue),
                  const SizedBox(height: 24),
                  _buildDropdown(
                    value: selPat,
                    label: 'اختر المريض',
                    icon: Icons.person_outline,
                    items: _patients.map((pat) {
                      final name =
                          '${pat['first_name'] ?? ''} ${pat['last_name'] ?? ''}'
                              .trim();
                      return DropdownMenuItem<String>(
                          value: pat['id']?.toString(),
                          child: Text(name.isNotEmpty ? name : 'مريض'));
                    }).toList(),
                    onChanged: (v) => setSheet(() => selPat = v),
                  ),
                  const SizedBox(height: 16),
                  _buildSectionLabel('نوع الملف'),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: _fileTypes.skip(1).map((type) {
                      final isSel = selType == type['id'];
                      final col = type['color'] as Color;
                      return GestureDetector(
                        onTap: () =>
                            setSheet(() => selType = type['id'] as String),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: isSel ? col.withValues(alpha: 0.2) : _bgDark,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color: isSel
                                    ? col
                                    : Colors.white.withValues(alpha: 0.08),
                                width: 1.5),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(type['icon'] as IconData,
                                  size: 16,
                                  color: isSel
                                      ? col
                                      : Colors.white.withValues(alpha: 0.4)),
                              const SizedBox(width: 6),
                              Text(type['label'] as String,
                                  style: TextStyle(
                                      fontSize: 13,
                                      color: isSel
                                          ? Colors.white
                                          : Colors.white.withValues(alpha: 0.4),
                                      fontWeight: isSel
                                          ? FontWeight.bold
                                          : FontWeight.normal)),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  _buildTextField(
                    ctrl: descCtrl,
                    label: 'وصف الملف (مثال: أشعة بانوراما)',
                    icon: Icons.label_outline,
                    validator: (v) =>
                        (v == null || v.isEmpty) ? 'الوصف مطلوب' : null,
                  ),
                  const SizedBox(height: 12),
                  _buildTextField(
                    ctrl: notesCtrl,
                    label: 'ملاحظات إضافية (اختياري)',
                    icon: Icons.notes_outlined,
                    maxLines: 2,
                  ),
                  const SizedBox(height: 24),
                  _buildGradientButton(
                    label: 'اختر ملف من الجهاز',
                    icon: Icons.folder_open_rounded,
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;
                      if (selPat == null) {
                        _showError('يرجى اختيار المريض');
                        return;
                      }
                      Navigator.pop(ctx);
                      await _pickAndUpload(
                          patientId: selPat!,
                          fileType: selType,
                          description: descCtrl.text,
                          notes: notesCtrl.text);
                    },
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showFileDetails(Map<String, dynamic> file) {
    final patient = file['patients'] as Map<String, dynamic>?;
    final patName =
        '${patient?['first_name'] ?? ''} ${patient?['last_name'] ?? ''}'.trim();
    final fileName = file['file_name']?.toString() ?? 'ملف';
    final fileType = file['file_type']?.toString() ?? 'document';
    final notes = file['notes']?.toString() ?? '';
    final fileUrl = file['file_url']?.toString() ?? '';
    final fileSize = file['file_size'] as int? ?? 0;
    final createdAt =
        DateTime.tryParse(file['created_at'] ?? '') ?? DateTime.now();

    final typeInfo = _fileTypes.firstWhere((t) => t['id'] == fileType,
        orElse: () => _fileTypes.last);
    final col = typeInfo['color'] as Color;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => _buildBottomSheetWrapper(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                        color: col.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(16)),
                    child: Icon(typeInfo['icon'] as IconData,
                        color: col, size: 28),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(fileName,
                            style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: Colors.white),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                              color: col.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6)),
                          child: Text(typeInfo['label'] as String,
                              style: TextStyle(
                                  fontSize: 11,
                                  color: col,
                                  fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if ((fileType == 'xray' || fileType == 'photo') &&
                  fileUrl.isNotEmpty)
                Container(
                  height: 200,
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                      color: _bgDark, borderRadius: BorderRadius.circular(14)),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.network(
                      fileUrl,
                      fit: BoxFit.cover,
                      loadingBuilder: (_, child, progress) => progress == null
                          ? child
                          : const Center(
                              child: CircularProgressIndicator(
                                  color: _accentBlue)),
                      errorBuilder: (_, __, ___) => Center(
                          child: Icon(Icons.broken_image_outlined,
                              size: 48,
                              color: Colors.white.withValues(alpha: 0.2))),
                    ),
                  ),
                ),
              _detailRow(Icons.person_outline, 'المريض',
                  patName.isNotEmpty ? patName : 'غير معروف'),
              _detailRow(Icons.calendar_today_outlined, 'تاريخ الرفع',
                  DateFormat('yyyy/MM/dd').format(createdAt)),
              _detailRow(
                  Icons.data_usage_outlined, 'الحجم', _formatSize(fileSize)),
              if (notes.isNotEmpty)
                _detailRow(Icons.notes_outlined, 'ملاحظات', notes),
              const SizedBox(height: 20),
              const Divider(color: Colors.white12),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                      child: _actionBtn(
                          label: 'مشاركة',
                          icon: Icons.share_rounded,
                          color: _accentGreen,
                          onTap: () {
                            Navigator.pop(ctx);
                            _shareFile(file);
                          })),
                  const SizedBox(width: 12),
                  Expanded(
                      child: _actionBtn(
                          label: 'حذف',
                          icon: Icons.delete_outline,
                          color: _accentRose,
                          onTap: () {
                            Navigator.pop(ctx);
                            _deleteFile(file);
                          })),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // BUILD
  // ═══════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmall = screenWidth < 360;
    final isMedium = screenWidth < 600;
    final isLarge = screenWidth >= 900;

    // FIXED: Dynamic expanded height — enough space for stat cards
    final expandedHeight = isSmall
        ? 200.0
        : isMedium
            ? 220.0
            : isLarge
                ? 260.0
                : 240.0;

    return Scaffold(
      backgroundColor: _bgDark,
      body: RefreshIndicator(
        onRefresh: _load,
        color: _accentBlue,
        backgroundColor: _surfaceDark,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            _buildSliverAppBar(expandedHeight, isSmall, isMedium),
            _buildFilterSection(),
            _buildContent(),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'medicalFilesFab',
        onPressed: _showUploadSheet,
        backgroundColor: _accentBlue,
        elevation: 8,
        icon: const Icon(Icons.cloud_upload_rounded, color: Colors.white),
        label: Text(isSmall ? 'رفع' : 'رفع ملف',
            style: const TextStyle(
                fontWeight: FontWeight.bold, color: Colors.white)),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // FIXED: SliverAppBar with safe padding & dynamic height
  // ═══════════════════════════════════════════════════════════
  Widget _buildSliverAppBar(
      double expandedHeight, bool isSmall, bool isMedium) {
    return SliverAppBar(
      expandedHeight: expandedHeight,
      floating: true,
      pinned: true,
      elevation: 0,
      backgroundColor: _bgDark,
      leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white),
          onPressed: () => context.go('/home')),
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.only(right: 16, bottom: 12),
        title: const Text('الملفات الطبية',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.white)),
        background: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF1E3A5F), Color(0xFF0B0F1A)]),
          ),
          child: SafeArea(
            // FIXED: Small padding so Row has enough vertical space
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: _loading
                  ? const SizedBox()
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final screenWidth = constraints.maxWidth;
                        final showCompact = screenWidth < 340;
                        final showLimited = screenWidth < 480;

                        return SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              _statCard(
                                  '${_files.length}',
                                  showCompact ? 'الملفات' : 'إجمالي الملفات',
                                  Icons.folder_rounded,
                                  _accentBlue,
                                  showCompact),
                              const SizedBox(width: 8),
                              _statCard(
                                  '${_countType('xray')}',
                                  'أشعة',
                                  Icons.image_outlined,
                                  _accentAmber,
                                  showCompact),
                              if (!showCompact) ...[
                                const SizedBox(width: 8),
                                _statCard(
                                    '${_countType('photo')}',
                                    'صور',
                                    Icons.photo_camera_outlined,
                                    _accentRose,
                                    showCompact),
                              ],
                              if (!showLimited) ...[
                                const SizedBox(width: 8),
                                _statCard(
                                    '${_countType('prescription')}',
                                    'وصفات',
                                    Icons.medication_outlined,
                                    _accentGreen,
                                    showCompact),
                                const SizedBox(width: 8),
                                _statCard(
                                    '${_countType('document')}',
                                    'وثائق',
                                    Icons.description_outlined,
                                    _accentPurple,
                                    showCompact),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterSection() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          children: [
            Container(
              decoration: BoxDecoration(
                  color: _surfaceDark,
                  borderRadius: BorderRadius.circular(16),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: 0.07))),
              child: Directionality(
                textDirection: ui.TextDirection.rtl,
                child: TextField(
                  style: const TextStyle(color: Colors.white),
                  onChanged: (v) => setState(() {
                    _search = v;
                    _applyFilter();
                  }),
                  decoration: InputDecoration(
                    prefixIcon:
                        const Icon(Icons.search, color: Color(0xFF94A3B8)),
                    hintText: 'ابحث باسم المريض أو الملف...',
                    hintStyle: TextStyle(
                        color: Colors.white.withValues(alpha: 0.3),
                        fontSize: 14),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 40,
              child: Directionality(
                textDirection: ui.TextDirection.rtl,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _fileTypes.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final type = _fileTypes[i];
                    final isSel = _filterType == type['id'];
                    final col = type['color'] as Color;
                    return GestureDetector(
                      onTap: () => setState(() {
                        _filterType = type['id'] as String;
                        _applyFilter();
                      }),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color:
                              isSel ? col.withValues(alpha: 0.2) : _surfaceDark,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                              color: isSel
                                  ? col
                                  : Colors.white.withValues(alpha: 0.08),
                              width: 1.5),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(type['icon'] as IconData,
                                size: 15,
                                color: isSel
                                    ? col
                                    : Colors.white.withValues(alpha: 0.5)),
                            const SizedBox(width: 5),
                            Text(type['label'] as String,
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: isSel
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    color: isSel
                                        ? col
                                        : Colors.white.withValues(alpha: 0.5))),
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
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // FIXED: Empty state uses SliverFillRemaining with hasScrollBody: false
  // ═══════════════════════════════════════════════════════════
  Widget _buildContent() {
    if (_loading) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: _accentBlue, strokeWidth: 2),
              SizedBox(height: 16),
              Text('جارٍ تحميل الملفات...',
                  style: TextStyle(color: Colors.white38, fontSize: 14)),
            ],
          ),
        ),
      );
    }

    if (_filtered.isEmpty) {
      // FIXED: hasScrollBody: false lets SliverFillRemaining give all space to child
      // Center positions the min-height Column in the middle
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(child: _buildEmpty()),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (_, i) => _buildFileCard(_filtered[i], i),
          childCount: _filtered.length,
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // FILE CARD — FIXED: overflow-safe for all screen sizes
  // ═══════════════════════════════════════════════════════════
  Widget _buildFileCard(Map<String, dynamic> file, int index) {
    final patient = file['patients'] as Map<String, dynamic>?;
    final patName =
        '${patient?['first_name'] ?? ''} ${patient?['last_name'] ?? ''}'.trim();
    final fileName = file['file_name']?.toString() ?? 'ملف';
    final fileType = file['file_type']?.toString() ?? 'document';
    final fileUrl = file['file_url']?.toString() ?? '';
    final fileSize = file['file_size'] as int? ?? 0;
    final createdAt =
        DateTime.tryParse(file['created_at'] ?? '') ?? DateTime.now();

    final typeInfo = _fileTypes.firstWhere((t) => t['id'] == fileType,
        orElse: () => _fileTypes.last);
    final col = typeInfo['color'] as Color;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 250 + (index * 40).clamp(0, 400)),
      curve: Curves.easeOutCubic,
      builder: (_, anim, __) => Opacity(
        opacity: anim,
        child: Transform.translate(
          offset: Offset(0, 16 * (1 - anim)),
          child: GestureDetector(
            onTap: () => _showFileDetails(file),
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: _surfaceDark,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 8,
                      offset: const Offset(0, 4))
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if ((fileType == 'xray' || fileType == 'photo') &&
                        fileUrl.isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(fileUrl,
                            width: 56,
                            height: 56,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => _fileIcon(typeInfo)),
                      )
                    else
                      _fileIcon(typeInfo),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(fileName,
                              style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 4),
                          Text(patName.isNotEmpty ? patName : 'مريض غير معروف',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.white.withValues(alpha: 0.5)),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                      color: col.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(6)),
                                  child: Text(typeInfo['label'] as String,
                                      style: TextStyle(
                                          fontSize: 10,
                                          color: col,
                                          fontWeight: FontWeight.bold),
                                      overflow: TextOverflow.ellipsis),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(_formatSize(fileSize),
                                  style: TextStyle(
                                      fontSize: 11,
                                      color:
                                          Colors.white.withValues(alpha: 0.3))),
                              const Spacer(),
                              Text(DateFormat('yyyy/MM/dd').format(createdAt),
                                  style: TextStyle(
                                      fontSize: 11,
                                      color:
                                          Colors.white.withValues(alpha: 0.3))),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(Icons.arrow_forward_ios_rounded,
                        color: Colors.white.withValues(alpha: 0.2), size: 14),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // HELPER WIDGETS
  // ═══════════════════════════════════════════════════════════
  Widget _buildBottomSheetWrapper({required Widget child}) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isWide = screenWidth > 600;

    return Container(
      decoration: BoxDecoration(
          color: _surfaceDark,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
      padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
          top: 16,
          left: 20,
          right: 20),
      child: SafeArea(
          child: Center(
        child: ConstrainedBox(
          constraints: isWide
              ? const BoxConstraints(maxWidth: 600)
              : const BoxConstraints(),
          child:
              Directionality(textDirection: ui.TextDirection.rtl, child: child),
        ),
      )),
    );
  }

  Widget _buildSheetHeader(
      {required IconData icon, required String title, Color? color}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(
            child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2)))),
        const SizedBox(height: 20),
        Row(
          children: [
            Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: (color ?? _accentBlue).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: color ?? _accentBlue, size: 22)),
            const SizedBox(width: 12),
            Text(title,
                style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white)),
          ],
        ),
      ],
    );
  }

  Widget _buildSectionLabel(String text) {
    return Text(text,
        style: const TextStyle(
            color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold));
  }

  Widget _buildGradientButton(
      {required String label,
      required IconData icon,
      required VoidCallback onPressed}) {
    return Container(
      decoration: BoxDecoration(
        gradient:
            const LinearGradient(colors: [_accentBlue, Color(0xFF1D4ED8)]),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
              color: _accentBlue.withValues(alpha: 0.3),
              blurRadius: 12,
              offset: const Offset(0, 4))
        ],
      ),
      child: ElevatedButton.icon(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14))),
        icon: Icon(icon, color: Colors.white),
        label: Text(label,
            style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.white)),
      ),
    );
  }

  Widget _fileIcon(Map<String, dynamic> typeInfo) {
    final col = typeInfo['color'] as Color;
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
          color: col.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: col.withValues(alpha: 0.25))),
      child: Center(
          child: Icon(typeInfo['icon'] as IconData, color: col, size: 26)),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // FIXED: Empty state — mainAxisSize: min prevents overflow
  // ═══════════════════════════════════════════════════════════
  Widget _buildEmpty() {
    return Column(
      mainAxisSize: MainAxisSize.min, // ← CRITICAL FIX
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.04),
                shape: BoxShape.circle),
            child: Icon(Icons.folder_open_outlined,
                size: 72, color: Colors.white.withValues(alpha: 0.12))),
        const SizedBox(height: 20),
        Text('لا توجد ملفات',
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white.withValues(alpha: 0.4))),
        const SizedBox(height: 8),
        Text('اضغط "رفع ملف" لإضافة أول ملف طبي',
            style: TextStyle(
                fontSize: 13, color: Colors.white.withValues(alpha: 0.25))),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════
  // FIXED: Responsive stat card — tight layout, mainAxisSize: min
  // ═══════════════════════════════════════════════════════════
  Widget _statCard(
      String value, String label, IconData icon, Color color, bool isCompact) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: isCompact ? 52 : 68,
        maxWidth: isCompact ? 78 : 96,
      ),
      child: Container(
        padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 4 : 8, vertical: isCompact ? 4 : 6),
        decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.2))),
        child: Column(
          mainAxisSize: MainAxisSize.min, // ← CRITICAL FIX
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: isCompact ? 12 : 16),
            SizedBox(height: isCompact ? 1 : 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value,
                  style: TextStyle(
                      fontSize: isCompact ? 11 : 14,
                      fontWeight: FontWeight.w800,
                      color: Colors.white)),
            ),
            SizedBox(height: isCompact ? 0 : 1),
            Text(label,
                style: TextStyle(
                    fontSize: isCompact ? 7 : 9,
                    color: Colors.white.withValues(alpha: 0.6)),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.white38),
          const SizedBox(width: 10),
          Text(label,
              style: TextStyle(
                  fontSize: 13, color: Colors.white.withValues(alpha: 0.5))),
          const Spacer(),
          Flexible(
              child: Text(value,
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.white),
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
  }

  Widget _actionBtn(
      {required String label,
      required IconData icon,
      required Color color,
      required VoidCallback onTap}) {
    return ElevatedButton.icon(
      onPressed: onTap,
      style: ElevatedButton.styleFrom(
        backgroundColor: color.withValues(alpha: 0.15),
        foregroundColor: color,
        elevation: 0,
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: color.withValues(alpha: 0.3))),
      ),
      icon: Icon(icon, size: 18),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
    );
  }

  Widget _buildTextField({
    required TextEditingController ctrl,
    required String label,
    required IconData icon,
    String? Function(String?)? validator,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: ctrl,
      validator: validator,
      maxLines: maxLines,
      style: const TextStyle(color: Colors.white),
      textAlign: TextAlign.right,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white54, fontSize: 13),
        prefixIcon: Icon(icon, color: _accentBlue, size: 20),
        filled: true,
        fillColor: _bgDark,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide:
                BorderSide(color: Colors.white.withValues(alpha: 0.06))),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _accentBlue, width: 1.5)),
      ),
    );
  }

  Widget _buildDropdown({
    required String? value,
    required String label,
    required IconData icon,
    required List<DropdownMenuItem<String>> items,
    required Function(String?) onChanged,
  }) {
    return DropdownButtonFormField<String>(
      value: value,
      dropdownColor: _bgDark,
      style: const TextStyle(color: Colors.white, fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white54),
        prefixIcon: Icon(icon, color: _accentBlue),
        filled: true,
        fillColor: _bgDark,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide:
                BorderSide(color: Colors.white.withValues(alpha: 0.06))),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _accentBlue, width: 1.5)),
      ),
      items: items,
      onChanged: onChanged,
    );
  }

  Widget _buildUploadDialog() {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
            color: _surfaceDark, borderRadius: BorderRadius.circular(20)),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: _accentBlue, strokeWidth: 3),
            SizedBox(height: 16),
            Text('جارٍ رفع الملف...',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold)),
            SizedBox(height: 4),
            Text('يرجى الانتظار',
                style: TextStyle(color: Colors.white38, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // PURE HELPERS
  // ═══════════════════════════════════════════════════════════
  int _countType(String type) =>
      _files.where((f) => f['file_type'] == type).length;

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  void _showSuccess(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Row(children: [
        const Icon(Icons.check_circle, color: Colors.white),
        const SizedBox(width: 10),
        Expanded(child: Text(msg))
      ]),
      backgroundColor: _accentGreen,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.all(16),
      duration: const Duration(seconds: 3),
    ));
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Row(children: [
        const Icon(Icons.error_outline, color: Colors.white),
        const SizedBox(width: 10),
        Expanded(child: Text(msg))
      ]),
      backgroundColor: _accentRose,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.all(16),
      duration: const Duration(seconds: 4),
    ));
  }
}
