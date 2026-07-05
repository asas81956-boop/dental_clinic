import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'ai_config.dart';
import '../models/xray_models.dart';

/// Enhanced Treatment Plan Service with:
/// - Force JSON Schema from Gemini
/// - Input validation
/// - Retry logic
/// - Fallback plans
class AiTreatmentService {
  AiTreatmentService._();
  static final AiTreatmentService instance = AiTreatmentService._();

  final _supabase = Supabase.instance.client;

  static const int _maxRetries = 2;
  static const Duration _baseDelay = Duration(seconds: 2);
  static const Duration _timeout = Duration(seconds: 30);

  /// Generate treatment plan with validation
  Future<TreatmentPlan> generatePlan({
    required String diagnosis,
    required List<String> symptoms,
    required int patientAge,
    List<String> medicalHistory = const [],
    Uint8List? xRayImageBytes,
    String? xRayMimeType,
  }) async {
    // Validate inputs
    if (diagnosis.trim().isEmpty) {
      throw Exception('التشخيص مطلوب');
    }
    if (patientAge <= 0 || patientAge > 150) {
      throw Exception('عمر المريض غير صالح');
    }

    // Prepare image if provided
    String? base64Image;
    if (xRayImageBytes != null && xRayImageBytes.isNotEmpty) {
      if (xRayImageBytes.length > 5 * 1024 * 1024) {
        throw Exception('صورة الأشعة كبيرة جداً (الحد الأقصى 5MB)');
      }
      base64Image = base64Encode(xRayImageBytes);
    }

    // Try Supabase Edge Function
    final useSupabase = await AiConfig.getUseSupabase();

    if (useSupabase) {
      try {
        return await _generateWithSupabase(
          diagnosis: diagnosis,
          symptoms: symptoms,
          patientAge: patientAge,
          medicalHistory: medicalHistory,
          base64Image: base64Image,
          xRayMimeType: xRayMimeType,
        );
      } catch (e) {
        debugPrint('⚠️ Supabase treatment plan failed: $e');
      }
    }

    // Fallback
    return _generateFallbackPlan(diagnosis);
  }

  Future<TreatmentPlan> _generateWithSupabase({
    required String diagnosis,
    required List<String> symptoms,
    required int patientAge,
    required List<String> medicalHistory,
    String? base64Image,
    String? xRayMimeType,
  }) async {
    String? lastError;

    for (int attempt = 0; attempt <= _maxRetries; attempt++) {
      try {
        final response = await _supabase.functions.invoke(
          'treatment-plan',
          body: {
            'diagnosis': diagnosis,
            'symptoms': symptoms,
            'patientAge': patientAge,
            'medicalHistory': medicalHistory,
            'xRayImageBase64': base64Image,
            'xRayMimeType': xRayMimeType,
          },
        ).timeout(_timeout);

        final data = response.data as Map<String, dynamic>?;

        if (data == null) {
          throw Exception('رد فارغ من السيرفر');
        }

        if (data.containsKey('error')) {
          throw Exception(data['error'] as String);
        }

        return TreatmentPlan.fromJson(data);
      } catch (e) {
        lastError = e.toString();
        debugPrint('⚠️ Attempt ${attempt + 1} failed: $lastError');

        if (attempt < _maxRetries) {
          final delay = _baseDelay * (attempt + 1);
          await Future.delayed(delay);
        }
      }
    }

    throw Exception(
        'فشل توليد الخطة بعد ${(_maxRetries + 1)} محاولات: $lastError');
  }

  // ═══════════════════════════════════════════════════════════
  // FALLBACK PLANS (Realistic Dental Data)
  // ═══════════════════════════════════════════════════════════

