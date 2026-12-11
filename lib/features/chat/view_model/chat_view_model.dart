import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../journal/ui/crisis_safety_banner.dart';
import '../../status/repository/daily_wellbeing_checkin_repository.dart';
import '../model/chat_message.dart';
import '../repository/chat_history_repository.dart';
import '../service/chat_api_service.dart';

final chatFirebaseUserProvider = StreamProvider<User?>(
  (ref) => FirebaseAuth.instance.authStateChanges(),
);

class ChatState {
  final List<ChatMessage> messages;
  final bool isThinking;
  final String? thinkingPhase;
  final String? errorMessage;
  final String? userId;
  final String? conversationId;

  const ChatState({
    required this.messages,
    this.isThinking = false,
    this.thinkingPhase,
    this.errorMessage,
    this.userId,
    this.conversationId,
  });

  ChatState copyWith({
    List<ChatMessage>? messages,
    bool? isThinking,
    String? thinkingPhase,
    String? errorMessage,
    String? userId,
    String? conversationId,
    bool clearConversationId = false,
  }) {
    return ChatState(
      messages: messages ?? this.messages,
      isThinking: isThinking ?? this.isThinking,
      thinkingPhase: thinkingPhase,
      errorMessage: errorMessage,
      userId: userId ?? this.userId,
      conversationId: clearConversationId
          ? null
          : conversationId ?? this.conversationId,
    );
  }
}

final chatViewModelProvider = NotifierProvider<ChatViewModel, ChatState>(
  ChatViewModel.new,
);

class ChatViewModel extends Notifier<ChatState> {
  late ChatApiService _apiService;
  late ChatHistoryRepository _historyRepository;
  late DailyWellbeingCheckInRepository _dailyStateRepository;
  String? _ownerUid;

  @override
  ChatState build() {
    _apiService = ref.watch(chatApiServiceProvider);
    _historyRepository = ref.watch(chatHistoryRepositoryProvider);
    _dailyStateRepository = ref.watch(dailyWellbeingCheckInRepositoryProvider);
    final uid = FirebaseAuth.instance.currentUser?.uid;
    _ownerUid = uid;

    // Listen for account changes without rebuilding the chat notifier. Rebuilding
    // during history restoration can race an in-flight message send.
    ref.listen(chatFirebaseUserProvider, (previous, next) {
      final nextUid = next.value?.uid ?? FirebaseAuth.instance.currentUser?.uid;
      if (nextUid == _ownerUid) return;
      _ownerUid = nextUid;
      state = _welcomeState(userId: nextUid);
      if (nextUid != null) {
        scheduleMicrotask(() => _restoreLatestConversation(nextUid));
      }
    });

    if (uid != null) {
      scheduleMicrotask(() => _restoreLatestConversation(uid));
    }
    return _welcomeState(userId: uid);
  }

  ChatState _welcomeState({String? userId}) => ChatState(
    userId: userId,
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

  Future<void> _restoreLatestConversation(String uid) async {
    try {
      final conversations = await _historyRepository.listConversations(uid);
      if (_ownerUid != uid || state.userId != uid || conversations.isEmpty) {
        return;
      }
      final latest = conversations.first;
      final messages = await _historyRepository.loadMessages(uid, latest.id);
      if (_ownerUid != uid ||
          state.userId != uid ||
          state.messages.any((message) => message.isUser) ||
          messages.isEmpty) {
        return;
      }
      state = ChatState(
        userId: uid,
        conversationId: latest.id,
        messages: messages,
      );
    } catch (error) {
      debugPrint('[ChatViewModel] Chat history restore failed: $error');
    }
  }

  Future<List<ChatConversationSummary>> listConversations() async {
    final uid = state.userId;
    if (uid == null) return const [];
    return _historyRepository.listConversations(uid);
  }

  Future<void> openConversation(String conversationId) async {
    final uid = state.userId;
    if (uid == null) return;
    final previousState = state;
    state = state.copyWith(
      conversationId: conversationId,
      isThinking: true,
      thinkingPhase: 'Opening your conversation...',
    );
    try {
      final messages = await _historyRepository.loadMessages(
        uid,
        conversationId,
      );
      if (_ownerUid != uid || state.userId != uid) return;
      state = ChatState(
        userId: uid,
        conversationId: conversationId,
        messages: messages.isEmpty
            ? _welcomeState(userId: uid).messages
            : messages,
      );
    } catch (error) {
      debugPrint('[ChatViewModel] Could not open saved conversation: $error');
      if (_ownerUid == uid && state.userId == uid) {
        state = previousState.copyWith(isThinking: false, thinkingPhase: null);
      }
    }
  }

  void _persistMessage(ChatMessage message, {required bool isNewConversation}) {
    final uid = state.userId;
    if (uid == null) return;
    final conversationId = state.conversationId ?? const Uuid().v4();
    if (state.conversationId == null) {
      state = state.copyWith(conversationId: conversationId);
    }
    final firstUserMessage = state.messages.firstWhere(
      (item) => item.isUser,
      orElse: () => message,
    );
    final title = firstUserMessage.content.trim();
    final safeTitle = title.length > 70 ? '${title.substring(0, 67)}…' : title;
    final messageCount = state.messages.where((item) => !item.isError).length;
    unawaited(() async {
      try {
        await _historyRepository.saveMessage(
          uid: uid,
          conversationId: conversationId,
          title: safeTitle.isEmpty ? 'Conversation' : safeTitle,
          message: message,
          isNewConversation: isNewConversation,
          messageCount: messageCount,
        );
      } catch (error) {
        debugPrint('[ChatViewModel] Chat history save failed: $error');
      }
    }());
  }

  /// Send message through the two-tier pipeline: XLM Severity -> Conversational Model
  Future<void> sendMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || state.isThinking) return;

