class TherapistDirectoryItem {
  const TherapistDirectoryItem({
    required this.therapistId,
    required this.displayName,
    required this.specialties,
    required this.yearsOfExperience,
    required this.bio,
    required this.sessionFormat,
    required this.languages,
    required this.sessionFeePkr,
    this.avatarUrl,
  });

  final String therapistId;
  final String displayName;
  final String? avatarUrl;
  final List<String> specialties;
  final int yearsOfExperience;
  final String bio;
  final String sessionFormat;
  final List<String> languages;
  final int sessionFeePkr;

  factory TherapistDirectoryItem.fromJson(Map<String, dynamic> json) {
    return TherapistDirectoryItem(
      therapistId: json['therapistId'] as String,
      displayName: json['displayName'] as String,
      avatarUrl: json['avatarUrl'] as String?,
      specialties: List<String>.from(json['specialties'] as List),
      yearsOfExperience: (json['yearsOfExperience'] as num).toInt(),
      bio: json['bio'] as String,
      sessionFormat: json['sessionFormat'] as String,
      languages: List<String>.from(json['languages'] as List),
      sessionFeePkr: (json['sessionFeePkr'] as num).toInt(),
    );
  }
}

class TherapistAvailabilitySlot {
  const TherapistAvailabilitySlot({
    required this.id,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.sessionFormat,
    required this.sessionFeePkr,
  });

  final String id;
  final String date;
  final String startTime;
  final String endTime;
  final String sessionFormat;
  final int sessionFeePkr;

  factory TherapistAvailabilitySlot.fromJson(Map<String, dynamic> json) {
    return TherapistAvailabilitySlot(
      id: json['id'] as String,
      date: json['date'] as String,
      startTime: json['startTime'] as String,
      endTime: json['endTime'] as String,
      sessionFormat: json['sessionFormat'] as String,
      sessionFeePkr: (json['sessionFeePkr'] as num).toInt(),
    );
  }
}

class SeekerAppointment {
  const SeekerAppointment({
    required this.id,
    required this.therapistId,
    required this.therapistName,
    required this.scheduledAt,
    required this.durationMinutes,
    required this.sessionFormat,
    required this.status,
    required this.createdAt,
    this.therapistAvatarUrl,
    this.consentToShareData = false,
    this.transcriptionConsentedByCurrentUser = false,
    this.transcriptionConsentedByBoth = false,
    this.transcriptStatus = 'not_started',
  });

  final String id;
  final String therapistId;
  final String therapistName;
  final String? therapistAvatarUrl;
  final DateTime scheduledAt;
  final int durationMinutes;
  final String sessionFormat;
  final String status;
  final bool consentToShareData;
  final bool transcriptionConsentedByCurrentUser;
  final bool transcriptionConsentedByBoth;
  final String transcriptStatus;
  final DateTime createdAt;

  /// The portals schedule sessions in Pakistan Standard Time (UTC+05:00).
  DateTime get scheduledAtPakistan =>
      scheduledAt.toUtc().add(const Duration(hours: 5));

  factory SeekerAppointment.fromJson(Map<String, dynamic> json) {
    return SeekerAppointment(
      id: json['id'] as String,
      therapistId: json['therapistId'] as String,
      therapistName: json['therapistName'] as String? ?? 'Therapist',
      therapistAvatarUrl: json['therapistAvatarUrl'] as String?,
      scheduledAt: DateTime.parse(json['scheduledAt'] as String),
      durationMinutes: (json['durationMinutes'] as num).toInt(),
      sessionFormat: json['sessionFormat'] as String,
      status: json['status'] as String,
      consentToShareData: json['consentToShareData'] as bool? ?? false,
      transcriptionConsentedByCurrentUser: json['transcriptionConsentedByCurrentUser'] as bool? ?? false,
      transcriptionConsentedByBoth: json['transcriptionConsentedByBoth'] as bool? ?? false,
      transcriptStatus: json['transcriptStatus'] as String? ?? 'not_started',
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}

class MeetingJoinInfo {
  const MeetingJoinInfo({required this.roomUrl, required this.token, required this.transcription});
  final String roomUrl;
  final String token;
  final String transcription;

  factory MeetingJoinInfo.fromJson(Map<String, dynamic> json) => MeetingJoinInfo(
    roomUrl: json['roomUrl'] as String,
    token: json['token'] as String,
    transcription: json['transcription'] as String? ?? 'awaiting_both_participants',
  );
}

class SeekerSharedSessionNote {
  const SeekerSharedSessionNote({
    required this.id,
    required this.therapistName,
    required this.content,
    required this.createdAt,
  });
  final String id;
  final String therapistName;
  final String content;
  final DateTime createdAt;

  factory SeekerSharedSessionNote.fromJson(Map<String, dynamic> json) => SeekerSharedSessionNote(
    id: json['id'] as String,
    therapistName: json['therapistName'] as String? ?? 'Therapist',
    content: json['content'] as String? ?? '',
    createdAt: DateTime.parse(json['createdAt'] as String),
  );
}
