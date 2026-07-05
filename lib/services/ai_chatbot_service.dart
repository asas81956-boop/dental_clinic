import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'ai_config.dart';

/// Enhanced Chatbot Service with:
/// - Streaming responses (real-time typing effect)
/// - Retry logic with exponential backoff
/// - Fallback to local responses
/// - Connection to Supabase Edge Functions
class AiChatbotService {
  AiChatbotService._();
  static final AiChatbotService instance = AiChatbotService._();

  final _supabase = Supabase.instance.client;

  // Retry configuration
  static const int _maxRetries = 3;
  static const Duration _baseDelay = Duration(seconds: 1);
  static const Duration _timeout = Duration(seconds: 30);

  /// Send message and get streaming response
  Stream<String> sendMessageStream({
    required String message,
    required List<Map<String, String>> chatHistory,
  }) async* {
    final useSupabase = await AiConfig.getUseSupabase();

    if (useSupabase) {
      yield* _sendToSupabaseStream(message: message, chatHistory: chatHistory);
    } else {
      yield* _sendToCustomServerStream(
          message: message, chatHistory: chatHistory);
    }
  }

  Stream<String> _sendToSupabaseStream({
    required String message,
    required List<Map<String, String>> chatHistory,
  }) async* {
    for (int attempt = 0; attempt <= _maxRetries; attempt++) {
      try {
        final functionUrl = await AiConfig.getFunctionUrl('chatbot-gemini');

        final recentHistory = chatHistory.length > 20
            ? chatHistory.sublist(chatHistory.length - 20)
            : chatHistory;

        final request = http.Request('POST', Uri.parse(functionUrl));
        request.headers['Content-Type'] = 'application/json';
        request.headers['Authorization'] =
            'Bearer ${_supabase.auth.currentSession?.accessToken ?? ''}';
        request.body = jsonEncode({
          'message': message,
          'history': recentHistory,
        });

        final streamedResponse = await request.send().timeout(_timeout);

        if (streamedResponse.statusCode == 200) {
          await for (final chunk
              in streamedResponse.stream.transform(utf8.decoder)) {
            final lines = chunk.split('\n');
            for (final line in lines) {
              if (line.startsWith('data: ')) {
                final data = line.substring(6);
                if (data == '[DONE]') break;

                try {
                  final jsonData = jsonDecode(data);
                  final text = jsonData['text'] ?? '';
                  if (text.isNotEmpty) {
                    yield text;
                  }
                } catch (_) {
                  yield data;
                }
              }
            }
          }
          return;
        } else {
          throw Exception('HTTP ${streamedResponse.statusCode}');
        }
      } catch (e) {
        debugPrint('Chatbot attempt ${attempt + 1} failed: $e');

        if (attempt < _maxRetries) {
          final delay = _baseDelay * (attempt + 1);
          await Future.delayed(delay);
        } else {
          debugPrint('Using fallback response');
          yield _generateFallbackResponse(message);
        }
      }
    }
  }

  Stream<String> _sendToCustomServerStream({
    required String message,
    required List<Map<String, String>> chatHistory,
  }) async* {
    yield _generateFallbackResponse(message);
  }

  Future<String> sendMessage({
    required String message,
    required List<Map<String, String>> chatHistory,
  }) async {
    final buffer = StringBuffer();
    await for (final chunk in sendMessageStream(
      message: message,
      chatHistory: chatHistory,
    )) {
      buffer.write(chunk);
    }
    return buffer.toString();
  }

