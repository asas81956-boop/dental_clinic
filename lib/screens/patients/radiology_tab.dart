import 'package:dental_clinic/screens/dicom_viewer_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';

class RadiologyTab extends ConsumerStatefulWidget {
  final Map<String, dynamic> patient;
  const RadiologyTab({super.key, required this.patient});

  @override
  ConsumerState<RadiologyTab> createState() => _RadiologyTabState();
}

class _RadiologyTabState extends ConsumerState<RadiologyTab> {
  List<Map<String, dynamic>> _xrays = [];
  List<Map<String, dynamic>> _folders = [];
  bool _loading = true;
  bool _uploading = false;

  String? _currentFolderId;
  String _currentFolderName = 'كل الأشعة';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    await Future.wait([_loadFolders(), _loadXrays()]);
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadFolders() async {
    try {
      final data = await Supabase.instance.client
          .from('xray_folders')
          .select('*')
          .eq('patient_id', widget.patient['id'])
          .order('created_at', ascending: false);

      if (mounted) {
        setState(() => _folders = List<Map<String, dynamic>>.from(data));
      }
    } catch (e) {
      debugPrint('Error loading folders: $e');
    }
  }

  // ✅ إصلاح: كل eq قبل order
  Future<void> _loadXrays() async {
    try {
      var query = Supabase.instance.client
          .from('xrays')
          .select('*')
          .eq('patient_id', widget.patient['id']);

      if (_currentFolderId != null) {
        query = query.eq('folder_id', _currentFolderId!);
      }

      final data = await query.order('created_at', ascending: false);

      if (mounted) {
        setState(() => _xrays = List<Map<String, dynamic>>.from(data));
      }
    } catch (e) {
      if (mounted) _showSnackBar('خطأ في تحميل الصور: $e', isError: true);
    }
  }

