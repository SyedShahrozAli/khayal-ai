import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../journal/ui/crisis_safety_banner.dart';
import '../model/chat_message.dart';
import '../service/chat_api_service.dart';

class ChatState {
  final List<ChatMessage> messages;
  final bool isThinking;
  final String? thinkingPhase; // 'Checking safety...', 'Khayal-AI is reflecting...'
  final String? errorMessage;

  const ChatState({
    required this.messages,
    this.isThinking = false,
    this.thinkingPhase,
    this.errorMessage,
  });

  ChatState copyWith({
    List<ChatMessage>? messages,
    bool? isThinking,
    String? thinkingPhase,
    String? errorMessage,
  }) {
    return ChatState(
      messages: messages ?? this.messages,
      isThinking: isThinking ?? this.isThinking,
      thinkingPhase: thinkingPhase,
      errorMessage: errorMessage,
    );
  }
}

final chatViewModelProvider =
    NotifierProvider<ChatViewModel, ChatState>(ChatViewModel.new);

class ChatViewModel extends Notifier<ChatState> {
  late ChatApiService _apiService;

  @override
  ChatState build() {
    _apiService = ref.watch(chatApiServiceProvider);
    return ChatState(
      messages: [
        ChatMessage(
          content:
              'Salam! I am Khayal-AI, your supportive companion for anxiety, stress relief, and mindful reflection.\n\nHow is your heart feeling today? You can share anything on your mind.',
          isUser: false,
          suggestedFollowUps: const [
            'I feel completely overwhelmed by my workload.',
            'Can you guide me through a calming grounding exercise?',
            'How do I quiet my racing thoughts right now?',
          ],
        ),
      ],
    );
  }

