import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../model/journal_entry.dart';
import 'journal_local_dao.dart';

final journalRepositoryProvider = Provider<JournalRepository>((ref) {
  return JournalRepository();
});

class JournalRepository {
  final JournalLocalDao _localDao = JournalLocalDao();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final Uuid _uuid = const Uuid();

  Future<String> _ensureUserId() async {
    if (_auth.currentUser != null) {
      return _auth.currentUser!.uid;
    }
    try {
      final userCred = await _auth.signInAnonymously();
      return userCred.user?.uid ?? 'guest_user';
    } catch (e) {
      debugPrint('[JournalRepository] Firebase sign-in check: $e');
      return 'guest_user';
    }
  }

  String get _currentUserId => _auth.currentUser?.uid ?? 'guest_user';

  CollectionReference<Map<String, dynamic>> _userJournalsRef(String uid) {
    return _firestore.collection('users').doc(uid).collection('journals');
  }

  Future<bool> _isOnline() async {
    try {
      final connectivity = await Connectivity().checkConnectivity();
      if (connectivity.contains(ConnectivityResult.none)) return false;
      return true;
    } catch (_) {
      return false;
    }
  }

  JournalEntry _fromFirestore(Map<String, dynamic> data, String id) {
    final map = Map<String, dynamic>.from(data);
    map['id'] = id;

    if (map['created_at'] is Timestamp) {
      map['created_at'] =
          (map['created_at'] as Timestamp).toDate().toIso8601String();
    }
    if (map['updated_at'] is Timestamp) {
      map['updated_at'] =
          (map['updated_at'] as Timestamp).toDate().toIso8601String();
    }
    if (map['synced_at'] is Timestamp) {
      map['synced_at'] =
          (map['synced_at'] as Timestamp).toDate().toIso8601String();
    }

    // Default entry type and language
    map['entry_type'] ??= 'journal';
    map['language'] ??= 'en';
    map['tags'] ??= [];
    map['detected_keywords'] ??= [];

    return JournalEntry.fromJson(map);
  }

  Map<String, dynamic> _toFirestore(JournalEntry entry) {
    final map = entry.toJson();
    map['created_at'] = Timestamp.fromDate(entry.createdAt);
    map['updated_at'] = Timestamp.fromDate(entry.updatedAt);
    if (entry.syncedAt != null) {
      map['synced_at'] = Timestamp.fromDate(entry.syncedAt!);
    }
    return map;
  }

  /// Fetches entries from Firebase Firestore and caches in SQLite.
  /// If offline or on failure, falls back to local SQLite.
  Future<List<JournalEntry>> fetchEntries({
    int page = 1,
    String? entryType,
    String? language,
  }) async {
    final uid = await _ensureUserId();

    if (await _isOnline()) {
      try {
        debugPrint('[JournalRepository] Fetching journals from Firebase for user $uid');
        final snapshot = await _userJournalsRef(uid)
            .where('is_deleted', isEqualTo: false)
            .orderBy('created_at', descending: true)
            .get();

        final remoteEntries = snapshot.docs
            .map((doc) => _fromFirestore(doc.data(), doc.id))
            .toList();

        // Cache into local SQLite
        for (final entry in remoteEntries) {
          await _localDao.insertOrUpdate(entry);
        }

        debugPrint('[JournalRepository] Successfully fetched ${remoteEntries.length} entries from Firebase');
        return remoteEntries;
      } catch (e) {
        debugPrint('[JournalRepository] Firebase fetch error (falling back to SQLite): $e');
      }
    }

    // Fall back to local SQLite
    final localEntries = await _localDao.getAll(uid);
    return localEntries.where((e) => !e.isDeleted).toList();
  }

