import 'package:cloud_firestore/cloud_firestore.dart';

class DailyWellbeingCheckIn {
  final String date;
  final String timezone;
  final String userId;
  final int mood; // 0..4
  final int stress; // 0..4
  final int anxiety; // 0..4
  final int sleepQuality; // 0..4
  final int energy; // 0..4
  final int dailyFunctioning; // 0..4
  final bool shareWithAi;
  final DateTime updatedAt;

  const DailyWellbeingCheckIn({
    required this.date,
    this.timezone = 'Asia/Karachi',
    required this.userId,
    required this.mood,
    required this.stress,
    required this.anxiety,
    required this.sleepQuality,
    required this.energy,
    required this.dailyFunctioning,
    required this.shareWithAi,
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
    'date': date,
    'timezone': timezone,
    'userId': userId,
    'mood': mood,
    'stress': stress,
    'anxiety': anxiety,
    'sleepQuality': sleepQuality,
    'energy': energy,
    'dailyFunctioning': dailyFunctioning,
    'shareWithAi': shareWithAi,
    'updatedAt': updatedAt,
    'schemaVersion': 1,
  };

  factory DailyWellbeingCheckIn.fromJson(Map<String, dynamic> json) {
    final rawUpdatedAt = json['updatedAt'];
    final updatedAt = rawUpdatedAt is Timestamp
        ? rawUpdatedAt.toDate()
        : rawUpdatedAt is DateTime
        ? rawUpdatedAt
        : DateTime.tryParse(rawUpdatedAt?.toString() ?? '') ?? DateTime.now();
    return DailyWellbeingCheckIn(
      date: json['date'] as String? ?? '',
      timezone: json['timezone'] as String? ?? 'Asia/Karachi',
      userId: json['userId'] as String? ?? '',
      mood: (json['mood'] as num?)?.toInt() ?? 2,
      stress: (json['stress'] as num?)?.toInt() ?? 2,
      anxiety: (json['anxiety'] as num?)?.toInt() ?? 2,
      sleepQuality: (json['sleepQuality'] as num?)?.toInt() ?? 2,
      energy: (json['energy'] as num?)?.toInt() ?? 2,
      dailyFunctioning: (json['dailyFunctioning'] as num?)?.toInt() ?? 2,
      shareWithAi: json['shareWithAi'] as bool? ?? false,
      updatedAt: updatedAt,
    );
  }
}
