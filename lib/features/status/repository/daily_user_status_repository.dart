import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../../../constants/constants.dart';
import '../../../constants/database_constants.dart';
import '../../../utils/database_helper.dart';
import '../../activity/repository/activity_repository.dart';
import '../../chat/service/chat_api_service.dart';
import '../model/daily_user_status.dart';
import 'daily_wellbeing_checkin_repository.dart';

final dailyUserStatusRepositoryProvider = Provider<DailyUserStatusRepository>((
  ref,
) {
  return DailyUserStatusRepository(
    activityRepo: ref.watch(activityRepositoryProvider),
    chatApi: ref.watch(chatApiServiceProvider),
    checkInRepo: ref.watch(dailyWellbeingCheckInRepositoryProvider),
  );
});

class DailyUserStatusRepository {
  final ActivityRepository _activityRepo;
  final ChatApiService _chatApi;
  final DailyWellbeingCheckInRepository _checkInRepo;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  DailyUserStatusRepository({
    required ActivityRepository activityRepo,
    required ChatApiService chatApi,
    required DailyWellbeingCheckInRepository checkInRepo,
  }) : _activityRepo = activityRepo,
       _chatApi = chatApi,
       _checkInRepo = checkInRepo;

  Future<Database> get _db => DatabaseHelper.instance.database;

  Future<String> _ensureUserId() async {
    if (_auth.currentUser != null) return _auth.currentUser!.uid;
    try {
      final cred = await _auth.signInAnonymously();
      return cred.user?.uid ?? 'guest_user';
    } catch (_) {
      return 'guest_user';
    }
  }

  Future<bool> _isOnline() async {
    try {
      final conn = await Connectivity().checkConnectivity();
      return !conn.contains(ConnectivityResult.none);
    } catch (_) {
      return false;
    }
  }

