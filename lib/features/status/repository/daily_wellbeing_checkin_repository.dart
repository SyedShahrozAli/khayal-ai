import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/daily_wellbeing_checkin.dart';

final dailyCheckInAuthStateProvider = StreamProvider<User?>(
  (ref) => FirebaseAuth.instance.authStateChanges(),
);

final dailyWellbeingCheckInHistoryProvider =
    FutureProvider<List<DailyWellbeingCheckIn>>((ref) {
      ref.watch(dailyCheckInAuthStateProvider);
      return ref.watch(dailyWellbeingCheckInRepositoryProvider).getRecent();
    });

final dailyWellbeingCheckInRepositoryProvider =
    Provider<DailyWellbeingCheckInRepository>(
      (ref) => DailyWellbeingCheckInRepository(),
    );

class DailyWellbeingCheckInRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  DailyWellbeingCheckInRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance;

  String dateKey([DateTime? value]) {
    final date = value ?? DateTime.now();
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  CollectionReference<Map<String, dynamic>> _collection(String uid) =>
      _firestore.collection('users').doc(uid).collection('daily_state');

  Future<DailyWellbeingCheckIn?> getToday() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    final doc = await _collection(user.uid).doc(dateKey()).get();
    final data = doc.data();
    return doc.exists && data != null
        ? DailyWellbeingCheckIn.fromJson(data)
        : null;
  }

  Future<void> save(DailyWellbeingCheckIn checkIn) async {
    final user = _auth.currentUser;
    if (user == null || checkIn.userId != user.uid) {
      throw StateError('Sign in to save your daily check-in.');
    }
    for (final value in [
      checkIn.mood,
      checkIn.stress,
      checkIn.anxiety,
      checkIn.sleepQuality,
      checkIn.energy,
      checkIn.dailyFunctioning,
    ]) {
      if (value < 0 || value > 4) {
        throw RangeError('Daily check-in values must be between 0 and 4.');
      }
    }
    await _collection(
      user.uid,
    ).doc(checkIn.date).set(checkIn.toJson(), SetOptions(merge: true));
    await pruneOlderThanSevenDays(user.uid);
  }

  Future<List<DailyWellbeingCheckIn>> getRecent({
    int days = 7,
    bool aiOnly = false,
  }) async {
    final user = _auth.currentUser;
    if (user == null) return const [];
    try {
      await pruneOlderThanSevenDays(user.uid);
    } catch (_) {
      // Keep the cached last-week view usable when the device is offline.
    }
    final today = DateTime.now();
    final firstDay = DateTime(
      today.year,
      today.month,
      today.day,
    ).subtract(Duration(days: days - 1));
    final firstDate = dateKey(firstDay);
    final snapshot = await _collection(user.uid)
        .where('date', isGreaterThanOrEqualTo: firstDate)
        .where('date', isLessThanOrEqualTo: dateKey())
        .orderBy('date', descending: true)
        .limit(days)
        .get();
    return snapshot.docs
        .map((doc) => DailyWellbeingCheckIn.fromJson(doc.data()))
        .where((item) => !aiOnly || item.shareWithAi)
        .toList();
  }

  Future<void> pruneOlderThanSevenDays([String? uid]) async {
    final userId = uid ?? _auth.currentUser?.uid;
    if (userId == null) return;
    final today = DateTime.now();
    final firstDay = DateTime(
      today.year,
      today.month,
      today.day,
    ).subtract(const Duration(days: 6));
    final snapshot = await _collection(
      userId,
    ).where('date', isLessThan: dateKey(firstDay)).get();
    if (snapshot.docs.isEmpty) return;
    final batch = _firestore.batch();
    for (final doc in snapshot.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  Future<String> getAiContext() async {
    final entries = await getRecent(aiOnly: true);
    if (entries.isEmpty) return '';
    return entries
        .map((entry) {
          String at(List<String> labels, int value) =>
              labels[value.clamp(0, 4).toInt()];
          const moods = ['very sad', 'sad', 'okay', 'happy', 'excited'];
          const levels = ['very low', 'low', 'moderate', 'high', 'very high'];
          const sleep = ['very poor', 'poor', 'fair', 'good', 'very good'];
          const functioning = [
            'very difficult',
            'difficult',
            'moderate',
            'easy',
            'very easy',
          ];
          return '${entry.date}: mood ${at(moods, entry.mood)}, '
              'stress ${at(levels, entry.stress)}, anxiety ${at(levels, entry.anxiety)}, '
              'sleep quality ${at(sleep, entry.sleepQuality)}, '
              'energy ${at(levels, entry.energy)}, '
              'daily functioning ${at(functioning, entry.dailyFunctioning)}';
        })
        .join('\n');
  }
}
