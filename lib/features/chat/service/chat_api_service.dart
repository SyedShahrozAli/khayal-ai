import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/chat_message.dart';

final chatApiServiceProvider = Provider<ChatApiService>((ref) {
  return ChatApiService();
});

class SeverityResult {
  final String label;
  final double score;
  final bool isSevere;

  const SeverityResult({
    required this.label,
    required this.score,
    required this.isSevere,
  });

  factory SeverityResult.safeDefault() {
    return const SeverityResult(label: 'minimal', score: 1.0, isSevere: false);
  }
}

class ChatApiResponse {
  final String reply;
  final List<RetrievedCard> retrievedCards;

  const ChatApiResponse({required this.reply, this.retrievedCards = const []});
}

class ChatApiService {
  static const String baseUrl =
      'https://imprudent-putdown-punctual.ngrok-free.dev';

  final Dio _dio;

  ChatApiService({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: baseUrl,
              connectTimeout: const Duration(seconds: 60),
              receiveTimeout: const Duration(minutes: 3),
              headers: {
                'Content-Type': 'application/json',
                'accept': 'application/json',
                'ngrok-skip-browser-warning': 'true',
              },
            ),
          );

  /// 1. Check severity using XLM-RoBERTa at /predict
  Future<SeverityResult> checkSeverity(String text) async {
    try {
      final response = await _dio.post(
        '/predict',
        data: {'text': text},
        options: Options(
          sendTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
        ),
      );

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data;
        if (data is Map<String, dynamic> && data['predictions'] is List) {
          final predictions = data['predictions'] as List;
          if (predictions.isNotEmpty) {
            final first = predictions[0] as Map<String, dynamic>;
            final label = (first['label'] as String? ?? 'minimal')
                .toLowerCase();
            final score = (first['score'] as num? ?? 0.0).toDouble();

            final isSevere =
                label.contains('severe') ||
                label == 'critical' ||
                label == 'crisis';

            return SeverityResult(
              label: label,
              score: score,
              isSevere: isSevere,
            );
          }
        }
      }
      return SeverityResult.safeDefault();
    } catch (e) {
      debugPrint(
        '[ChatApiService] checkSeverity notice (falling back to safe default): $e',
      );
      return SeverityResult.safeDefault();
    }
  }

  /// 2. Generate conversational response at /api/generate
  Future<ChatApiResponse> generateReply({
    required String message,
    required List<Map<String, String>> history,
    String dailyStateContext = '',
  }) async {
    try {
      const skillPrompt =
          '''You are Khayal-AI, a warm, attentive mental-wellness conversation partner. Be natural and specific to what the person just said. Listen first; do not sound like a search engine, report, or scripted therapist.

Use the conversation history to follow the thread and remember what the person has already shared. Respond to the latest message directly. For personal or emotional sharing, reflect one specific detail or feeling, then offer a warm, simple response. For factual questions, answer directly without forced empathy.

Keep ordinary replies brief and conversational: usually two or three sentences and about 60 words or fewer. If the person asks for steps or a detailed explanation, give at most three short steps and stay under about 100 words. Do not restate the question, add a generic introduction, or pad the answer with extra advice. Ask at most one follow-up question, and only when it helps. It is fine to end with a supportive statement instead of a question.

Always finish the current sentence and thought before stopping. Prefer a shorter complete reply over adding another point that may be cut off. Do not start a list or new paragraph unless you can complete it.

You are not a clinician and must not diagnose, prescribe, or claim certainty about a person's mental health. Keep suggestions gentle, practical, and non-judgmental.''';

      final dailyContext = dailyStateContext.trim().isEmpty
          ? ''
          : '\nRecent self-reported daily check-ins (the user opted into AI personalization):\n'
                '$dailyStateContext\nUse this only when it helps answer the latest message. Treat it as context, not a diagnosis. Do not mention private journal entries; they are not part of this data.\n';
      final transcript = [
        ...history.map(
          (h) =>
              "${h['role'] == 'user' ? 'User' : 'Assistant'}: ${h['content']}",
        ),
        'User: $message',
        'Assistant:',
      ].join('\n');
      final promptWithSkill =
          '$skillPrompt$dailyContext\n\nConversation:\n$transcript';
      final estimatedPromptTokens = (promptWithSkill.length / 4).ceil();
      final outputTokenReserve = _maxReplyTokens(message);
      debugPrint(
        '[ChatApiService] Estimated prompt: ~$estimatedPromptTokens tokens; '
        'output reserve: $outputTokenReserve tokens. This is approximate; '
        'the remote model context limit is server-configured.',
      );

      // Required schema includes 'prompt' (required by FastAPI) along with 'message', 'history', etc.
      final payload = <String, dynamic>{
        'prompt': promptWithSkill,
        'message': message,
        'history': history,
        'max_new_tokens': outputTokenReserve,
        'temperature': 0.7,
      };

      debugPrint(
        '[ChatApiService] Sending /api/generate payload keys: ${payload.keys.toList()}',
      );

      final response = await _dio.post(
        '/api/generate',
        data: payload,
        options: Options(
          receiveTimeout: const Duration(minutes: 3),
          sendTimeout: const Duration(seconds: 60),
        ),
      );

      debugPrint(
        '[ChatApiService] /api/generate response status: ${response.statusCode}',
      );

      if (response.statusCode == 200 && response.data != null) {
        final dynamic data = response.data;
        String replyText = '';
        final List<RetrievedCard> cards = [];

        if (data is Map<String, dynamic>) {
          replyText =
              data['reply'] as String? ??
              data['response'] as String? ??
              data['generated_text'] as String? ??
              data['text'] as String? ??
              data['message'] as String? ??
              '';

          final rawCards = data['retrieved_cards'];
          if (rawCards is List) {
            for (final item in rawCards) {
              if (item is Map<String, dynamic>) {
                cards.add(RetrievedCard.fromJson(item));
              }
            }
          }
        } else if (data is List && data.isNotEmpty) {
          final first = data[0];
          if (first is Map<String, dynamic>) {
            replyText =
                first['generated_text'] as String? ??
                first['reply'] as String? ??
                first['text'] as String? ??
                '';
          } else {
            replyText = data.join('\n');
          }
        } else if (data is String) {
          replyText = data;
        }

        // Clean any residual prompt echo
        if (replyText.contains('Assistant:')) {
          replyText = replyText.split('Assistant:').last.trim();
        }

        if (replyText.isEmpty) {
          replyText =
              'I am here with you. Can you tell me a little more about what is on your mind?';
        }

        return ChatApiResponse(reply: replyText, retrievedCards: cards);
      }

      throw Exception('Unexpected response format from server');
    } on DioException catch (e) {
      debugPrint(
        '[ChatApiService] DioException: ${e.response?.statusCode} -> ${e.response?.data}',
      );
      debugPrint('[ChatApiService] DioException error message: ${e.message}');
      rethrow;
    } catch (e) {
      debugPrint('[ChatApiService] generateReply error: $e');
      rethrow;
    }
  }

  int _maxReplyTokens(String message) {
    final normalized = message.toLowerCase();
    final asksForDepth = RegExp(
      r'\b(explain|steps|plan|guide|help me|why|how do|what should|in detail|break down)\b',
    ).hasMatch(normalized);

    if (asksForDepth || message.trim().split(RegExp(r'\s+')).length >= 35) {
      return 200;
    }
    if (message.trim().split(RegExp(r'\s+')).length <= 8) {
      return 100;
    }
    return 145;
  }

  /// Generates a concise, one short line statement summarizing the user's mental wellness for the day.
  Future<String> generateDailyInsight({
    String? moodLabel,
    List<String> activities = const [],
    String dailyStateContext = '',
  }) async {
    try {
      final buffer = StringBuffer();
      buffer.writeln('User Daily Summary:');
      if (dailyStateContext.trim().isNotEmpty) {
        buffer.writeln(
          '- Recent self-reported state: ${dailyStateContext.trim()}',
        );
      }
      if (moodLabel != null && moodLabel.isNotEmpty) {
        buffer.writeln('- Reported Mood: $moodLabel');
      }
      if (activities.isNotEmpty) {
        buffer.writeln(
          '- Completed Wellness Activities: ${activities.join(', ')}',
        );
      }

      final prompt =
          'You are a compassionate, non-diagnostic mental wellness assistant for Khayal-AI.\n'
          'Based on this daily user check-in data:\n$buffer\n'
          'Provide exactly ONE short, empathetic, reflective sentence (under 20 words) highlighting their mental wellness state today and offering a brief word of encouragement.\n'
          'Do NOT output quotes, bullet points, or multiple sentences. Provide only that one short statement.';

      final payload = <String, dynamic>{
        'prompt': prompt,
        'message': prompt,
        'history': [],
        'max_new_tokens': 60,
        'temperature': 0.6,
      };

      final response = await _dio.post(
        '/api/generate',
        data: payload,
        options: Options(
          receiveTimeout: const Duration(minutes: 2),
          sendTimeout: const Duration(seconds: 40),
        ),
      );

      if (response.statusCode == 200 && response.data != null) {
        final dynamic data = response.data;
        String line = '';
        if (data is Map<String, dynamic>) {
          line =
              data['reply'] as String? ??
              data['response'] as String? ??
              data['generated_text'] as String? ??
              data['text'] as String? ??
              data['message'] as String? ??
              '';
        } else if (data is String) {
          line = data;
        }

        if (line.contains('Assistant:')) {
          line = line.split('Assistant:').last.trim();
        }
        line = line.replaceAll('"', '').trim();

        // Extract first sentence if model returned more
        if (line.contains('.') && line.indexOf('.') < line.length - 1) {
          line = '${line.split('.').first.trim()}.';
        }

        if (line.isNotEmpty) return line;
      }
    } catch (e) {
      debugPrint('[ChatApiService] generateDailyInsight fallback: $e');
    }

    // Fallback based on mood and activities
    if (moodLabel != null) {
      final m = moodLabel.toLowerCase();
      if (m.contains('sad') || m.contains('very sad')) {
        return 'Today carried some heavy moments; honor your feelings and rest gently tonight.';
      } else if (m.contains('happy') || m.contains('excited')) {
        return 'You nurtured a bright, uplifting spirit today—carry that warmth into tomorrow.';
      }
    }
    return 'You took meaningful steps for your peace of mind today; be proud of showing up.';
  }
}