  String _dateString([DateTime? dt]) {
    final now = dt ?? DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  /// Aggregates self-reported mood and completed activities for the given date.
  /// Journal entries are private and never read by this status pipeline.
  /// Persists in local SQLite and Firebase Firestore.
  Future<DailyUserStatus> compileAndProcessStatus({
    String? targetDate,
    bool forceAnalysis = false,
  }) async {
    final date = targetDate ?? _dateString();
    final uid = await _ensureUserId();

    // 1. Check existing cached status
    final existing = await getDailyStatus(date);

    // 2. Fetch today's check-in mood
    int? moodIndex;
    String? moodLabel;
    final prefs = await SharedPreferences.getInstance();
    await _scrubLegacyJournalFields(uid, prefs);
    if (prefs.getString(Constants.moodDateKey) == date) {
      moodIndex = prefs.getInt(Constants.moodKey);
    }
    final moods = await _activityRepo.getMoodsSince(
      DateTime.now().subtract(const Duration(days: 1)),
    );
    for (final m in moods) {
      if (m.date == date) {
        moodIndex = m.moodIndex;
        moodLabel = m.label;
        break;
      }
    }
    if (moodIndex != null && moodLabel == null) {
      const labels = ['Very Sad', 'Sad', 'Okay', 'Happy', 'Excited'];
      if (moodIndex >= 0 && moodIndex < labels.length) {
        moodLabel = labels[moodIndex];
      }
    }

    final todayCheckIn = date == _dateString()
        ? await _checkInRepo.getToday()
        : null;
    if (todayCheckIn != null) {
      moodIndex = todayCheckIn.mood;
      const labels = ['Very Sad', 'Sad', 'Okay', 'Happy', 'Excited'];
      moodLabel = labels[todayCheckIn.mood.clamp(0, 4).toInt()];
    }

    // 3. Fetch completed wellness activities on this date
    final daySessions = await _activityRepo.getTodayExerciseSessions(
      DateTime.tryParse(date),
    );
    final activityTitles = daySessions.map((s) => s.title).toSet().toList();
    final activitiesCount = daySessions.length;

    // Check if new data has arrived since last analysis
    final hasNewData =
        existing == null ||
        existing.activitiesCount != activitiesCount ||
        existing.checkInMoodIndex != moodIndex;

    String? severityLabel = existing?.severityLabel;
    double? severityScore = existing?.severityScore;
    String? aiInsight = existing?.aiInsight;
    bool isAnalyzed = existing?.isAnalyzed ?? false;

    final hasAnyData =
        moodIndex != null || activitiesCount > 0 || todayCheckIn != null;

    // 5. Run AI Analysis if requested, newly updated, or never analyzed
    if (todayCheckIn?.shareWithAi == true &&
        hasAnyData &&
        (forceAnalysis || !isAnalyzed || hasNewData)) {
      debugPrint('[DailyUserStatusRepo] Running AI analysis for date: $date');

      // Prepare context for XLM-RoBERTa
      final mentalContextBuffer = StringBuffer();
      final dailyStateContext = await _checkInRepo.getAiContext();
      if (dailyStateContext.isNotEmpty) {
        mentalContextBuffer.write(
          'Recent self-reported daily state: $dailyStateContext. ',
        );
      }
      if (moodLabel != null) {
        mentalContextBuffer.write('User mood today: $moodLabel. ');
      }
      if (activityTitles.isNotEmpty) {
        mentalContextBuffer.write(
          'Completed coping activities: ${activityTitles.join(', ')}.',
        );
      }

      final contextText = mentalContextBuffer.toString().trim();

      try {
        // A. Severity Classification with XLM-RoBERTa
        final severity = await _chatApi.checkSeverity(contextText);
        severityLabel = severity.label;
        severityScore = severity.score;

        // B. 1-Line Statement from Conversational Model
        aiInsight = await _chatApi.generateDailyInsight(
          moodLabel: moodLabel,
          activities: activityTitles,
          dailyStateContext: dailyStateContext,
        );

        isAnalyzed = true;
      } catch (e) {
        debugPrint('[DailyUserStatusRepo] AI analysis fallback: $e');
        severityLabel ??= 'minimal';
        severityScore ??= 1.0;
        aiInsight ??= 'You took thoughtful steps toward mental balance today.';
        isAnalyzed = true;
      }
    }

    final status = DailyUserStatus(
      date: date,
      userId: uid,
      checkInMoodIndex: moodIndex,
      checkInMoodLabel: moodLabel,
      journalCount: 0,
      journalSnippets: null,
      activitiesCount: activitiesCount,
      activitiesList: activityTitles,
      severityLabel: severityLabel,
      severityScore: severityScore,
      aiInsight: aiInsight,
      updatedAt: DateTime.now(),
      isAnalyzed: isAnalyzed,
    );

    // 6. Save in local SQLite
    await _saveToLocalSql(status);

    // 7. Save in Firebase Firestore
    await _saveToFirestore(status);

    return status;
  }

  Future<void> _saveToLocalSql(DailyUserStatus status) async {
    try {
      final db = await _db;
      await db.insert(
        DailyUserStatusTable.tableName,
        status.toSqlMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      debugPrint('[DailyUserStatusRepo] SQLite save error: $e');
    }
  }

  Future<void> _saveToFirestore(DailyUserStatus status) async {
    if (!await _isOnline()) return;
    try {
      final uid = status.userId;
      final docRef = _firestore
          .collection('users')
          .doc(uid)
          .collection('daily_status')
          .doc(status.date);

      final data = status.toJson();
      data['updated_at'] = Timestamp.fromDate(status.updatedAt);
      data['journal_count'] = FieldValue.delete();
      data['journal_snippets'] = FieldValue.delete();

      await docRef.set(data, SetOptions(merge: true));
      debugPrint(
        '[DailyUserStatusRepo] Successfully saved status to Firebase for ${status.date}',
      );
    } catch (e) {
      debugPrint('[DailyUserStatusRepo] Firebase Firestore save error: $e');
    }
  }

  Future<void> _scrubLegacyJournalFields(
    String uid,
    SharedPreferences prefs,
  ) async {
    final migrationKey = 'daily_status_journal_fields_removed_v1_$uid';
    if (prefs.getBool(migrationKey) == true) return;
    try {
      final collection = _firestore
          .collection('users')
          .doc(uid)
          .collection('daily_status');
      final snapshot = await collection.get();
      for (var start = 0; start < snapshot.docs.length; start += 450) {
        final batch = _firestore.batch();
        final end = (start + 450).clamp(0, snapshot.docs.length).toInt();
        for (final doc in snapshot.docs.sublist(start, end)) {
          batch.update(doc.reference, {
            'journal_count': FieldValue.delete(),
            'journal_snippets': FieldValue.delete(),
          });
        }
        await batch.commit();
      }
      await prefs.setBool(migrationKey, true);
    } catch (e) {
      debugPrint('[DailyUserStatusRepo] Legacy journal cleanup pending: $e');
    }
  }

  Future<DailyUserStatus?> getDailyStatus(String date) async {
    final uid = await _ensureUserId();
    try {
      final db = await _db;
      final rows = await db.query(
        DailyUserStatusTable.tableName,
        where:
            '${DailyUserStatusTable.columnDate} = ? AND ${DailyUserStatusTable.columnUserId} = ?',
        whereArgs: [date, uid],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        return DailyUserStatus.fromSqlMap(rows.first);
      }
    } catch (_) {}

    // Fall back to Firestore if online
    if (await _isOnline()) {
      try {
        final doc = await _firestore
            .collection('users')
            .doc(uid)
            .collection('daily_status')
            .doc(date)
            .get();

        if (doc.exists && doc.data() != null) {
          final data = doc.data()!;
          if (data['updated_at'] is Timestamp) {
            data['updated_at'] = (data['updated_at'] as Timestamp)
                .toDate()
                .toIso8601String();
          }
          final status = DailyUserStatus.fromJson(data);
          await _saveToLocalSql(status);
          return status;
        }
      } catch (_) {}
    }

    return null;
  }

  Future<List<DailyUserStatus>> getStatusHistory({int days = 14}) async {
    final list = <DailyUserStatus>[];
    final uid = await _ensureUserId();
    try {
      final db = await _db;
      final rows = await db.query(
        DailyUserStatusTable.tableName,
        where: '${DailyUserStatusTable.columnUserId} = ?',
        whereArgs: [uid],
        orderBy: '${DailyUserStatusTable.columnDate} DESC',
        limit: days,
      );
      list.addAll(rows.map(DailyUserStatus.fromSqlMap));
    } catch (_) {}

    if (list.isEmpty && await _isOnline()) {
      try {
        final snap = await _firestore
            .collection('users')
            .doc(uid)
            .collection('daily_status')
            .orderBy('date', descending: true)
            .limit(days)
            .get();

        for (final doc in snap.docs) {
          final data = doc.data();
          if (data['updated_at'] is Timestamp) {
            data['updated_at'] = (data['updated_at'] as Timestamp)
                .toDate()
                .toIso8601String();
          }
          final s = DailyUserStatus.fromJson(data);
          list.add(s);
          await _saveToLocalSql(s);
        }
      } catch (_) {}
    }

    return list;
  }
}
