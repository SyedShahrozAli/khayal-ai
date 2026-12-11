import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/remote/firebase_provider.dart';
import '../model/chat_message.dart';

final chatHistoryRepositoryProvider = Provider<ChatHistoryRepository>((ref) {
  return ChatHistoryRepository(ref.watch(firebaseFirestoreProvider));
});

class ChatConversationSummary {
  final String id;
  final String title;
  final String preview;
  final DateTime updatedAt;

  const ChatConversationSummary({
    required this.id,
    required this.title,
    required this.preview,
    required this.updatedAt,
  });
}

class ChatHistoryRepository {
  final FirebaseFirestore _firestore;

  const ChatHistoryRepository(this._firestore);

  CollectionReference<Map<String, dynamic>> _conversations(String uid) =>
      _firestore.collection('users').doc(uid).collection('chatConversations');

  Future<List<ChatConversationSummary>> listConversations(String uid) async {
    final snapshot = await _conversations(
      uid,
    ).orderBy('updatedAt', descending: true).limit(50).get();

    return snapshot.docs.map((doc) {
      final data = doc.data();
      final rawDate = data['updatedAt'];
      final updatedAt = rawDate is Timestamp
          ? rawDate.toDate()
          : DateTime.fromMillisecondsSinceEpoch(0);
      return ChatConversationSummary(
        id: doc.id,
        title: data['title'] as String? ?? 'Conversation',
        preview: data['preview'] as String? ?? '',
        updatedAt: updatedAt,
      );
    }).toList();
  }

  Future<List<ChatMessage>> loadMessages(
    String uid,
    String conversationId,
  ) async {
    final snapshot = await _conversations(uid)
        .doc(conversationId)
        .collection('messages')
        .orderBy('timestamp')
        .limit(1000)
        .get();
    return snapshot.docs
        .map((doc) => ChatMessage.fromFirestore(doc.id, doc.data()))
        .toList();
  }

  Future<void> saveMessage({
    required String uid,
    required String conversationId,
    required String title,
    required ChatMessage message,
    required bool isNewConversation,
    required int messageCount,
  }) async {
    final conversation = _conversations(uid).doc(conversationId);
    final batch = _firestore.batch();
    batch.set(
      conversation.collection('messages').doc(message.id),
      message.toFirestore(),
    );
    batch.set(conversation, {
      'title': title,
      'preview': message.content.length > 500
          ? '${message.content.substring(0, 497)}…'
          : message.content,
      'updatedAt': FieldValue.serverTimestamp(),
      'messageCount': messageCount,
      if (isNewConversation) 'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await batch.commit();
  }
}
