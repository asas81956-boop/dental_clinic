import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/dicom_models.dart';

class DicomService {
  final SupabaseClient _client = Supabase.instance.client;

  /// Upload DICOM file to storage, then trigger conversion
  Future<DicomStudy> uploadDicom({
    required String patientId,
    required Uint8List dicomBytes,
    required String fileName,
  }) async {
    // 1. Upload .dcm to storage
    final path = 'dicoms/$patientId/$fileName';
    await _client.storage.from('xrays').uploadBinary(path, dicomBytes);

    // 2. Call Edge Function to convert
    final response = await _client.functions.invoke('convert-dicom', body: {
      'filePath': path,
      'bucket': 'xrays',
    });

    // 3. Save metadata to database
    final data = response.data as Map<String, dynamic>;
    final study = DicomStudy(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      patientId: patientId,
      originalPath: path,
      jpegUrl: data['jpegUrl'],
      metadata: DicomMetadata.fromJson(data['metadata']),
      uploadedAt: DateTime.now(),
    );

    await _client.from('dicom_studies').insert(study.toJson());

    return study;
  }

  /// Get all studies for a patient
  Future<List<DicomStudy>> getPatientStudies(String patientId) async {
    final response = await _client
        .from('dicom_studies')
        .select()
        .eq('patient_id', patientId)
        .order('uploaded_at', ascending: false);

    return (response as List).map((e) => DicomStudy.fromJson(e)).toList();
  }

  /// Delete study (DICOM + JPEG)
  Future<void> deleteStudy(String studyId) async {
    final study =
        await _client.from('dicom_studies').select().eq('id', studyId).single();

    await _client.storage.from('xrays').remove([study['original_path']]);

    final jpegPath =
        study['original_path'].toString().replaceAll('.dcm', '.jpg');
    await _client.storage.from('xrays').remove([jpegPath]);

    await _client.from('dicom_studies').delete().eq('id', studyId);
  }
}
