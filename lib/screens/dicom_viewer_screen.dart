import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../models/dicom_models.dart';
import '../services/dicom_service.dart';
import '../widgets/dicom_interactive_viewer.dart';

class DicomViewerScreen extends StatefulWidget {
  final String patientId;
  final String patientName;

  const DicomViewerScreen({
    super.key,
    required this.patientId,
    required this.patientName,
  });

  @override
  State<DicomViewerScreen> createState() => _DicomViewerScreenState();
}

class _DicomViewerScreenState extends State<DicomViewerScreen> {
  final DicomService _dicomService = DicomService();
  List<DicomStudy> _studies = [];
  DicomStudy? _selectedStudy;
  bool _loading = false;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    _loadStudies();
  }

  Future<void> _loadStudies() async {
    setState(() => _loading = true);
    try {
      final studies = await _dicomService.getPatientStudies(widget.patientId);
      setState(() {
        _studies = studies;
        if (studies.isNotEmpty && _selectedStudy == null) {
          _selectedStudy = studies.first;
        }
      });
    } catch (e) {
      _showError('فشل تحميل الدراسات: $e');
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _uploadDicom() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['dcm'],
      withData: true,
    );

    if (result == null || result.files.isEmpty) return;

    setState(() => _uploading = true);
    try {
      final file = result.files.first;
      final bytes = file.bytes;

      if (bytes == null) {
        throw Exception('تعذر قراءة الملف');
      }

      await _dicomService.uploadDicom(
        patientId: widget.patientId,
        dicomBytes: bytes,
        fileName: file.name,
      );

      _showSuccess('تم رفع الملف بنجاح');
      await _loadStudies();
    } catch (e) {
      _showError('فشل رفع الملف: $e');
    } finally {
      setState(() => _uploading = false);
    }
  }

  Future<void> _deleteStudy(String studyId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('حذف الدراسة'),
        content: Text('هل أنت متأكد من حذف هذه الدراسة؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text('حذف'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await _dicomService.deleteStudy(studyId);
      _showSuccess('تم الحذف بنجاح');
      await _loadStudies();
      if (_selectedStudy?.id == studyId) {
        setState(() => _selectedStudy = null);
      }
    } catch (e) {
      _showError('فشل الحذف: $e');
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'عارض الأشعة',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            Text(
              widget.patientName,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w400),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF1A1A1A),
        elevation: 0,
        actions: [
          if (_uploading)
            Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white),
              ),
            )
          else
            IconButton(
              icon: Icon(Icons.add_photo_alternate),
              onPressed: _uploadDicom,
              tooltip: 'رفع DICOM جديد',
            ),
        ],
      ),
      body: Row(
        children: [
          // Sidebar - Studies list
          Container(
            width: 280,
            color: const Color(0xFF1A1A1A),
            child: Column(
              children: [
                Container(
                  padding: EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(Icons.folder_copy, color: Colors.blue, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'الدراسات (${_studies.length})',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(color: Colors.grey.shade800, height: 1),
                Expanded(
                  child: _loading
                      ? Center(child: CircularProgressIndicator())
                      : _studies.isEmpty
                          ? _buildEmptyState()
                          : ListView.builder(
                              itemCount: _studies.length,
                              itemBuilder: (context, index) {
                                final study = _studies[index];
                                final isSelected =
                                    _selectedStudy?.id == study.id;

                                return ListTile(
                                  leading: ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: Image.network(
                                      study.jpegUrl,
                                      width: 48,
                                      height: 48,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Container(
                                        width: 48,
                                        height: 48,
                                        color: Colors.grey.shade800,
                                        child: Icon(Icons.image,
                                            color: Colors.grey),
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    study.metadata.modality,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        study.metadata.studyDate,
                                        style: TextStyle(
                                          color: Colors.grey,
                                          fontSize: 11,
                                        ),
                                      ),
                                      Text(
                                        '${study.metadata.rows}x${study.metadata.columns}',
                                        style: TextStyle(
                                          color: Colors.grey.shade600,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ],
                                  ),
                                  trailing: isSelected
                                      ? Icon(Icons.check_circle,
                                          color: Colors.blue, size: 18)
                                      : null,
                                  selected: isSelected,
                                  selectedTileColor:
                                      Colors.blue.withValues(alpha: 0.1),
                                  onTap: () =>
                                      setState(() => _selectedStudy = study),
                                  onLongPress: () => _deleteStudy(study.id),
                                );
                              },
                            ),
                ),
              ],
            ),
          ),

          // Main viewer
          VerticalDivider(color: Colors.grey.shade800, width: 1),

          Expanded(
            child: _selectedStudy == null
                ? _buildNoSelection()
                : DicomInteractiveViewer(
                    imageUrl: _selectedStudy!.jpegUrl,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.folder_open,
            size: 48,
            color: Colors.grey.shade700,
          ),
          SizedBox(height: 16),
          Text(
            'لا توجد دراسات',
            style: TextStyle(
              color: Colors.grey,
              fontSize: 14,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'اضغط + لرفع ملف DICOM',
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoSelection() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.medical_services,
            size: 64,
            color: Colors.grey.shade800,
          ),
          SizedBox(height: 16),
          Text(
            'اختر دراسة من القائمة',
            style: TextStyle(
              color: Colors.grey,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }
}