  String _generateFallbackResponse(String message) {
    final lower = message.toLowerCase();

    if (lower.contains('الم') ||
        lower.contains('وجع') ||
        lower.contains('pain')) {
      return 'الم الاسنان قد يكون بسبب عدة اسباب:\n\n'
          'اسباب شائعة:\n'
          '• تسوس عميق وصل للعصب\n'
          '• التهاب لب السن\n'
          '• خراج في الاسنان او اللثة\n'
          '• حساسية الاسنان\n\n'
          'الاسعافات الاولية:\n'
          '• اغسل فمك بالماء الدافئ والملح\n'
          '• خذ مسكن الم (Paracetamol)\n'
          '• ضع كمادات باردة على الخد\n\n'
          '⚠️ مهم: اذا استمر الالم اكثر من يوم، زر طبيب الاسنان فوراً.';
    }

    if (lower.contains('تسوس') || lower.contains('cavity')) {
      return 'التسوس هو تاكل مينا الاسنان بسبب البكتيريا.\n\n'
          'مراحل التسوس:\n'
          '1. تسوس سطحي - في المينا فقط\n'
          '2. تسوس متوسط - وصل للعاج\n'
          '3. تسوس عميق - وصل للبulp\n\n'
          'العلاج:\n'
          '• سطحي: حشو بسيط (150-300)\$\n'
          '• متوسط: حشو عميق (200-400)\$\n'
          '• عميق: علاج عصب + تاج (800-1500)\$\n\n'
          'الوقاية:\n'
          '• غسل الاسنان مرتين يومياً\n'
          '• استخدام خيط الاسنان يومياً\n'
          '• تقليل السكريات والمشروبات الحمضية\n'
          '• زيارة طبيب الاسنان كل 6 اشهر';
    }

    if (lower.contains('تبييض') || lower.contains('whitening')) {
      return 'تبييض الاسنان يمكن ان يكون:\n\n'
          'المنزلي:\n'
          '• اطقم جل (Whitening Trays)\n'
          '• اشرطة التبييض\n'
          '• المعاجين الخاصة\n'
          '• المدة: 2-4 اسابيع\n'
          '• التكلفة: 50-150\$\n\n'
          'العيادي:\n'
          '• ليزر او LED\n'
          '• جلسة واحدة (1-2 ساعة)\n'
          '• نتائج فورية\n'
          '• التكلفة: 300-800\$\n\n'
          '⚠️ ملاحظات:\n'
          '• لا ينفع للتيجان والحشوات\n'
          '• قد يسبب حساسية مؤقتة\n'
          '• يحتاج صيانة كل 6-12 شهر';
    }

    if (lower.contains('تكلفة') ||
        lower.contains('سعر') ||
        lower.contains('cost')) {
      return 'التكاليف التقريبية:\n\n'
          'الاجراءات الاساسية:\n'
          '• فحص + اشعة: 50-100\$\n'
          '• تنظيف جير: 100-200\$\n'
          '• حشو تجميلي: 150-300\$\n'
          '• علاج عصب: 400-800\$\n'
          '• تاج زيركونيا: 500-1200\$\n'
          '• خلع عادي: 100-300\$\n'
          '• خلع جراحي: 300-600\$\n\n'
          'الاجراءات المتقدمة:\n'
          '• زراعة سن: 2000-4000\$\n'
          '• تبييض عيادي: 300-800\$\n'
          '• تقويم اسنان: 2000-7000\$\n'
          '• فينير: 400-1000\$ للسن\n\n'
          '⚠️ التكاليف تختلف حسب المنطقة والعيادة.';
    }

    if (lower.contains('زراعة') || lower.contains('implant')) {
      return 'زراعة الاسنان هي افضل حل لاستبدال السن المفقود.\n\n'
          'خطوات الزراعة:\n'
          '1. التقييم - اشعة CBCT + فحص\n'
          '2. الزراعة - تركيب البرغي التيتانيوم\n'
          '3. فترة الالتئام - 3-6 اشهر\n'
          '4. تركيب التاج النهائي\n\n'
          'المدة الكلية: 4-8 اشهر\n'
          'التكلفة: 2000-4000\$ للسن الواحد\n\n'
          'مميزات الزراعة:\n'
          '• تبدو وتعمل مثل السن الطبيعي\n'
          '• تدوم مدى الحياة (95% نجاح)\n'
          '• تحافظ على العظم\n\n'
          '⚠️ موانع الزراعة:\n'
          '• سكري غير منضبط\n'
          '• مدخن بكثرة\n'
          '• عظم غير كافي';
    }

    if (lower.contains('عصب') || lower.contains('root canal')) {
      return 'علاج العصب (Root Canal) ينقذ السن من الخلع.\n\n'
          'متى نحتاج علاج العصب؟\n'
          '• الم شديد عند المضغ\n'
          '• حساسية للبارد/الساخن تستمر\n'
          '• تورم في اللثة\n'
          '• تغير لون السن\n\n'
          'خطوات العلاج:\n'
          '1. التخدير - تخدير موضعي\n'
          '2. فتح السن - ازالة العصب الملتهب\n'
          '3. تنظيف القنوات\n'
          '4. تعبئة القنوات بمادة Gutta Percha\n'
          '5. التاج - تاج حماية (بعد اسبوعين)\n\n'
          'المدة: 2-3 جلسات\n'
          'التكلفة: 400-800\$ (بدون التاج)\n'
          'نسبة النجاح: 90-95%';
    }

    if (lower.contains('نصيحة') ||
        lower.contains('عناية') ||
        lower.contains('care')) {
      return 'نصائح العناية بالاسنان:\n\n'
          '1. غسل الاسنان مرتين يومياً (دقيقتين)\n'
          '2. استخدام خيط الاسنان يومياً\n'
          '3. غسل اللسان\n'
          '4. تقليل السكريات والمشروبات الحمضية\n'
          '5. زيارة طبيب الاسنان كل 6 اشهر\n'
          '6. استخدام فرشاة ناعمة وتغييرها كل 3 اشهر\n\n'
          'الاسنان هي الاستثمار الوحيد الذي يدوم مدى الحياة!';
    }

    if (lower.contains('خلع') || lower.contains('extraction')) {
      return 'خلع الاسنان - متى وكيف؟\n\n'
          'متى نخلع السن؟\n'
          '• تسوس شديد لا يصلح للعلاج\n'
          '• ضرس العقل المدفون\n'
          '• سن مكسور لا يصلح\n\n'
          'انواع الخلع:\n'
          '• خلع بسيط: 5-10 دقائق (100-300)\$\n'
          '• خلع جراحي: 20-40 دقيقة (300-600)\$\n\n'
          'بعد الخلع:\n'
          '• اضغط بالشاش 30-45 دقيقة\n'
          '• لا تمضغ على الجانب المخلوع\n'
          '• تجنب الشرب بالشفاطة 24 ساعة\n'
          '• تجنب التدخين 48 ساعة\n'
          '• خذ المسكنات حسب الحاجة';
    }

    return 'شكراً لسؤالك!\n\n'
        'انا مساعدك الذكي في طب الاسنان. يمكنني مساعدتك في:\n'
        '• اعراض وعلاجات الاسنان\n'
        '• التكاليف التقريبية\n'
        '• نصائح العناية بالاسنان\n'
        '• الاجراءات العلاجية\n'
        '• الاسعافات الاولية\n\n'
        '⚠️ تذكر: انا مساعد ذكي ولست طبيباً. للحالات الطارئة، زر طبيبك فوراً.';
  }
}
