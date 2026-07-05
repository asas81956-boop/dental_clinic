import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/xray_models.dart';

/// AI Service يستخدم Supabase Edge Functions
/// لا يحتاج Node.js سيرفر منفصل!
class AiSupabaseService {
  AiSupabaseService._();
  static final AiSupabaseService instance = AiSupabaseService._();

  static const int _maxImageBytes = 15 * 1024 * 1024;
  static const int _maxRetries = 2;

  SupabaseClient get _client => Supabase.instance.client;

  // ─── Invoke Edge Function ───
  Future<Map<String, dynamic>> _invokeFunction({
    required String functionName,
    required Map<String, dynamic> body,
  }) async {
    Exception? lastException;

    for (int attempt = 0; attempt <= _maxRetries; attempt++) {
      try {
        debugPrint('📤 Invoking $functionName (attempt ${attempt + 1})');

        final response = await _client.functions.invoke(
          functionName,
          body: body,
        );

        final data = response.data as Map<String, dynamic>?;

        if (data == null) {
          throw Exception('رد فارغ من السيرفر');
        }

        // إذا فيه خطأ من الـ Function
        if (data.containsKey('error')) {
          final errorMsg = data['error'] as String;
          final code = data['code'] as String? ?? 'UNKNOWN';

          if (code == 'GEMINI_RATE_LIMIT' || code == 'RATE_LIMITED') {
            throw Exception('تم تجاوز الحد المسموح. انتظر دقيقة.');
          }
          if (code == 'INVALID_API_KEY') {
            throw Exception('مفتاح Gemini غير صالح.');
          }
          throw Exception('خطأ: $errorMsg');
        }

        return data;
      } catch (e) {
        lastException = e is Exception ? e : Exception(e.toString());

        if (attempt < _maxRetries) {
          await Future.delayed(Duration(seconds: attempt + 1));
          continue;
        }
      }
    }

    throw lastException ?? Exception('فشل الاتصال بعد عدة محاولات');
  }

  // ─── Helpers ───
  void _validateImageSize(Uint8List bytes) {
    if (bytes.isEmpty) throw Exception('الصورة فارغة');
    if (bytes.length > _maxImageBytes) {
      throw Exception(
          'حجم الصورة ${(bytes.length / 1024 / 1024).toStringAsFixed(1)}MB '
          'يتجاوز الحد (${_maxImageBytes ~/ (1024 * 1024)}MB)');
    }
  }

  Map<String, dynamic>? _extractJson(String text) {
    if (text.trim().startsWith('{') && text.trim().endsWith('}')) {
      try {
        return jsonDecode(text.trim()) as Map<String, dynamic>;
      } catch (_) {}
    }

    final codeBlock = RegExp(r'```(?:json)?\s*([\s\S]*?)```').firstMatch(text);
    if (codeBlock != null) {
      try {
        return jsonDecode(codeBlock.group(1)!.trim()) as Map<String, dynamic>;
      } catch (_) {}
    }

    final jsonMatch = RegExp(r'\{[\s\S]*\}').firstMatch(text);
    if (jsonMatch != null) {
      try {
        return jsonDecode(jsonMatch.group(0)!) as Map<String, dynamic>;
      } catch (_) {}
    }

    return null;
  }

  // ─── 1. Analyze X-Ray ───
  Future<XRayAnalysisResult> analyzeXRay(
    Uint8List imageBytes, {
    String? mimeType,
  }) async {
    _validateImageSize(imageBytes);
    final base64Image = await compute(base64Encode, imageBytes);

    const prompt = """
أنت طبيب أسنان متخصص في تحليل الأشعة السينية. حلل هذه الصورة بدقة وقدم تقريراً منظماً بالعربية.

المطلوب:
1. التشخيص الرئيسي
2. الحالات المكتشفة
3. درجة الخطورة (low/medium/high/critical)
4. الأسنان المتأثرة (FDI numbering)
5. التوصيات الفورية
6. خطة علاج مقترحة
7. درجة الثقة (0.0 إلى 1.0)

⚠️ قدم الإجابة بتنسيق JSON فقط بدون أي نص إضافي.
""";

    final data = await _invokeFunction(
      functionName: 'analyze-xray',
      body: {
        "contents": [
          {
            "parts": [
              {"text": prompt},
              {
                "inline_data": {
                  "mime_type": mimeType ?? "image/jpeg",
                  "data": base64Image,
                }
              }
            ]
          }
        ],
        "generationConfig": {
          "temperature": 0.2,
          "maxOutputTokens": 2048,
        }
      },
    );

    final text =
        data['candidates']?[0]?['content']?['parts']?[0]?['text'] ?? '';
    if (text.isEmpty) return XRayAnalysisResult.fallback(rawResponse: '');

    final result = _extractJson(text);
    if (result == null) return XRayAnalysisResult.fallback(rawResponse: text);

    return XRayAnalysisResult.fromJson(result, rawResponse: text);
  }