  /// Send message through the two-tier pipeline: XLM Severity -> Conversational Model
  Future<void> sendMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || state.isThinking) return;

    // 1. Add user message immediately
    final userMessage = ChatMessage(
      content: trimmed,
      isUser: true,
    );

    state = state.copyWith(
      messages: [...state.messages, userMessage],
      isThinking: true,
      thinkingPhase: 'Checking safety...',
      errorMessage: null,
    );

    try {
      // 2. Step 1: Check severity using XLM-RoBERTa at /predict
      final localCrisis = CrisisScanner.hasCrisisIntent(trimmed);
      final severity = await _apiService.checkSeverity(trimmed);
      final isSevere = severity.isSevere || localCrisis;

      // Update the user message with severity metadata
      final updatedUserMessage = userMessage.copyWith(
        severityLabel: isSevere ? 'severe' : severity.label,
        severityScore: severity.score,
        isCrisis: isSevere,
      );

      final updatedMessages = state.messages.map((m) {
        return m.id == userMessage.id ? updatedUserMessage : m;
      }).toList();

      state = state.copyWith(messages: updatedMessages);

      // 3. Step 2: If SEVERE, DO NOT pass to conversational model
      if (isSevere) {
        final emergencyMessage = ChatMessage(
          content:
              'We hear your deep distress and care deeply about your safety.\n\n'
              'Because Khayal-AI is an automated wellness companion and not an emergency service, '
              'we cannot provide crisis care. Please reach out to these confidential, free helplines '
              'who have trained counselors ready to listen right now.',
          isUser: false,
          isCrisis: true,
          severityLabel: 'severe',
        );

        state = state.copyWith(
          messages: [...state.messages, emergencyMessage],
          isThinking: false,
          thinkingPhase: null,
        );
        return;
      }

      // 4. Step 3: In non-severe cases, pass to conversational model
      state = state.copyWith(thinkingPhase: 'Khayal-AI is reflecting...');

      // Format prior conversation history (excluding the current user message)
      final history = <Map<String, String>>[];
      for (final m in state.messages) {
        if (m.id == userMessage.id || m.isCrisis || m.isError) continue;
        history.add({
          'role': m.isUser ? 'user' : 'assistant',
          'content': m.content,
        });
      }

      // Chat templates in LLMs require history to start with a 'user' turn (not 'assistant')
      while (history.isNotEmpty && history.first['role'] != 'user') {
        history.removeAt(0);
      }

      // Keep only recent context
      final recentHistory = history.length > 6
          ? history.sublist(history.length - 6)
          : history;

      while (recentHistory.isNotEmpty && recentHistory.first['role'] != 'user') {
        recentHistory.removeAt(0);
      }

      debugPrint('[ChatViewModel] Calling /api/generate with message: "$trimmed" and history count: ${recentHistory.length}');

      final response = await _apiService.generateReply(
        message: trimmed,
        history: recentHistory,
      );

      final followUps = _generateFollowUps(trimmed, response.reply);

      final botMessage = ChatMessage(
        content: response.reply,
        isUser: false,
        retrievedCards: response.retrievedCards,
        suggestedFollowUps: followUps,
        severityLabel: severity.label,
        severityScore: severity.score,
      );

      state = state.copyWith(
        messages: [...state.messages, botMessage],
        isThinking: false,
        thinkingPhase: null,
      );
    } catch (e) {
      String details = e.toString();
      if (e is DioException) {
        if (e.response != null) {
          details = 'HTTP ${e.response?.statusCode}: ${e.response?.data}';
        } else {
          details = '${e.type}: ${e.message}';
        }
      }

      debugPrint('[ChatViewModel] Error during sendMessage: $details');

      final errorMessage = ChatMessage(
        content:
            'I had trouble connecting to the reflection service.\n\n'
            'Details: $details',
        isUser: false,
        isError: true,
      );

      state = state.copyWith(
        messages: [...state.messages, errorMessage],
        isThinking: false,
        thinkingPhase: null,
        errorMessage: details,
      );
    }
  }

  /// Generate contextual next prompt suggestions based on query and reply
  List<String> _generateFollowUps(String userQuery, String botReply) {
    final lower = '$userQuery $botReply'.toLowerCase();

    if (lower.contains('anxious') ||
        lower.contains('anxiety') ||
        lower.contains('panic') ||
        lower.contains('nervous') ||
        lower.contains('fear')) {
      return [
        'Can we try a 1-minute calming breathing reset?',
        'How can I stop my thoughts from spiraling?',
        'What is an easy grounding technique I can do right now?',
      ];
    } else if (lower.contains('work') ||
        lower.contains('study') ||
        lower.contains('exam') ||
        lower.contains('burnout') ||
        lower.contains('overwhelm') ||
        lower.contains('stress')) {
      return [
        'Help me break down my tasks into 3 small steps',
        'How can I rest without feeling guilty?',
        'Can you help me prioritize what to focus on first?',
      ];
    } else if (lower.contains('sleep') ||
        lower.contains('night') ||
        lower.contains('tired') ||
        lower.contains('insomnia') ||
        lower.contains('bed')) {
      return [
        'Guide me through a calming pre-sleep relaxation',
        'How do I quiet my racing thoughts before bed?',
        'What should I do if I wake up feeling anxious?',
      ];
    } else if (lower.contains('sad') ||
        lower.contains('depress') ||
        lower.contains('alone') ||
        lower.contains('lonely') ||
        lower.contains('hopeless')) {
      return [
        'What are small, gentle ways to care for myself today?',
        'Can you remind me of reasons to be kind to myself?',
        'Help me reframe this feeling with self-compassion',
      ];
    } else {
      return [
        'Can you give me an example of how to practice this?',
        'What is a positive way to reframe this situation?',
        'Can we do a quick grounding mindfulness exercise?',
      ];
    }
  }

  /// Reset or start a new conversation
  void clearChat() {
    state = ChatState(
      messages: [
        ChatMessage(
          content:
              'Salam! I am Khayal-AI, your supportive companion for anxiety, stress relief, and mindful reflection.\n\nHow is your heart feeling today? You can share anything on your mind.',
          isUser: false,
        ),
      ],
    );
  }
}