  /// Creates a new journal entry saved to SQLite and Firebase Firestore.
  Future<JournalEntry> createEntry({
    String? title,
    required String contentText,
    String entryType = 'journal',
    String language = 'en',
    List<String> tags = const [],
    bool isDraft = false,
  }) async {
    final uid = await _ensureUserId();
    final now = DateTime.now();
    final localId = _uuid.v4();

    JournalEntry entry = JournalEntry(
      id: localId,
      userId: uid,
      entryType: 'journal', // Unified journal entry type
      contentText: contentText,
      title: title,
      language: language,
      tags: tags,
      isDraft: isDraft,
      isDeleted: false,
      createdAt: now,
      updatedAt: now,
      syncedAt: null,
    );

    // 1. Save locally in SQLite first
    await _localDao.insertOrUpdate(entry);

    // 2. Save directly to Firebase Firestore
    if (!isDraft && await _isOnline()) {
      try {
        debugPrint('[JournalRepository] Saving entry ${entry.id} to Firebase Firestore');
        await _userJournalsRef(uid).doc(entry.id).set(_toFirestore(entry));

        entry = entry.copyWith(syncedAt: DateTime.now());
        await _localDao.insertOrUpdate(entry);
        debugPrint('[JournalRepository] Successfully saved entry to Firebase');
      } catch (e) {
        debugPrint('[JournalRepository] Firebase save error: $e');
        // Marked as unsynced local draft on failure
        entry = entry.copyWith(isDraft: true);
        await _localDao.insertOrUpdate(entry);
      }
    }

    return entry;
  }

  /// Updates an existing journal entry in SQLite and Firebase.
  Future<JournalEntry> updateEntry({
    required String id,
    String? title,
    required String contentText,
    String? language,
    String? entryType,
    List<String>? tags,
  }) async {
    final uid = await _ensureUserId();
    final existing = await _localDao.getById(id, uid);
    final now = DateTime.now();

    JournalEntry updated = existing != null
        ? existing.copyWith(
            title: title,
            contentText: contentText,
            entryType: 'journal',
            tags: tags ?? existing.tags,
            updatedAt: now,
          )
        : JournalEntry(
            id: id,
            userId: uid,
            entryType: 'journal',
            contentText: contentText,
            title: title,
            language: language ?? 'en',
            tags: tags ?? [],
            createdAt: now,
            updatedAt: now,
          );

    // 1. Update in local SQLite
    await _localDao.insertOrUpdate(updated);

    // 2. Update in Firebase Firestore
    if (await _isOnline()) {
      try {
        debugPrint('[JournalRepository] Updating entry $id in Firebase Firestore');
        await _userJournalsRef(uid).doc(id).set(
              _toFirestore(updated),
              SetOptions(merge: true),
            );
        updated = updated.copyWith(syncedAt: DateTime.now());
        await _localDao.insertOrUpdate(updated);
      } catch (e) {
        debugPrint('[JournalRepository] Firebase update error: $e');
      }
    }

    return updated;
  }

  /// Deletes a journal entry in SQLite and Firebase.
  Future<void> deleteEntry(String id) async {
    final uid = await _ensureUserId();
    await _localDao.softDelete(id, uid);

    if (await _isOnline()) {
      try {
        debugPrint('[JournalRepository] Deleting entry $id from Firebase Firestore');
        await _userJournalsRef(uid).doc(id).delete();
      } catch (e) {
        debugPrint('[JournalRepository] Firebase delete error: $e');
      }
    }
  }

  /// Syncs unsynced local drafts to Firebase.
  Future<int> syncDrafts() async {
    final uid = await _ensureUserId();
    if (!await _isOnline()) return 0;

    int syncedCount = 0;
    try {
      final pending = await _localDao.getPendingSync(uid);
      for (final entry in pending) {
        if (!entry.isDeleted) {
          await _userJournalsRef(uid).doc(entry.id).set(_toFirestore(entry));
          final synced = entry.copyWith(
            isDraft: false,
            syncedAt: DateTime.now(),
          );
          await _localDao.insertOrUpdate(synced);
          syncedCount++;
        }
      }
    } catch (e) {
      debugPrint('[JournalRepository] syncDrafts error: $e');
    }
    return syncedCount;
  }

  Future<int> syncOfflineDrafts() => syncDrafts();

  Future<int> getPendingDraftsCount() async {
    final uid = await _ensureUserId();
    return await _localDao.countPendingSync(uid);
  }
}
