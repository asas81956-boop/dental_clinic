class DicomMetadata {
  final String patientName;
  final String studyDate;
  final String modality;
  final String institution;
  final int rows;
  final int columns;

  DicomMetadata({
    required this.patientName,
    required this.studyDate,
    required this.modality,
    required this.institution,
    required this.rows,
    required this.columns,
  });

  factory DicomMetadata.fromJson(Map<String, dynamic> json) {
    return DicomMetadata(
      patientName: json['patientName'] ?? '',
      studyDate: json['studyDate'] ?? '',
      modality: json['modality'] ?? '',
      institution: json['institution'] ?? '',
      rows: json['rows'] ?? 0,
      columns: json['columns'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'patientName': patientName,
      'studyDate': studyDate,
      'modality': modality,
      'institution': institution,
      'rows': rows,
      'columns': columns,
    };
  }
}

class DicomStudy {
  final String id;
  final String patientId;
  final String originalPath;
  final String jpegUrl;
  final DicomMetadata metadata;
  final DateTime uploadedAt;

  DicomStudy({
    required this.id,
    required this.patientId,
    required this.originalPath,
    required this.jpegUrl,
    required this.metadata,
    required this.uploadedAt,
  });

  factory DicomStudy.fromJson(Map<String, dynamic> json) {
    return DicomStudy(
      id: json['id'] ?? '',
      patientId: json['patient_id'] ?? '',
      originalPath: json['original_path'] ?? '',
      jpegUrl: json['jpeg_url'] ?? '',
      metadata: DicomMetadata.fromJson(json['metadata'] ?? {}),
      uploadedAt: DateTime.parse(
          json['uploaded_at'] ?? DateTime.now().toIso8601String()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'patient_id': patientId,
      'original_path': originalPath,
      'jpeg_url': jpegUrl,
      'metadata': metadata.toJson(),
      'uploaded_at': uploadedAt.toIso8601String(),
    };
  }
}
