import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:url_launcher/url_launcher.dart';

import '../../../../theme/app_theme.dart';
import '../../common/ui/widgets/scenic_sun_illustration.dart';
import '../../wellness/ui/widgets/crisis_resources_sheet.dart';
import '../model/chat_message.dart';
import '../view_model/chat_view_model.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _textCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final FocusNode _focusNode = FocusNode();

  // Voice speech-to-text
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _speechInitialized = false;
  bool _isListening = false;

  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnimation;

  static const _quickPrompts = [
    'I feel completely overwhelmed by my workload.',
    'Can you guide me through a calming grounding exercise?',
    'I am having trouble sleeping because my mind won’t stop racing.',
    'How do I reframe anxious thoughts?',
  ];

  @override
  void initState() {
    super.initState();
    _initSpeech();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.22).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    _scrollCtrl.dispose();
    _focusNode.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _initSpeech() async {
    try {
      _speechInitialized = await _speech.initialize(
        onError: (_) {
          if (mounted) setState(() => _isListening = false);
        },
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            if (mounted) setState(() => _isListening = false);
          }
        },
      );
    } catch (_) {}
  }

  void _toggleListening() async {
    HapticFeedback.lightImpact();
    if (!_speechInitialized) {
      await _initSpeech();
    }

    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
    } else {
      final available = await _speech.initialize();
      if (available) {
        if (mounted) setState(() => _isListening = true);
        await _speech.listen(
          onResult: (result) {
            if (mounted) {
              setState(() {
                _textCtrl.text = result.recognizedWords;
                _textCtrl.selection = TextSelection.fromPosition(
                  TextPosition(offset: _textCtrl.text.length),
                );
              });
            }
          },
        );
      }
    }
  }

  void _sendMessage([String? text]) {
    final messageText = text ?? _textCtrl.text;
    if (messageText.trim().isEmpty) return;

    HapticFeedback.lightImpact();
    ref.read(chatViewModelProvider.notifier).sendMessage(messageText);

    _textCtrl.clear();
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _callHelpline(String number) async {
    final uri = Uri.parse('tel:$number');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chatState = ref.watch(chatViewModelProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? const Color(0xFF14151E) : const Color(0xFFF6F2EB);

    ref.listen(chatViewModelProvider, (_, next) {
      _scrollToBottom();
    });

    return Scaffold(
      backgroundColor: canvasBg,
      body: SafeArea(
        child: Column(
          children: [
            // ── Top Bar / Header ───────────────────────────────────────────
            _buildHeader(context, isDark),

            // ── Messages Stream ─────────────────────────────────────────────
            Expanded(
              child: ListView.builder(
                controller: _scrollCtrl,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                itemCount:
                    chatState.messages.length + (chatState.isThinking ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index == chatState.messages.length &&
                      chatState.isThinking) {
                    return _buildThinkingBubble(
                      chatState.thinkingPhase,
                      isDark,
                    );
                  }

                  final message = chatState.messages[index];
                  final isLatest = (index == chatState.messages.length - 1);
                  return _buildMessageItem(
                    context,
                    message,
                    isDark,
                    isLatest: isLatest,
                    isThinking: chatState.isThinking,
                  );
                },
              ),
            ),

            // ── Quick Starters (shown if only 1 welcome message) ────────────
            if (chatState.messages.length <= 1 && !chatState.isThinking)
              _buildQuickPrompts(isDark),

            // ── Bottom Message Input Bar ────────────────────────────────────
            _buildInputArea(context, chatState.isThinking, isDark),
          ],
        ),
      ),
    );
  }

  Future<void> _showConversationHistory(bool isDark) async {
    final viewModel = ref.read(chatViewModelProvider.notifier);
    try {
      final conversations = await viewModel.listConversations();
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: isDark ? const Color(0xFF1C1E2A) : Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (sheetContext) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height * 0.72,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                  child: Text(
                    'Your conversations',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : const Color(0xFF2A1C12),
                    ),
                  ),
                ),
                Expanded(
                  child: conversations.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              'Your saved conversations will appear here.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: isDark
                                    ? Colors.white60
                                    : const Color(0xFF7D6E66),
                              ),
                            ),
                          ),
                        )
                      : ListView.separated(
                          itemCount: conversations.length,
                          separatorBuilder: (_, _) => Divider(
                            height: 1,
                            indent: 72,
                            color: isDark
                                ? Colors.white12
                                : const Color(0xFFECE5DC),
                          ),
                          itemBuilder: (context, index) {
                            final conversation = conversations[index];
                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor: isDark
                                    ? const Color(0xFF2B2E3D)
                                    : const Color(0xFFF6F2EB),
                                child: Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  color: isDark
                                      ? Colors.white70
                                      : const Color(0xFF8B6B56),
                                  size: 19,
                                ),
                              ),
                              title: Text(
                                conversation.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: isDark
                                      ? Colors.white
                                      : const Color(0xFF2A1C12),
                                ),
                              ),
                              subtitle: Text(
                                conversation.preview,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isDark
                                      ? Colors.white60
                                      : const Color(0xFF7D6E66),
                                ),
                              ),
                              trailing: Text(
                                DateFormat(
                                  'MMM d',
                                ).format(conversation.updatedAt),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isDark
                                      ? Colors.white38
                                      : const Color(0xFF9E8E85),
                                ),
                              ),
                              onTap: () {
                                Navigator.of(sheetContext).pop();
                                viewModel.openConversation(conversation.id);
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not load chat history: $error')),
        );
      }
    }
  }

  Widget _buildHeader(BuildContext context, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C1E2A) : Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          // Khayal-AI Avatar with Live Pulse Dot
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFDE6B48).withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: ScenicSunIllustration(
                    height: 32,
                    compactSun: true,
                    showHills: false,
                  ),
                ),
              ),
              Positioned(
                bottom: 1,
                right: 1,
                child: Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: const Color(0xFF90A959),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isDark ? const Color(0xFF1C1E2A) : Colors.white,
                      width: 2,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),

          // Title & Subtitle
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Khayal-AI',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.title18.copyWith(
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF221400),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFBDDC90).withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'Active',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF4C6A23),
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  'Empathetic Non-Diagnostic Therapy Assistant',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: isDark ? Colors.white60 : const Color(0xFF7D6E66),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),

          IconButton(
            tooltip: 'Chat history',
            onPressed: () => _showConversationHistory(isDark),
            icon: Icon(
              Icons.history_rounded,
              color: isDark ? Colors.white70 : const Color(0xFF6E5F57),
              size: 22,
            ),
          ),

          // Start a fresh conversation while keeping saved chats.
          IconButton(
            tooltip: 'New Conversation',
            onPressed: () {
              HapticFeedback.mediumImpact();
              ref.read(chatViewModelProvider.notifier).clearChat();
            },
            icon: Icon(
              Icons.restart_alt_rounded,
              color: isDark ? Colors.white70 : const Color(0xFF6E5F57),
              size: 22,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageItem(
    BuildContext context,
    ChatMessage message,
    bool isDark, {
    bool isLatest = false,
    bool isThinking = false,
  }) {
    if (message.isCrisis) {
      return _buildCrisisMessageCard(context, message, isDark);
    }

    if (message.isUser) {
      return _buildUserBubble(message, isDark);
    }

    return _buildBotBubble(
      context,
      message,
      isDark,
      isLatest: isLatest,
      isThinking: isThinking,
    );
  }

  Widget _buildUserBubble(ChatMessage message, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // Optional severity status pill
          if (message.severityLabel != null)
            Padding(
              padding: const EdgeInsets.only(right: 6, bottom: 4),
              child: _buildSeverityBadge(
                message.severityLabel!,
                message.severityScore,
              ),
            ),

          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * 0.78,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: const BoxDecoration(
                    color: Color(0xFFDE6B48),
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(20),
                      topRight: Radius.circular(20),
                      bottomLeft: Radius.circular(20),
                      bottomRight: Radius.circular(4),
                    ),
                  ),
                  child: Text(
                    message.content,
                    style: const TextStyle(
                      fontSize: 14.5,
                      color: Colors.white,
                      height: 1.4,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4, right: 6),
            child: Text(
              DateFormat('h:mm a').format(message.timestamp),
              style: TextStyle(
                fontSize: 10,
                color: isDark ? Colors.white38 : const Color(0xFF9E8E85),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBotBubble(
    BuildContext context,
    ChatMessage message,
    bool isDark, {
    bool isLatest = false,
    bool isThinking = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Small Khayal avatar
              Container(
                width: 28,
                height: 28,
                margin: const EdgeInsets.only(top: 2, right: 8),
                decoration: const BoxDecoration(
                  color: Color(0xFFEBDCCB),
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: Icon(
                    Icons.spa_rounded,
                    size: 16,
                    color: Color(0xFF90A959),
                  ),
                ),
              ),

              Flexible(
                child: Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * 0.82,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E202B) : Colors.white,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(4),
                      topRight: Radius.circular(20),
                      bottomLeft: Radius.circular(20),
                      bottomRight: Radius.circular(20),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: SelectableText(
                    message.content,
                    style: TextStyle(
                      fontSize: 14.5,
                      color: isDark ? Colors.white : const Color(0xFF2A1C12),
                      height: 1.45,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Keep retrieved references available without making every reply feel like search results.
          if (message.retrievedCards.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 36, top: 4),
              child: Theme(
                data: Theme.of(
                  context,
                ).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: const EdgeInsets.only(bottom: 4),
                  dense: true,
                  title: Text(
                    'Explore a related practice',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white60 : const Color(0xFF8B6B56),
                    ),
                  ),
                  children: message.retrievedCards.take(2).map((card) {
                    return _buildRetrievedCard(context, card, isDark);
                  }).toList(),
                ),
              ),
            ),

          Padding(
            padding: const EdgeInsets.only(top: 4, left: 38),
            child: Text(
              DateFormat('h:mm a').format(message.timestamp),
              style: TextStyle(
                fontSize: 10,
                color: isDark ? Colors.white38 : const Color(0xFF9E8E85),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Interactive Psychoeducation Card returned by /api/generate
  Widget _buildRetrievedCard(
    BuildContext context,
    RetrievedCard card,
    bool isDark,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFBDDC90).withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: const Color(0xFF90A959),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.menu_book_rounded,
              color: Colors.white,
              size: 16,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  card.title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF263612),
                  ),
                ),
                if (card.condition.isNotEmpty)
                  Text(
                    'Topic: ${card.condition.toUpperCase()}',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF4C6A23),
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            onPressed: () {
              // Navigate to wellness screen or library
              context.push('/wellness');
            },
            icon: const Icon(
              Icons.arrow_forward_ios_rounded,
              size: 14,
              color: Color(0xFF334916),
            ),
          ),
        ],
      ),
    );
  }

  /// Emergency Crisis Interception Card (Shown when XLM severity is severe)
  Widget _buildCrisisMessageCard(
    BuildContext context,
    ChatMessage message,
    bool isDark,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF0ED),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFFFB7A8), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFDE6B48).withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with emergency badge
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFDE6B48),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.favorite_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Immediate Support & Safety Help',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF8B230B),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          Text(
            message.content,
            style: const TextStyle(
              fontSize: 13.5,
              color: Color(0xFF4A180D),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),

          const Text(
            'Free & Confidential Crisis Helplines:',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF7A200B),
            ),
          ),
          const SizedBox(height: 10),

          // Helpline 1: Umang Pakistan
          _buildHelplineTile(
            title: 'Umang Pakistan (24/7 Helpline)',
            phone: '0311 7786264',
            icon: Icons.phone_in_talk_rounded,
          ),
          const SizedBox(height: 8),

          // Helpline 2: Rozan
          _buildHelplineTile(
            title: 'Rozan Mental Health Helpline',
            phone: '0800 22444',
            icon: Icons.support_agent_rounded,
          ),
          const SizedBox(height: 8),

          // Helpline 3: Pakistan Association for Mental Health
          _buildHelplineTile(
            title: 'Pakistan Assoc. for Mental Health',
            phone: '021 111 726 111',
            icon: Icons.local_hospital_rounded,
          ),
          const SizedBox(height: 14),

          // View All Resources Button
          SizedBox(
            width: double.infinity,
            height: 42,
            child: OutlinedButton.icon(
              onPressed: () => CrisisResourcesSheet.show(context),
              icon: const Icon(Icons.shield_outlined, size: 18),
              label: const Text(
                'View All Crisis & Safety Resources',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF8B230B),
                side: const BorderSide(color: Color(0xFFFFB7A8)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHelplineTile({
    required String title,
    required String phone,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFFD2C8)),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFFDE6B48), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF221400),
                  ),
                ),
                Text(
                  phone,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFDE6B48),
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: () => _callHelpline(phone.replaceAll(' ', '')),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDE6B48),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Call',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSeverityBadge(String label, double? score) {
    Color bg;
    Color fg;
    String display;

    switch (label.toLowerCase()) {
      case 'minimal':
        bg = const Color(0xFFBDDC90).withValues(alpha: 0.35);
        fg = const Color(0xFF385312);
        display = 'State: Minimal';
        break;
      case 'mild':
        bg = const Color(0xFFBDDC90).withValues(alpha: 0.5);
        fg = const Color(0xFF2D450C);
        display = 'State: Mild';
        break;
      case 'moderate':
        bg = const Color(0xFFF7A81B).withValues(alpha: 0.25);
        fg = const Color(0xFF754900);
        display = 'State: Moderate';
        break;
      case 'severe':
        bg = const Color(0xFFFFD4CE);
        fg = const Color(0xFF94210B);
        display = 'State: High Distress';
        break;
      default:
        bg = Colors.black.withValues(alpha: 0.05);
        fg = Colors.black87;
        display = 'State: $label';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        display,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }

  Widget _buildThinkingBubble(String? phase, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E202B) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: const Color(0xFFDE6B48),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  phase ?? 'Khayal-AI is reflecting...',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white70 : const Color(0xFF6B584E),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickPrompts(bool isDark) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Explore with Khayal-AI:',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white60 : const Color(0xFF7E6F67),
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _quickPrompts.map((prompt) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    onPressed: () => _sendMessage(prompt),
                    backgroundColor: isDark
                        ? const Color(0xFF222432)
                        : Colors.white,
                    side: BorderSide(
                      color: isDark ? Colors.white12 : const Color(0xFFE5DDD0),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    label: Text(
                      prompt,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: isDark ? Colors.white : const Color(0xFF221400),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputArea(BuildContext context, bool isThinking, bool isDark) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final bottomPad = keyboardOpen
        ? 10.0
        : (72.0 + MediaQuery.paddingOf(context).bottom);

    return Container(
      padding: EdgeInsets.fromLTRB(16, 8, 16, bottomPad),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C1E2A) : Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: Row(
        children: [
          // Speech-to-text mic button
          ScaleTransition(
            scale: _isListening
                ? _pulseAnimation
                : const AlwaysStoppedAnimation(1.0),
            child: GestureDetector(
              onTap: _toggleListening,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _isListening
                      ? const Color(0xFFEF798A)
                      : (isDark
                            ? const Color(0xFF272938)
                            : const Color(0xFFF3ECE1)),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _isListening ? Icons.mic_rounded : Icons.mic_none_rounded,
                  color: _isListening
                      ? Colors.white
                      : (isDark ? Colors.white70 : const Color(0xFF6B5B52)),
                  size: 22,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),

          // Message Input Field
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF252837)
                    : const Color(0xFFF4EFE7),
                borderRadius: BorderRadius.circular(24),
              ),
              child: TextField(
                controller: _textCtrl,
                focusNode: _focusNode,
                maxLines: 4,
                minLines: 1,
                style: TextStyle(
                  fontSize: 14.5,
                  color: isDark ? Colors.white : const Color(0xFF201300),
                ),
                decoration: InputDecoration(
                  hintText: _isListening
                      ? 'Listening to you speak...'
                      : "Share what's on your mind...",
                  hintStyle: TextStyle(
                    fontSize: 13.5,
                    color: isDark ? Colors.white38 : const Color(0xFF9E8E85),
                  ),
                  border: InputBorder.none,
                ),
                onSubmitted: isThinking ? null : (_) => _sendMessage(),
              ),
            ),
          ),
          const SizedBox(width: 10),

          // Send Button
          GestureDetector(
            onTap: isThinking ? null : () => _sendMessage(),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: isThinking
                    ? const Color(0xFFDDD2C4)
                    : const Color(0xFFDE6B48),
                shape: BoxShape.circle,
                boxShadow: [
                  if (!isThinking)
                    BoxShadow(
                      color: const Color(0xFFDE6B48).withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                ],
              ),
              child: const Icon(
                Icons.arrow_upward_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