  TreatmentPlan _generateFallbackPlan(String diagnosis) {
    final lower = diagnosis.toLowerCase();

    if (lower.contains('تسوس') || lower.contains('cavity')) {
      return TreatmentPlan(
        phases: [
          TreatmentPhase(
            name: 'إزالة التسوس',
            procedures: ['إزالة تسوس', 'تنظيف تجويف'],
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
        totalDuration: 'أسبوع واحد',
        alternatives: ['التاج', 'الخلع'],
        successRate: 0.95,
        risks: ['حساسية مؤقتة', 'تكسير الحشو'],
        notes: 'خطة علاج تقديرية للتسوس. يعتمد العلاج النهائي على عمق التسوس.',
      );
    }

    if (lower.contains('عصب') || lower.contains('root canal')) {
      return TreatmentPlan(
        phases: [
          TreatmentPhase(
            name: 'علاج العصب',
            procedures: ['فتح لب السن', 'إزالة العصب', 'تنظيف القنوات'],
            estimatedCost: 400,
            duration: '2-3 جلسات',
            priority: 'urgent',
          ),
          TreatmentPhase(
            name: 'تاج حماية',
            procedures: ['تجهيز السن', 'تاج زirconia'],
            estimatedCost: 600,
            duration: 'جلسة واحدة',
            priority: 'high',
          ),
        ],
        totalEstimatedCost: 1000,
        totalDuration: '3 أسابيع',
        alternatives: ['الخلع', 'زراعة'],
        successRate: 0.92,
        risks: ['كسر السن', 'فشل العلاج', 'عدوى'],
        notes: 'خطة علاج عصب تقديرية. نسبة النجاح عالية مع المتابعة الصحيحة.',
      );
    }

    if (lower.contains('زراعة') || lower.contains('implant')) {
      return TreatmentPlan(
        phases: [
          TreatmentPhase(
            name: 'التقييم والتحضير',
            procedures: ['أشعة CBCT', 'فحص سريري', 'تخطيط الزراعة'],
            estimatedCost: 300,
            duration: 'جلسة واحدة',
            priority: 'high',
          ),
          TreatmentPhase(
            name: 'زراعة البرغي',
            procedures: ['زراعة التيتانيوم', 'خياطة'],
            estimatedCost: 1500,
            duration: 'جلسة واحدة',
            priority: 'urgent',
          ),
          TreatmentPhase(
            name: 'فترة الالتئام',
            procedures: ['متابعة', 'أشعة تأكيدية'],
            estimatedCost: 200,
            duration: '3-6 أشهر',
            priority: 'normal',
          ),
          TreatmentPhase(
            name: 'تركيب التاج',
            procedures: ['أخذ القياسات', 'تركيب التاج النهائي'],
            estimatedCost: 800,
            duration: 'جلسة واحدة',
            priority: 'high',
          ),
        ],
        totalEstimatedCost: 2800,
        totalDuration: '4-7 أشهر',
        alternatives: ['جسر سناني', 'طقم متحرك'],
        successRate: 0.95,
        risks: ['رفض الزراعة', 'عدوى', 'كسر العظم'],
        notes: 'خطة زراعة أسنان تقديرية. تتطلب تقييم CBCT دقيق.',
      );
    }

    // Default plan
    return TreatmentPlan(
      phases: [
        TreatmentPhase(
          name: 'الفحص والتشخيص',
          procedures: ['فحص سريري', 'أشعة', 'تشخيص نهائي'],
          estimatedCost: 100,
          duration: 'جلسة واحدة',
          priority: 'urgent',
        ),
        TreatmentPhase(
          name: 'العلاج',
          procedures: ['حسب التشخيص'],
          estimatedCost: 500,
          duration: 'حسب الحالة',
          priority: 'high',
        ),
      ],
      totalEstimatedCost: 600,
      totalDuration: 'حسب الحالة',
      alternatives: ['استشارة أخصائي'],
      successRate: 0.90,
      risks: ['تعقيدات حسب الحالة'],
      notes: 'خطة علاج عامة. يتطلب تقييم سريري دقيق.',
    );
  }
}
