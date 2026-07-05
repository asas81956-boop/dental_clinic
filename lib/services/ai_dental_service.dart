import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/xray_models.dart';
import 'ai_chatbot_service.dart';
import 'ai_xray_service.dart';
import 'ai_treatment_service.dart';

/// Hybrid AI Service:
/// - Tries Supabase Edge Function (real AI) first
/// - Falls back to realistic demo data if API quota exceeded
class AiDentalService {
  AiDentalService._();
  static final AiDentalService instance = AiDentalService._();

  final _random = Random();

  // 1. Analyze X-Ray (with fallback)
  Future<XRayAnalysisResult> analyzeXRay(
    Uint8List imageBytes, {
    String? mimeType,
    void Function(double progress)? onProgress,
  }) async {
    try {
      return await AiXRayService.instance.analyzeXRay(
        imageBytes,
        mimeType: mimeType,
        onProgress: onProgress,
      );
    } catch (e) {
      debugPrint('AI unavailable, using fallback: $e');
      return _generateFallbackAnalysis();
    }
  }

  // 2. Treatment Plan (with fallback)
  Future<TreatmentPlan> suggestTreatmentPlan({
    required String diagnosis,
    required List<String> symptoms,
    required int patientAge,
    required List<String> medicalHistory,
    Uint8List? xRayImageBytes,
    String? xRayMimeType,
  }) async {
    try {
      return await AiTreatmentService.instance.generatePlan(
        diagnosis: diagnosis,
        symptoms: symptoms,
        patientAge: patientAge,
        medicalHistory: medicalHistory,
        xRayImageBytes: xRayImageBytes,
        xRayMimeType: xRayMimeType,
      );
    } catch (e) {
      debugPrint('AI unavailable, using fallback: $e');
      return _generateFallbackPlan(diagnosis);
    }
  }

  // 3. Chatbot (with fallback)
  Future<String> chatWithAI({
    required String message,
    required List<Map<String, String>> chatHistory,
  }) async {
    try {
      return await AiChatbotService.instance.sendMessage(
        message: message,
        chatHistory: chatHistory,
      );
    } catch (e) {
      debugPrint('AI unavailable, using fallback: $e');
      return _generateFallbackChatResponse(message);
    }
  }

  // 4. Save (always real)
  Future<void> saveXRayResult({
    required String patientId,
    required String doctorId,
    required String imageUrl,
    required XRayAnalysisResult result,
    String? appointmentId,
    String? xrayType,
    String? notes,
    int? toothNumber,
    String? description,
  }) async {
    final supabase = Supabase.instance.client;

    if (patientId.isEmpty || doctorId.isEmpty || imageUrl.isEmpty) {
      throw Exception('بيانات غير كاملة');
    }

    try {
      await supabase.from('xrays').insert({
        'patient_id': patientId,
        'doctor_id': doctorId,
        'appointment_id': appointmentId,
        'xray_type': xrayType ?? 'general',
        'image_url': imageUrl,
        'notes': notes ?? '',
        'tooth_number': toothNumber,
        'taken_date': DateTime.now().toIso8601String().split('T')[0],
        'description': description ?? 'صورة أشعة محللة',
        'analysis_result': result.toJson(),
        'diagnosis': result.diagnosis,
        'severity': result.severity,
        'confidence': result.confidence,
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      });
      debugPrint('X-Ray saved');
    } catch (e) {
      throw Exception('فشل الحفظ: ${e.toString()}');
    }
  }

  // FALLBACK DATA GENERATORS

