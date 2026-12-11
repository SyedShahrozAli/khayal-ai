import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';

class RetrievedCard {
  final String id;
  final String title;
  final String condition;
  final String tiers;
  final String targetScreen;

  const RetrievedCard({
    required this.id,
    required this.title,
    required this.condition,
    required this.tiers,
    required this.targetScreen,
  });

  factory RetrievedCard.fromJson(Map<String, dynamic> json) {
    return RetrievedCard(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? 'Helpful Practice',
      condition: json['condition'] as String? ?? '',
      tiers: json['tiers'] as String? ?? '',
      targetScreen: json['target_screen'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'condition': condition,
    'tiers': tiers,
    'target_screen': targetScreen,
  };
}

class ChatMessage {
  final String id;
  final String content;
  final bool isUser;
  final DateTime timestamp;
  final String? severityLabel;
  final double? severityScore;
  final bool isCrisis;
  final List<RetrievedCard> retrievedCards;
  final List<String> suggestedFollowUps;
  final bool isError;

  ChatMessage({
    String? id,
    required this.content,
    required this.isUser,
    DateTime? timestamp,
    this.severityLabel,
    this.severityScore,
    this.isCrisis = false,
    this.retrievedCards = const [],
    this.suggestedFollowUps = const [],
    this.isError = false,
  }) : id = id ?? const Uuid().v4(),
       timestamp = timestamp ?? DateTime.now();

  factory ChatMessage.fromFirestore(String id, Map<String, dynamic> data) {
    final rawTimestamp = data['timestamp'];
    final timestamp = rawTimestamp is Timestamp
        ? rawTimestamp.toDate()
        : DateTime.tryParse(rawTimestamp?.toString() ?? '') ?? DateTime.now();
    final rawCards = data['retrievedCards'];
    final cards = rawCards is List
        ? rawCards
              .whereType<Map>()
              .map(
                (card) =>
                    RetrievedCard.fromJson(Map<String, dynamic>.from(card)),
              )
              .toList()
        : const <RetrievedCard>[];
    final rawFollowUps = data['suggestedFollowUps'];

    return ChatMessage(
      id: id,
      content: data['content'] as String? ?? '',
      isUser: data['isUser'] as bool? ?? false,
      timestamp: timestamp,
      severityLabel: data['severityLabel'] as String?,
      severityScore: (data['severityScore'] as num?)?.toDouble(),
      isCrisis: data['isCrisis'] as bool? ?? false,
      retrievedCards: cards,
      suggestedFollowUps: rawFollowUps is List
          ? rawFollowUps.whereType<String>().toList()
          : const [],
    );
  }

  Map<String, dynamic> toFirestore() => {
    'content': content,
    'isUser': isUser,
    'timestamp': Timestamp.fromDate(timestamp),
    'isCrisis': isCrisis,
    'retrievedCards': retrievedCards.map((card) => card.toJson()).toList(),
    'suggestedFollowUps': suggestedFollowUps,
    if (severityLabel != null) 'severityLabel': severityLabel,
    if (severityScore != null) 'severityScore': severityScore,
  };

  ChatMessage copyWith({
    String? content,
    String? severityLabel,
    double? severityScore,
    bool? isCrisis,
    List<RetrievedCard>? retrievedCards,
    List<String>? suggestedFollowUps,
    bool? isError,
  }) {
    return ChatMessage(
      id: id,
      content: content ?? this.content,
      isUser: isUser,
      timestamp: timestamp,
      severityLabel: severityLabel ?? this.severityLabel,
      severityScore: severityScore ?? this.severityScore,
      isCrisis: isCrisis ?? this.isCrisis,
      retrievedCards: retrievedCards ?? this.retrievedCards,
      suggestedFollowUps: suggestedFollowUps ?? this.suggestedFollowUps,
      isError: isError ?? this.isError,
    );
  }
}