  void _openDicomViewer() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DicomViewerScreen(
          patientId: widget.patient['id'],
          patientName: widget.patient['name'] ?? '',
        ),
      ),
    );
  }

  Future<void> _createFolder() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('فولدر جديد', style: TextStyle(fontFamily: 'Cairo')),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'اسم الفولدر (مثال: أشعة بانوراما)',
            hintStyle: TextStyle(fontFamily: 'Cairo'),
          ),
          style: const TextStyle(fontFamily: 'Cairo'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
          ),
          FilledButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                Navigator.pop(ctx, controller.text.trim());
              }
            },
            child: const Text('إنشاء', style: TextStyle(fontFamily: 'Cairo')),
          ),
        ],
      ),
    );

    if (result == null || result.isEmpty) return;

    try {
      await Supabase.instance.client.from('xray_folders').insert({
        'patient_id': widget.patient['id'],
        'name': result,
        'created_at': DateTime.now().toIso8601String(),
      });
      _showSnackBar('تم إنشاء الفولدر ✅');
      await _loadFolders();
    } catch (e) {
      _showSnackBar('خطأ: $e', isError: true);
    }
  }

  Future<void> _pickAndUploadXray() async {
    if (_uploading) return;

    final picker = ImagePicker();
    final pickedFiles = await picker.pickMultiImage(
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );

    if (pickedFiles.isEmpty) return;
    setState(() => _uploading = true);

    int successCount = 0;
    for (final pickedFile in pickedFiles) {
      try {
        final bytes = await pickedFile.readAsBytes();
        final fileName =
            '${DateTime.now().millisecondsSinceEpoch}_${widget.patient['id']}.jpg';
        final path = 'xrays/${widget.patient['id']}/$fileName';

        await Supabase.instance.client.storage
            .from('xrays')
            .uploadBinary(path, bytes);

        final publicUrl =
            Supabase.instance.client.storage.from('xrays').getPublicUrl(path);

        final doctorData = await Supabase.instance.client
            .from('doctors')
            .select('id')
            .eq('auth_id', Supabase.instance.client.auth.currentUser!.id)
            .single();

        await Supabase.instance.client.from('xrays').insert({
          'patient_id': widget.patient['id'],
          'doctor_id': doctorData['id'],
          'folder_id': _currentFolderId,
          'appointment_id': null,
          'xray_type': 'general',
          'image_url': publicUrl,
          'image_size': bytes.length,
          'notes': '',
          'tooth_number': null,
          'taken_date': DateTime.now().toIso8601String().split('T')[0],
          'description': 'صورة أشعة جديدة',
          'created_at': DateTime.now().toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
        });
        successCount++;
      } catch (e) {
        debugPrint('Upload error: $e');
      }
    }

    if (mounted) {
      setState(() => _uploading = false);
      await _loadXrays();
      _showSnackBar('تم رفع $successCount من ${pickedFiles.length} صورة ✅');
    }
  }

  Future<void> _deleteXray(Map<String, dynamic> xray) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تأكيد الحذف', style: TextStyle(fontFamily: 'Cairo')),
        content: const Text('هل أنت متأكد من حذف هذه الصورة؟',
            style: TextStyle(fontFamily: 'Cairo')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('حذف', style: TextStyle(fontFamily: 'Cairo')),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final url = xray['image_url'] as String;
      final fileName = url.split('/').last;
      final path = 'xrays/${widget.patient['id']}/$fileName';

      await Supabase.instance.client.storage.from('xrays').remove([path]);
      await Supabase.instance.client
          .from('xrays')
          .delete()
          .eq('id', xray['id']);

      _showSnackBar('تم الحذف ✅');
      await _loadXrays();
    } catch (e) {
      _showSnackBar('خطأ في الحذف: $e', isError: true);
    }
  }

  Future<void> _deleteFolder(Map<String, dynamic> folder) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تأكيد الحذف', style: TextStyle(fontFamily: 'Cairo')),
        content: const Text(
          'سيتم حذف الفولدر ونقل الصور إلى "كل الأشعة". هل أنت متأكد؟',
          style: TextStyle(fontFamily: 'Cairo'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('حذف', style: TextStyle(fontFamily: 'Cairo')),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await Supabase.instance.client
          .from('xrays')
          .update({'folder_id': null}).eq('folder_id', folder['id']);

      await Supabase.instance.client
          .from('xray_folders')
          .delete()
          .eq('id', folder['id']);

      if (_currentFolderId == folder['id']) {
        _currentFolderId = null;
        _currentFolderName = 'كل الأشعة';
      }

      _showSnackBar('تم حذف الفولدر ✅');
      await _loadData();
    } catch (e) {
      _showSnackBar('خطأ: $e', isError: true);
    }
  }

  Future<void> _moveXrayToFolder(Map<String, dynamic> xray) async {
    final selectedFolder = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('نقل إلى', style: TextStyle(fontFamily: 'Cairo')),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                leading: const Icon(Icons.folder_open),
                title: const Text('كل الأشعة (بدون فولدر)',
                    style: TextStyle(fontFamily: 'Cairo')),
                onTap: () => Navigator.pop(ctx, 'root'),
              ),
              const Divider(),
              ..._folders.map((f) => ListTile(
                    leading: const Icon(Icons.folder, color: Colors.amber),
                    title: Text(f['name'],
                        style: const TextStyle(fontFamily: 'Cairo')),
                    onTap: () => Navigator.pop(ctx, f['id'] as String),
                  )),
            ],
          ),
        ),
      ),
    );

    if (selectedFolder == null) return;

    try {
      final newFolderId = selectedFolder == 'root' ? null : selectedFolder;
      await Supabase.instance.client
          .from('xrays')
          .update({'folder_id': newFolderId}).eq('id', xray['id']);

      _showSnackBar('تم النقل ✅');
      await _loadXrays();
    } catch (e) {
      _showSnackBar('خطأ: $e', isError: true);
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontFamily: 'Cairo')),
        backgroundColor: isError ? Colors.redAccent : Colors.green,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: Colors.blueAccent),
            SizedBox(height: 16),
            Text(
              'جاري التحميل...',
              style: TextStyle(color: Colors.grey, fontFamily: 'Cairo'),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          _buildFolderBar(),
          Expanded(
            child: _xrays.isEmpty
                ? _buildEmptyState()
                : RefreshIndicator(
                    onRefresh: _loadData,
                    child: GridView.builder(
                      padding: const EdgeInsets.all(12),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 0.85,
                      ),
                      itemCount: _xrays.length,
                      itemBuilder: (ctx, i) => _buildXrayCard(_xrays[i]),
                    ),
                  ),
          ),
        ],
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // 🩻 زر DICOM Viewer
          FloatingActionButton.small(
            heroTag: 'dicom_btn',
            backgroundColor: const Color(0xFF10B981),
            tooltip: 'عارض DICOM',
            onPressed: _openDicomViewer,
            child: const Icon(Icons.medical_services, color: Colors.white),
          ),
          const SizedBox(height: 8),

          // 📁 زر فولدر جديد
          if (_currentFolderId == null)
            FloatingActionButton.small(
              heroTag: 'folder_btn',
              backgroundColor: Colors.amber,
              tooltip: 'فولدر جديد',
              onPressed: _createFolder,
              child: const Icon(Icons.create_new_folder, color: Colors.white),
            ),
          if (_currentFolderId == null) const SizedBox(height: 8),

          // 📷 زر رفع صور
          FloatingActionButton.extended(
            heroTag: 'upload_btn',
            backgroundColor: Colors.blueAccent,
            onPressed: _uploading ? null : _pickAndUploadXray,
            icon: _uploading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : const Icon(Icons.add_photo_alternate, color: Colors.white),
            label: Text(
              _uploading ? 'جاري الرفع...' : 'إضافة صورة',
              style: const TextStyle(color: Colors.white, fontFamily: 'Cairo'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFolderBar() {
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: ListView(
        scrollDirection: Axis.horizontal,
        reverse: true,
        children: [
          _buildFolderChip(
            label: 'كل الأشعة',
            icon: Icons.folder_copy,
            isActive: _currentFolderId == null,
            onTap: () {
              setState(() {
                _currentFolderId = null;
                _currentFolderName = 'كل الأشعة';
              });
              _loadXrays();
            },
          ),
          const SizedBox(width: 8),
          ..._folders.map((folder) => Padding(
                padding: const EdgeInsets.only(left: 8),
                child: _buildFolderChip(
                  label: folder['name'],
                  icon: Icons.folder,
                  isActive: _currentFolderId == folder['id'],
                  onTap: () {
                    setState(() {
                      _currentFolderId = folder['id'];
                      _currentFolderName = folder['name'];
                    });
                    _loadXrays();
                  },
                  onLongPress: () => _deleteFolder(folder),
                ),
              )),
        ],
      ),
    );
  }

  Widget _buildFolderChip({
    required String label,
    required IconData icon,
    required bool isActive,
    required VoidCallback onTap,
    VoidCallback? onLongPress,
  }) {
    return Material(
      color: isActive ? Colors.blueAccent : Colors.grey[200],
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: isActive ? Colors.white : Colors.grey[700],
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isActive ? Colors.white : Colors.grey[800],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            _currentFolderId == null
                ? Icons.image_not_supported
                : Icons.folder_open,
            size: 64,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16),
          Text(
            _currentFolderId == null
                ? "لا توجد صور أشعة حالياً"
                : "الفولدر فارغ",
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 16,
              fontFamily: 'Cairo',
            ),
          ),
          if (_currentFolderId == null) ...[
            const SizedBox(height: 8),
            Text(
              "اضغط على + لإضافة صورة جديدة",
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: 13,
                fontFamily: 'Cairo',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildXrayCard(Map<String, dynamic> xray) {
    return GestureDetector(
      onTap: () => _showFullImage(context, xray),
      onLongPress: () => _showXrayOptions(xray),
      child: Hero(
        tag: xray['image_url'],
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.12),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.network(
                  xray['image_url'],
                  fit: BoxFit.cover,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return Container(
                      color: Colors.grey[100],
                      child: Center(
                        child: CircularProgressIndicator(
                          value: loadingProgress.expectedTotalBytes != null
                              ? loadingProgress.cumulativeBytesLoaded /
                                  loadingProgress.expectedTotalBytes!
                              : null,
                          color: Colors.blueAccent,
                          strokeWidth: 2,
                        ),
                      ),
                    );
                  },
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      color: Colors.grey[200],
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.broken_image,
                              color: Colors.grey[400], size: 40),
                          const SizedBox(height: 8),
                          Text('خطأ في التحميل',
                              style: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: 12,
                                  fontFamily: 'Cairo')),
                        ],
                      ),
                    );
                  },
                ),
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          Colors.black.withOpacity(0.75),
                          Colors.transparent,
                        ],
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_today,
                            color: Colors.white70, size: 12),
                        const SizedBox(width: 4),
                        Text(
                          _formatDate(xray['created_at']),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontFamily: 'Cairo',
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.4),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.zoom_in,
                        color: Colors.white, size: 18),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showXrayOptions(Map<String, dynamic> xray) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.folder_copy, color: Colors.blue),
                title: const Text('نقل إلى فولدر',
                    style: TextStyle(fontFamily: 'Cairo')),
                onTap: () {
                  Navigator.pop(ctx);
                  _moveXrayToFolder(xray);
                },
              ),
              ListTile(
                leading: const Icon(Icons.medical_services,
                    color: Color(0xFF10B981)),
                title: const Text('فتح في DICOM Viewer',
                    style: TextStyle(fontFamily: 'Cairo')),
                onTap: () {
                  Navigator.pop(ctx);
                  _openDicomViewer();
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text('حذف', style: TextStyle(fontFamily: 'Cairo')),
                onTap: () {
                  Navigator.pop(ctx);
                  _deleteXray(xray);
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return '';
    try {
      final date = DateTime.parse(dateString);
      return '${date.day}/${date.month}/${date.year}';
    } catch (e) {
      return '';
    }
  }

  void _showFullImage(BuildContext context, Map<String, dynamic> xray) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            iconTheme: const IconThemeData(color: Colors.white),
            actions: [
              IconButton(
                icon: const Icon(Icons.medical_services,
                    color: Color(0xFF10B981)),
                tooltip: 'DICOM Viewer',
                onPressed: () {
                  Navigator.pop(context);
                  _openDicomViewer();
                },
              ),
              IconButton(
                icon: const Icon(Icons.folder_copy, color: Colors.white),
                tooltip: 'نقل',
                onPressed: () {
                  Navigator.pop(context);
                  _moveXrayToFolder(xray);
                },
              ),
              IconButton(
                icon: const Icon(Icons.delete, color: Colors.redAccent),
                tooltip: 'حذف',
                onPressed: () {
                  Navigator.pop(context);
                  _deleteXray(xray);
                },
              ),
            ],
          ),
          body: InteractiveViewer(
            minScale: 0.5,
            maxScale: 4.0,
            child: Center(
              child: Hero(
                tag: xray['image_url'],
                child: Image.network(
                  xray['image_url'],
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return const Icon(Icons.broken_image,
                        color: Colors.white, size: 100);
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