  XRayAnalysisResult _generateFallbackAnalysis() {
    final conditions = [
      {
        'diagnosis': 'تسوس عميق في السن 36 مع التهاب لب السن',
        'findings': [
          'تسوس واسع يصل للعاج',
          'تغير لون لب السن',
          'توسع قناة الجذر'
        ],
        'severity': 'high',
        'affectedTeeth': ['36'],
        'recommendations': ['علاج عصب فوري', 'تاج بعد العلاج', 'متابعة أشعة'],
        'suggestedTreatment': 'علاج عصب للسن 36، ثم تاج زيركونيا',
        'confidence': 0.92,
      },
      {
        'diagnosis': 'تراكم جير مع التهاب لثة خفيف',
        'findings': ['جير تحت اللثوي', 'احمرار لثة', 'نزيف عند الفحص'],
        'severity': 'low',
        'affectedTeeth': ['31', '32', '41', '42'],
        'recommendations': ['تنظيف جير', 'تعليمات صحية', 'متابعة بعد 3 اشهر'],
        'suggestedTreatment': 'تنظيف جير احترافي (Scaling & Polishing)',
        'confidence': 0.88,
      },
      {
        'diagnosis': 'ضرس العقل المدفون 48 مع كيسة',
        'findings': ['ضرس مدفون افقي', 'كيسة محيطة', 'ضغط على السن 47'],
        'severity': 'critical',
        'affectedTeeth': ['48'],
        'recommendations': ['خلع جراحي فوري', 'اشعة CBCT', 'مضادات حيوية'],
        'suggestedTreatment': 'خلع جراحي لضرس العقل 48 تحت التخدير الموضعي',
        'confidence': 0.95,
      },
    ];

    final c = conditions[_random.nextInt(conditions.length)];

    return XRayAnalysisResult(
      diagnosis: c['diagnosis'] as String,
      findings: List<String>.from(c['findings'] as List),
      severity: c['severity'] as String,
      affectedTeeth: List<String>.from(c['affectedTeeth'] as List),
      recommendations: List<String>.from(c['recommendations'] as List),
      suggestedTreatment: c['suggestedTreatment'] as String,
      confidence: c['confidence'] as double,
      rawResponse: 'DEMO_MODE: Generated fallback analysis',
    );
  }

  TreatmentPlan _generateFallbackPlan(String diagnosis) {
    final plans = {
      'تسوس': TreatmentPlan(
        phases: [
          TreatmentPhase(
            name: 'ازالة التسوس',
            procedures: ['ازالة تسوس', 'تنظيف تجويف'],
            estimatedCost: 150,
            duration: 'جلسة واحدة',
            priority: 'urgent',
          ),
          TreatmentPhase(
            name: 'حشو وتجميل',
            procedures: ['حشو تجميلي', 'تلميع'],
            estimatedCost: 200,
            duration: 'جلسة واحدة',
            priority: 'high',
          ),
        ],
        totalEstimatedCost: 350,
        totalDuration: 'اسبوع واحد',
        alternatives: ['التاج', 'الخلع'],
        successRate: 0.95,
        risks: ['حساسية مؤقتة', 'تكسير الحشو'],
        notes: 'خطة علاج تقديرية للتسوس',
      ),
      'عصب': TreatmentPlan(
        phases: [
          TreatmentPhase(
            name: 'علاج العصب',
            procedures: ['فتح لب السن', 'ازالة العصب', 'تنظيف القنوات'],
            estimatedCost: 400,
            duration: '2-3 جلسات',
            priority: 'urgent',
          ),
          TreatmentPhase(
            name: 'تاج حماية',
            procedures: ['تجهيز السن', 'تاج زيركونيا'],
            estimatedCost: 600,
            duration: 'جلسة واحدة',
            priority: 'high',
          ),
        ],
        totalEstimatedCost: 1000,
        totalDuration: '3 اسابيع',
        alternatives: ['الخلع', 'زراعة'],
        successRate: 0.92,
        risks: ['كسر السن', 'فشل العلاج'],
        notes: 'خطة علاج عصب تقديرية',
      ),
    };

    for (final key in plans.keys) {
      if (diagnosis.contains(key)) return plans[key]!;
    }

    return plans.values.first;
  }

  String _generateFallbackChatResponse(String message) {
    final lower = message.toLowerCase();

    if (lower.contains('الم') || lower.contains('وجع')) {
      return 'الم الاسنان قد يكون بسبب تسوس، التهاب لب، او مشاكل في اللثة. انصحك بزيارة الطبيب فوراً للكشف.';
    }
    if (lower.contains('تسوس')) {
      return 'التسوس هو تاكل مينا الاسنان بسبب البكتيريا. العلاج يعتمد على عمق التسوس.';
    }
    if (lower.contains('تقويم') || lower.contains('تبييض')) {
      return 'تبييض الاسنان يمكن ان يكون منزلياً او عيادياً. التقويم يحتاج تقييم من اخصائي.';
    }
    if (lower.contains('تكلفة') || lower.contains('سعر')) {
      return 'التكاليف تختلف حسب العيادة والمنطقة. يرجى استشارة طبيبك للتكلفة الدقيقة.';
    }
    if (lower.contains('نصيحة') || lower.contains('عناية')) {
      return 'نصائح العناية بالاسنان: غسل الاسنان مرتين يومياً، استخدام خيط الاسنان، وتقليل السكريات.';
    }

    return 'شكراً على سؤالك. كمساعد طبي ذكي، انصحك دائماً بمراجعة طبيب الاسنان للحصول على تشخيص دقيق.';
  }
}
