import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/ai_chatbot_service.dart';

class DentalChatbotScreen extends StatefulWidget {
  const DentalChatbotScreen({super.key});

  @override
  State<DentalChatbotScreen> createState() => _DentalChatbotScreenState();
}

class _DentalChatbotScreenState extends State<DentalChatbotScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<Map<String, dynamic>> _messages = [];
  bool _isTyping = false;
  String _currentResponse = '';
  StreamSubscription<String>? _streamSubscription;

  final List<Map<String, String>> _quickQuestions = [
    {'icon': '🦷', 'text': 'ما هي أعراض التهاب لب السن؟'},
    {'icon': '😰', 'text': 'ألم الأسنان المفاجئ - ما السبب؟'},
    {'icon': '🪥', 'text': 'كيف أعتني بأسناني بعد التقويم؟'},
    {'icon': '💰', 'text': 'تكلفة زراعة الأسنان التقريبية'},
    {'icon': '😷', 'text': 'نصائح قبل وبعد خلع ضرس العقل'},
    {'icon': '✨', 'text': 'ما الفرق بين التبييض المنزلي والعيادي؟'},
  ];

  @override
  void initState() {
    super.initState();
    _addBotMessage(
      'مرحباً! أنا مساعدك الذكي في طب الأسنان 🦷\n\n'
      'يمكنني مساعدتك في:\n'
      '• الإجابة عن أسئلة العناية بالأسنان\n'
      '• شرح الإجراءات العلاجية\n'
      '• نصائح ما قبل/بعد العلاج\n'
      '• معلومات عن التكاليف التقريبية\n\n'
      '⚠️ ملاحظة: لا أقدم تشخيصات طبية نهائية. للحالات الطارئة، يرجى مراجعة طبيبك فوراً.',
    );
  }

  @override
  void dispose() {
    _streamSubscription?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _addBotMessage(String text) {
    setState(() {
      _messages.add({
        'role': 'model',
        'text': text,
        'time': DateTime.now(),
      });
    });
    _scrollToBottom();
  }

  void _addUserMessage(String text) {
    setState(() {
      _messages.add({
        'role': 'user',
        'text': text,
        'time': DateTime.now(),
      });
    });
    _scrollToBottom();
  }

  Future<void> _sendMessage(String text) async {
    if (text.trim().isEmpty) return;

    _addUserMessage(text);
    _messageController.clear();

    setState(() {
      _isTyping = true;
      _currentResponse = '';
    });

    setState(() {
      _messages.add({
        'role': 'model',
        'text': '',
        'time': DateTime.now(),
        'isStreaming': true,
      });
    });

    try {
      final history = _messages
          .where((m) => m['role'] == 'user' || m['role'] == 'model')
          .map((m) => {
                'role': m['role'] as String,
                'content': m['text'] as String,
              })
          .toList();

      _streamSubscription = AiChatbotService.instance
          .sendMessageStream(message: text, chatHistory: history)
          .listen(
        (chunk) {
          setState(() {
            _currentResponse += chunk;
            final lastIndex = _messages.length - 1;
            if (lastIndex >= 0 && _messages[lastIndex]['isStreaming'] == true) {
              _messages[lastIndex]['text'] = _currentResponse;
            }
          });
          _scrollToBottom();
        },
        onDone: () {
          setState(() {
            _isTyping = false;
            final lastIndex = _messages.length - 1;
            if (lastIndex >= 0) {
              _messages[lastIndex]['isStreaming'] = false;
            }
          });
          _scrollToBottom();
        },
        onError: (error) {
          setState(() {
            _isTyping = false;
            final lastIndex = _messages.length - 1;
            if (lastIndex >= 0) {
              _messages[lastIndex]['isStreaming'] = false;
              _messages[lastIndex]['text'] =
                  '⚠️ حدث خطأ: $error\n\nجرب مرة أخرى أو تحقق من اتصال الإنترنت.';
            }
          });
        },
      );
    } catch (e) {
      setState(() {
        _isTyping = false;
        final lastIndex = _messages.length - 1;
        if (lastIndex >= 0) {
          _messages[lastIndex]['isStreaming'] = false;
          _messages[lastIndex]['text'] = '⚠️ خطأ غير متوقع: $e';
        }
      });
    }
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFF3B82F6).withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.psychology_rounded,
                color: Color(0xFF3B82F6),
                size: 22,
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'مساعد الأسنان الذكي',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Colors.green,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'متصل',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        centerTitle: false,
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: Colors.black,
      ),
      body: Column(
        children: [
          Expanded(
            child: _messages.isEmpty
                ? _buildEmptyState()
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final msg = _messages[index];
                      final isUser = msg['role'] == 'user';
                      final isStreaming = msg['isStreaming'] == true;
                      return _buildMessageBubble(
                        text: msg['text'],
                        isUser: isUser,
                        isStreaming: isStreaming,
                        time: msg['time'] as DateTime,
                      );
                    },
                  ),
          ),
          if (_isTyping)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: Colors.white,
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF3B82F6).withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.psychology_rounded,
                      color: Color(0xFF3B82F6),
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'يكتب الآن',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade500,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildTypingDots(),
                ],
              ),
            ),
          if (_messages.length <= 2)
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: SizedBox(
                height: 44,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: _quickQuestions.length,
                  itemBuilder: (context, index) {
                    final q = _quickQuestions[index];
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        avatar: Text(q['icon']!,
                            style: const TextStyle(fontSize: 16)),
                        label: Text(
                          q['text']!,
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                        backgroundColor: const Color(0xFFF1F5F9),
                        side: BorderSide(color: Colors.grey.shade200),
                        onPressed: () => _sendMessage(q['text']!),
                      ),
                    );
                  },
                ),
              ),
            ),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: SafeArea(
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Row(
                        children: [
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextField(
                              controller: _messageController,
                              decoration: const InputDecoration(
                                hintText: 'اكتب سؤالك هنا...',
                                border: InputBorder.none,
                                contentPadding:
                                    EdgeInsets.symmetric(vertical: 14),
                              ),
                              textInputAction: TextInputAction.send,
                              onSubmitted: _sendMessage,
                              maxLines: null,
                            ),
                          ),
                          IconButton(
                            onPressed: () =>
                                _sendMessage(_messageController.text),
                            icon: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: const BoxDecoration(
                                color: Color(0xFF3B82F6),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.send_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypingDots() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildDot(0),
        const SizedBox(width: 4),
        _buildDot(1),
        const SizedBox(width: 4),
        _buildDot(2),
      ],
    );
  }

  Widget _buildDot(int index) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: 6,
      height: 6,
      decoration: BoxDecoration(
        color: Colors.grey.shade400,
        shape: BoxShape.circle,
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFF3B82F6).withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.chat_bubble_outline_rounded,
              size: 48,
              color: Color(0xFF3B82F6),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'ابدأ محادثة مع مساعد الأسنان',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Colors.grey.shade800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'اختر سؤالاً سريعاً من الأسفل أو اكتب سؤالك',
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey.shade500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble({
    required String text,
    required bool isUser,
    required bool isStreaming,
    required DateTime time,
  }) {
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(
          bottom: 12,
          left: isUser ? 60 : 0,
          right: isUser ? 0 : 60,
        ),
        child: Column(
          crossAxisAlignment:
              isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (!isUser) ...[
                  Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF3B82F6).withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.psychology_rounded,
                      color: Color(0xFF3B82F6),
                      size: 14,
                    ),
                  ),
                ],
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: isUser ? const Color(0xFF3B82F6) : Colors.white,
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(18),
                        topRight: const Radius.circular(18),
                        bottomLeft: Radius.circular(isUser ? 18 : 4),
                        bottomRight: Radius.circular(isUser ? 4 : 18),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.shade200,
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          text,
                          style: TextStyle(
                            fontSize: 14,
                            color: isUser ? Colors.white : Colors.grey.shade800,
                            height: 1.6,
                          ),
                        ),
                        if (isStreaming)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: isUser
                                    ? Colors.white70
                                    : const Color(0xFF3B82F6),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _formatTime(time),
              style: TextStyle(
                fontSize: 10,
                color: Colors.grey.shade400,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }
}