  // ─── 2. Treatment Plan ───
  Future<TreatmentPlan> suggestTreatmentPlan({
    required String diagnosis,
    required List<String> symptoms,
    required int patientAge,
    required List<String> medicalHistory,
    Uint8List? xRayImageBytes,
    String? xRayMimeType,
  }) async {
    if (diagnosis.trim().isEmpty) {
      throw Exception('التشخيص مطلوب');
    }

    String? base64Image;
    if (xRayImageBytes != null && xRayImageBytes.isNotEmpty) {
      _validateImageSize(xRayImageBytes);
      base64Image = await compute(base64Encode, xRayImageBytes);
    }

    final prompt = """
أنت خبير في تخطيط علاجات الأسنان. بناءً على المعلومات التالية، قدم خطة علاج تفصيلية.

التشخيص: $diagnosis
الأعراض: ${symptoms.join(', ')}
عمر المريض: $patientAge
التاريخ الطبي: ${medicalHistory.join(', ')}

⚠️ قدم الإجابة بتنسيق JSON فقط.
""";

    final parts = <Map<String, dynamic>>[
      {"text": prompt},
    ];

    if (base64Image != null) {
      parts.add({
        "inline_data": {
          "mime_type": xRayMimeType ?? "image/jpeg",
          "data": base64Image,
        }
      });
    }

    final data = await _invokeFunction(
      functionName: 'treatment-plan',
      body: {
        "contents": [
          {"parts": parts}
        ],
        "generationConfig": {
          "temperature": 0.3,
          "maxOutputTokens": 4096,
        }
      },
    );

    final text =
        data['candidates']?[0]?['content']?['parts']?[0]?['text'] ?? '';
    if (text.isEmpty) throw Exception('لم يتم توليد خطة علاج');

    final result = _extractJson(text);
    if (result == null) throw Exception('فشل قراءة خطة العلاج');

    return TreatmentPlan.fromJson(result);
  }

  // ─── 3. Chatbot ───
  Future<String> chatWithAI({
    required String message,
    required List<Map<String, String>> chatHistory,
  }) async {
    if (message.trim().isEmpty) return 'عذراً، الرسالة فارغة.';

    final contents = <Map<String, dynamic>>[];

    final recent = chatHistory.length > 10
        ? chatHistory.sublist(chatHistory.length - 10)
        : chatHistory;

    for (final msg in recent) {
      final role = msg['role'];
      final content = msg['content'];
      if (role != null && content != null && content.trim().isNotEmpty) {
        contents.add({
          "role": role == 'model' ? 'model' : 'user',
          "parts": [
            {"text": content}
          ]
        });
      }
    }

    contents.add({
      "role": "user",
      "parts": [
        {"text": message}
      ]
    });

    final data = await _invokeFunction(
      functionName: 'chat',
      body: {
        "systemInstruction": {
          "parts": [
            {"text": "أنت مساعد طبي ذكي متخصص في طب الأسنان. أجب بالعربية فقط."}
          ]
        },
        "contents": contents,
        "generationConfig": {
          "temperature": 0.7,
          "maxOutputTokens": 1024,
        }
      },
    );

    return data['candidates']?[0]?['content']?['parts']?[0]?['text'] ??
        'عذراً، لم أفهم.';
  }

  // ─── 4. Save to Supabase ───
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
    if (patientId.isEmpty || doctorId.isEmpty || imageUrl.isEmpty) {
      throw Exception('بيانات غير كاملة');
    }

    try {
      await _client.from('xrays').insert({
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
      debugPrint('✅ X-Ray saved');
    } catch (e) {
      throw Exception('فشل الحفظ: ${e.toString()}');
    }
  }
}
