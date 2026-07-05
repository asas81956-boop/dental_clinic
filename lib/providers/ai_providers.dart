import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/xray_models.dart';
import '../services/ai_dental_service.dart';
import '../services/ai_config.dart';

// ═══════════════════════════════════════════════════════════
// AI Config Provider
// ═══════════════════════════════════════════════════════════

final aiServerUrlProvider = FutureProvider<String>((ref) async {
  return AiConfig.getBaseUrl();
});

// ═══════════════════════════════════════════════════════════
// X-Ray Analysis State
// ═══════════════════════════════════════════════════════════

class XRayAnalysisState {
  final bool isLoading;
  final double progress; // 0.0 to 1.0
  final XRayAnalysisResult? result;
  final String? error;

  const XRayAnalysisState({
    this.isLoading = false,
    this.progress = 0.0,
    this.result,
    this.error,
  });

  XRayAnalysisState copyWith({
    bool? isLoading,
    double? progress,
    XRayAnalysisResult? result,
    String? error,
  }) {
    return XRayAnalysisState(
      isLoading: isLoading ?? this.isLoading,
      progress: progress ?? this.progress,
      result: result ?? this.result,
      error: error ?? this.error,
    );
  }
}

class XRayAnalysisNotifier extends StateNotifier<XRayAnalysisState> {
  XRayAnalysisNotifier() : super(const XRayAnalysisState());

  Future<void> analyze(Uint8List imageBytes, {String? mimeType}) async {
    state = state.copyWith(
        isLoading: true, progress: 0.0, error: null, result: null);

    try {
      // Simulate progress while waiting (real progress not available from HTTP)
      final progressTimer = _simulateProgress();

      final result = await AiDentalService.instance
          .analyzeXRay(imageBytes, mimeType: mimeType);

      progressTimer.cancel();
      state = state.copyWith(isLoading: false, progress: 1.0, result: result);
    } catch (e) {
      state = state.copyWith(
          isLoading: false,
          error: e.toString().replaceFirst('Exception: ', ''));
    }
  }

  void reset() {
    state = const XRayAnalysisState();
  }

  Timer _simulateProgress() {
    return Timer.periodic(const Duration(milliseconds: 300), (timer) {
      if (!state.isLoading || state.progress >= 0.95) {
        timer.cancel();
        return;
      }
      state =
          state.copyWith(progress: (state.progress + 0.05).clamp(0.0, 0.95));
    });
  }
}

final xRayAnalysisProvider =
    StateNotifierProvider<XRayAnalysisNotifier, XRayAnalysisState>((ref) {
  return XRayAnalysisNotifier();
});

// ═══════════════════════════════════════════════════════════
// Treatment Plan State
// ═══════════════════════════════════════════════════════════

class TreatmentPlanState {
  final bool isLoading;
  final TreatmentPlan? plan;
  final String? error;

  const TreatmentPlanState({
    this.isLoading = false,
    this.plan,
    this.error,
  });

  TreatmentPlanState copyWith(
      {bool? isLoading, TreatmentPlan? plan, String? error}) {
    return TreatmentPlanState(
      isLoading: isLoading ?? this.isLoading,
      plan: plan ?? this.plan,
      error: error ?? this.error,
    );
  }
}

class TreatmentPlanNotifier extends StateNotifier<TreatmentPlanState> {
  TreatmentPlanNotifier() : super(const TreatmentPlanState());

  Future<void> generate({
    required String diagnosis,
    required List<String> symptoms,
    required int patientAge,
    required List<String> medicalHistory,
    Uint8List? xRayImageBytes,
    String? xRayMimeType,
  }) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final plan = await AiDentalService.instance.suggestTreatmentPlan(
        diagnosis: diagnosis,
        symptoms: symptoms,
        patientAge: patientAge,
        medicalHistory: medicalHistory,
        xRayImageBytes: xRayImageBytes,
        xRayMimeType: xRayMimeType,
      );
      state = state.copyWith(isLoading: false, plan: plan);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  void reset() => state = const TreatmentPlanState();
}

final treatmentPlanProvider =
    StateNotifierProvider<TreatmentPlanNotifier, TreatmentPlanState>((ref) {
  return TreatmentPlanNotifier();
});

// ═══════════════════════════════════════════════════════════
// Chatbot State
// ═══════════════════════════════════════════════════════════

class ChatMessage {
  final String role; // 'user' or 'model'
  final String text;
  final DateTime time;

  const ChatMessage(
      {required this.role, required this.text, required this.time});
}

class ChatState {
  final List<ChatMessage> messages;
  final bool isTyping;
  final String? error;

  const ChatState({
    this.messages = const [],
    this.isTyping = false,
    this.error,
  });

  ChatState copyWith(
      {List<ChatMessage>? messages, bool? isTyping, String? error}) {
    return ChatState(
      messages: messages ?? this.messages,
      isTyping: isTyping ?? this.isTyping,
      error: error,
    );
  }
}

class ChatNotifier extends StateNotifier<ChatState> {
  ChatNotifier() : super(const ChatState());

  void addSystemMessage(String text) {
    final msg = ChatMessage(role: 'model', text: text, time: DateTime.now());
    state = state.copyWith(messages: [...state.messages, msg]);
  }

  Future<void> send(String text) async {
    if (text.trim().isEmpty) return;

    final userMsg = ChatMessage(role: 'user', text: text, time: DateTime.now());
    state = state.copyWith(
        messages: [...state.messages, userMsg], isTyping: true, error: null);

    try {
      final history = state.messages
          .where((m) => m.role == 'user' || m.role == 'model')
          .map((m) => {'role': m.role, 'content': m.text})
          .toList();

      final response = await AiDentalService.instance.chatWithAI(
        message: text,
        chatHistory: history,
      );

      final botMsg =
          ChatMessage(role: 'model', text: response, time: DateTime.now());
      state = state
          .copyWith(messages: [...state.messages, botMsg], isTyping: false);
    } catch (e) {
      final errorText = e.toString().replaceFirst('Exception: ', '');
      state = state.copyWith(isTyping: false, error: errorText);
    }
  }

  void clear() => state = const ChatState();
}

final chatProvider = StateNotifierProvider<ChatNotifier, ChatState>((ref) {
  final notifier = ChatNotifier();
  // Initial welcome message
  notifier.addSystemMessage(
    'مرحباً! أنا مساعدك الذكي في طب الأسنان 🦷\n\n'
    'يمكنني مساعدتك في:\n'
    '• الإجابة عن أسئلة العناية بالأسنان\n'
    '• شرح الإجراءات العلاجية\n'
    '• نصائح ما قبل/بعد العلاج\n\n'
    '⚠️ ملاحظة: لا أقدم تشخيصات طبية نهائية. للحالات الطارئة، يرجى مراجعة طبيبك فوراً.',
  );
  return notifier;
});
