import 'package:flutter/material.dart';

// ═══════════════════════════════════════════════════════════
// X-Ray Analysis Result
// ═══════════════════════════════════════════════════════════

class XRayAnalysisResult {
  final String diagnosis;
  final List<String> findings;
  final String severity;
  final List<String> affectedTeeth;
  final List<String> recommendations;
  final String suggestedTreatment;
  final double confidence;
  final String rawResponse;

  const XRayAnalysisResult({
    required this.diagnosis,
    required this.findings,
    required this.severity,
    required this.affectedTeeth,
    required this.recommendations,
    required this.suggestedTreatment,
    required this.confidence,
    required this.rawResponse,
  });

  factory XRayAnalysisResult.fallback({required String rawResponse}) {
    return XRayAnalysisResult(
      diagnosis: 'لم يتمكن الذكاء الاصطناعي من تحليل الصورة بدقة',
      findings: const [],
      severity: 'unknown',
      affectedTeeth: const [],
      recommendations: const ['يرجى مراجعة طبيب الأسنان للتشخيص السريري'],
      suggestedTreatment: '',
      confidence: 0.0,
      rawResponse: rawResponse,
    );
  }

  factory XRayAnalysisResult.fromJson(Map<String, dynamic> json,
      {required String rawResponse}) {
    return XRayAnalysisResult(
      diagnosis: _parseString(json['diagnosis']),
      findings: _parseStringList(json['findings']),
      severity: _parseString(json['severity'], fallback: 'unknown'),
      affectedTeeth: _parseStringList(json['affectedTeeth']),
      recommendations: _parseStringList(json['recommendations']),
      suggestedTreatment: _parseString(json['suggestedTreatment']),
      confidence: _parseDouble(json['confidence']),
      rawResponse: rawResponse,
    );
  }

  Map<String, dynamic> toJson() => {
        'diagnosis': diagnosis,
        'findings': findings,
        'severity': severity,
        'affectedTeeth': affectedTeeth,
        'recommendations': recommendations,
        'suggestedTreatment': suggestedTreatment,
        'confidence': confidence,
      };

  Color get severityColor {
    switch (severity.toLowerCase()) {
      case 'low':
        return Colors.green;
      case 'medium':
        return Colors.orange;
      case 'high':
        return Colors.red.shade400;
      case 'critical':
        return Colors.red.shade700;
      default:
        return Colors.grey;
    }
  }

  String get severityLabel {
    switch (severity.toLowerCase()) {
      case 'low':
        return 'منخفضة';
      case 'medium':
        return 'متوسطة';
      case 'high':
        return 'عالية';
      case 'critical':
        return 'حرجة';
      default:
        return 'غير معروف';
    }
  }

  static String _parseString(dynamic value, {String fallback = ''}) {
    if (value == null) return fallback;
    return value.toString();
  }

  static List<String> _parseStringList(dynamic value) {
    if (value is List) {
      return value
          .map((e) => e?.toString() ?? '')
          .where((s) => s.isNotEmpty)
          .toList();
    }
    return [];
  }

  static double _parseDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }
}

// ═══════════════════════════════════════════════════════════
// Treatment Plan
// ═══════════════════════════════════════════════════════════

class TreatmentPlan {
  final List<TreatmentPhase> phases;
  final double totalEstimatedCost;
  final String totalDuration;
  final List<String> alternatives;
  final double successRate;
  final List<String> risks;
  final String notes;

  const TreatmentPlan({
    required this.phases,
    required this.totalEstimatedCost,
    required this.totalDuration,
    required this.alternatives,
    required this.successRate,
    required this.risks,
    required this.notes,
  });

  factory TreatmentPlan.fromJson(Map<String, dynamic> json) {
    return TreatmentPlan(
      phases: _parsePhases(json['phases']),
      totalEstimatedCost: _parseDouble(json['totalEstimatedCost']),
      totalDuration: _parseString(json['totalDuration']),
      alternatives: _parseStringList(json['alternatives']),
      successRate: _parseDouble(json['successRate']),
      risks: _parseStringList(json['risks']),
      notes: _parseString(json['notes']),
    );
  }

  static List<TreatmentPhase> _parsePhases(dynamic value) {
    if (value is List) {
      return value.map((e) => TreatmentPhase.fromJson(e)).toList();
    }
    return [];
  }

  static String _parseString(dynamic value, {String fallback = ''}) {
    if (value == null) return fallback;
    return value.toString();
  }

  static List<String> _parseStringList(dynamic value) {
    if (value is List) {
      return value
          .map((e) => e?.toString() ?? '')
          .where((s) => s.isNotEmpty)
          .toList();
    }
    return [];
  }

  static double _parseDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }
}

class TreatmentPhase {
  final String name;
  final List<String> procedures;
  final double estimatedCost;
  final String duration;
  final String priority;

  const TreatmentPhase({
    required this.name,
    required this.procedures,
    required this.estimatedCost,
    required this.duration,
    required this.priority,
  });

  factory TreatmentPhase.fromJson(Map<String, dynamic> json) {
    return TreatmentPhase(
      name: _parseString(json['name']),
      procedures: _parseStringList(json['procedures']),
      estimatedCost: _parseDouble(json['estimatedCost']),
      duration: _parseString(json['duration']),
      priority: _parseString(json['priority'], fallback: 'normal'),
    );
  }

  static String _parseString(dynamic value, {String fallback = ''}) {
    if (value == null) return fallback;
    return value.toString();
  }

  static List<String> _parseStringList(dynamic value) {
    if (value is List) {
      return value
          .map((e) => e?.toString() ?? '')
          .where((s) => s.isNotEmpty)
          .toList();
    }
    return [];
  }

  static double _parseDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  Color get priorityColor {
    switch (priority.toLowerCase()) {
      case 'urgent':
        return Colors.red;
      case 'high':
        return Colors.orange;
      case 'normal':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  String get priorityLabel {
    switch (priority.toLowerCase()) {
      case 'urgent':
        return 'عاجل';
      case 'high':
        return 'مهم';
      case 'normal':
        return 'عادي';
      default:
        return 'غير محدد';
    }
  }
}

// ═══════════════════════════════════════════════════════════
// Quick Scan Result
// ═══════════════════════════════════════════════════════════

class QuickScanResult {
  final bool hasIssues;
  final String severity;
  final String summary;
  final bool urgentActionNeeded;

  const QuickScanResult({
    required this.hasIssues,
    required this.severity,
    required this.summary,
    required this.urgentActionNeeded,
  });
}
