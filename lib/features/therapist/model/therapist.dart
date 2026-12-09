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
