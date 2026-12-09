import 'dart:convert';
import 'package:flutter/material.dart';

class DailyUserStatus {
  final String date; // YYYY-MM-DD
  final String userId;
  final int? checkInMoodIndex; // 0 to 4
  final String? checkInMoodLabel; // 'Very Sad', 'Sad', 'Okay', 'Happy', 'Excited'
  final int journalCount;
  final String? journalSnippets;
  final int activitiesCount;
  final List<String> activitiesList;
  final String? severityLabel; // 'minimal', 'mild', 'moderate', 'severe'
  final double? severityScore;
  final String? aiInsight; // 1 short line statement from conversational model
  final DateTime updatedAt;
  final bool isAnalyzed;

  const DailyUserStatus({
    required this.date,
    required this.userId,
    this.checkInMoodIndex,
    this.checkInMoodLabel,
    this.journalCount = 0,
    this.journalSnippets,
    this.activitiesCount = 0,
    this.activitiesList = const [],
    this.severityLabel,
    this.severityScore,
    this.aiInsight,
    required this.updatedAt,
    this.isAnalyzed = false,
  });

  bool get hasData =>
      checkInMoodIndex != null || journalCount > 0 || activitiesCount > 0;

  bool get isSevere =>
      severityLabel != null &&
      (severityLabel!.contains('severe') ||
          severityLabel == 'critical' ||
          severityLabel == 'crisis');

  String get friendlySeverityLabel {
    if (severityLabel == null) return 'Pending Analysis';
    final s = severityLabel!.toLowerCase();
    if (s.contains('severe') || s == 'critical') return 'High Strain';
    if (s.contains('moderate')) return 'Moderate Stress';
    if (s.contains('mild')) return 'Mild Tension';
    if (s.contains('minimal')) return 'Calm & Balanced';
    return severityLabel!;
  }

  String get severityEmoji {
    if (severityLabel == null) return '🌱';
    final s = severityLabel!.toLowerCase();
    if (s.contains('severe') || s == 'critical') return '🌧️';
    if (s.contains('moderate')) return '⛅';
    if (s.contains('mild')) return '🌤️';
    if (s.contains('minimal')) return '☀️';
    return '🌿';
  }

  Color get severityColor {
    if (severityLabel == null) return const Color(0xFFF7A81B);
    final s = severityLabel!.toLowerCase();
    if (s.contains('severe') || s == 'critical') return const Color(0xFFDE6B48);
    if (s.contains('moderate')) return const Color(0xFFEF798A);
    if (s.contains('mild')) return const Color(0xFFF7A81B);
    return const Color(0xFF90A959); // minimal / calm
  }

  DailyUserStatus copyWith({
    String? date,
    String? userId,
    int? checkInMoodIndex,
    String? checkInMoodLabel,
    int? journalCount,
    String? journalSnippets,
    int? activitiesCount,
    List<String>? activitiesList,
    String? severityLabel,
    double? severityScore,
    String? aiInsight,
    DateTime? updatedAt,
    bool? isAnalyzed,
  }) {
    return DailyUserStatus(
      date: date ?? this.date,
      userId: userId ?? this.userId,
      checkInMoodIndex: checkInMoodIndex ?? this.checkInMoodIndex,
      checkInMoodLabel: checkInMoodLabel ?? this.checkInMoodLabel,
      journalCount: journalCount ?? this.journalCount,
      journalSnippets: journalSnippets ?? this.journalSnippets,
      activitiesCount: activitiesCount ?? this.activitiesCount,
      activitiesList: activitiesList ?? this.activitiesList,
      severityLabel: severityLabel ?? this.severityLabel,
      severityScore: severityScore ?? this.severityScore,
      aiInsight: aiInsight ?? this.aiInsight,
      updatedAt: updatedAt ?? this.updatedAt,
      isAnalyzed: isAnalyzed ?? this.isAnalyzed,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'date': date,
      'user_id': userId,
      'check_in_mood_index': checkInMoodIndex,
      'check_in_mood_label': checkInMoodLabel,
      'journal_count': journalCount,
      'journal_snippets': journalSnippets,
      'activities_count': activitiesCount,
      'activities_list': activitiesList,
      'severity_label': severityLabel,
      'severity_score': severityScore,
      'ai_insight': aiInsight,
      'updated_at': updatedAt.toIso8601String(),
      'is_analyzed': isAnalyzed,
    };
  }

  factory DailyUserStatus.fromJson(Map<String, dynamic> json) {
    List<String> parseList(dynamic val) {
      if (val == null) return [];
      if (val is List) return val.map((e) => e.toString()).toList();
      try {
        final decoded = jsonDecode(val.toString());
        if (decoded is List) return decoded.map((e) => e.toString()).toList();
      } catch (_) {}
      return [];
    }

    DateTime parseDate(dynamic val) {
      if (val is DateTime) return val;
      if (val is String) return DateTime.tryParse(val) ?? DateTime.now();
      return DateTime.now();
    }

    return DailyUserStatus(
      date: json['date'] as String? ?? '',
      userId: json['user_id'] as String? ?? 'guest_user',
      checkInMoodIndex: json['check_in_mood_index'] as int?,
      checkInMoodLabel: json['check_in_mood_label'] as String?,
      journalCount: json['journal_count'] as int? ?? 0,
      journalSnippets: json['journal_snippets'] as String?,
      activitiesCount: json['activities_count'] as int? ?? 0,
      activitiesList: parseList(json['activities_list']),
      severityLabel: json['severity_label'] as String?,
      severityScore: (json['severity_score'] as num?)?.toDouble(),
      aiInsight: json['ai_insight'] as String?,
      updatedAt: parseDate(json['updated_at']),
      isAnalyzed: json['is_analyzed'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toSqlMap() {
    return {
      'date': date,
      'user_id': userId,
      'check_in_mood_index': checkInMoodIndex,
      'check_in_mood_label': checkInMoodLabel,
      'journal_count': journalCount,
      'journal_snippets': journalSnippets,
      'activities_count': activitiesCount,
      'activities_list': jsonEncode(activitiesList),
      'severity_label': severityLabel,
      'severity_score': severityScore,
      'ai_insight': aiInsight,
      'updated_at': updatedAt.millisecondsSinceEpoch,
      'is_analyzed': isAnalyzed ? 1 : 0,
      'is_synced': 1,
    };
  }

  factory DailyUserStatus.fromSqlMap(Map<String, dynamic> map) {
    List<String> parseList(dynamic val) {
      if (val == null) return [];
      if (val is List) return val.map((e) => e.toString()).toList();
      try {
        final decoded = jsonDecode(val.toString());
        if (decoded is List) return decoded.map((e) => e.toString()).toList();
      } catch (_) {}
      return [];
    }

    return DailyUserStatus(
      date: map['date'] as String? ?? '',
      userId: map['user_id'] as String? ?? 'guest_user',
      checkInMoodIndex: map['check_in_mood_index'] as int?,
      checkInMoodLabel: map['check_in_mood_label'] as String?,
      journalCount: map['journal_count'] as int? ?? 0,
      journalSnippets: map['journal_snippets'] as String?,
      activitiesCount: map['activities_count'] as int? ?? 0,
      activitiesList: parseList(map['activities_list']),
      severityLabel: map['severity_label'] as String?,
      severityScore: (map['severity_score'] as num?)?.toDouble(),
      aiInsight: map['ai_insight'] as String?,
      updatedAt: map['updated_at'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['updated_at'] as int)
          : DateTime.now(),
      isAnalyzed: (map['is_analyzed'] as int? ?? 0) == 1,
    );
  }
}