    // 1. Add user message immediately
    final userMessage = ChatMessage(content: trimmed, isUser: true);
    final requestUserId = state.userId;

    state = state.copyWith(
      messages: [...state.messages, userMessage],
      isThinking: true,
      thinkingPhase: 'Khayal-AI is reflecting...',
      errorMessage: null,
    );
    final startsConversation = state.conversationId == null;
    _persistMessage(userMessage, isNewConversation: startsConversation);
    final requestConversationId = state.conversationId;

    try {
      // 2. Step 1: Check severity using XLM-RoBERTa at /predict
      final localCrisis = CrisisScanner.hasCrisisIntent(trimmed);
      final severity = await _apiService.checkSeverity(trimmed);
      if (state.userId != requestUserId ||
          state.conversationId != requestConversationId) {
        return;
      }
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
      _persistMessage(updatedUserMessage, isNewConversation: false);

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
        _persistMessage(emergencyMessage, isNewConversation: false);
        return;
      }

      // 4. Step 3: In non-severe cases, pass to conversational model
      state = state.copyWith(thinkingPhase: 'Khayal-AI is reflecting...');

      // Send recent context up to an estimated input budget. The model's exact
      // context window is configured by the remote generation service.
      final contextMessages = state.messages
          .where((m) => m.id != userMessage.id && !m.isCrisis && !m.isError)
          .toList();
      final firstUserIndex = contextMessages.indexWhere((m) => m.isUser);
      if (firstUserIndex > 0) {
        contextMessages.removeRange(0, firstUserIndex);
      }

      const historyTokenBudget = 1400;
      final selectedHistory = <ChatMessage>[];
      var estimatedHistoryTokens = 0;
      for (final item in contextMessages.reversed) {
        if (selectedHistory.length >= 10) break;
        final estimate = (item.content.length / 4).ceil() + 5;
        if (estimatedHistoryTokens + estimate > historyTokenBudget) break;
        selectedHistory.add(item);
        estimatedHistoryTokens += estimate;
      }
      final recentHistory = selectedHistory.reversed
          .map(
            (m) => {
              'role': m.isUser ? 'user' : 'assistant',
              'content': m.content,
            },
          )
          .toList();
      while (recentHistory.isNotEmpty &&
          recentHistory.first['role'] != 'user') {
        recentHistory.removeAt(0);
      }

      debugPrint(
        '[ChatViewModel] Sending /api/generate with ${recentHistory.length} history messages; estimated history size $estimatedHistoryTokens tokens.',
      );

      var dailyStateContext = '';
      try {
        dailyStateContext = await _dailyStateRepository.getAiContext();
      } catch (error) {
        debugPrint('[ChatViewModel] Daily state context unavailable: $error');
      }
      if (state.userId != requestUserId ||
          state.conversationId != requestConversationId) {
        return;
      }

      final response = await _apiService.generateReply(
        message: trimmed,
        history: recentHistory,
        dailyStateContext: dailyStateContext,
      );
      if (state.userId != requestUserId ||
          state.conversationId != requestConversationId) {
        return;
      }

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
      _persistMessage(botMessage, isNewConversation: false);
    } catch (e) {
      if (state.userId != requestUserId ||
          state.conversationId != requestConversationId) {
        return;
      }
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
    state = _welcomeState(userId: state.userId);
  }
}
