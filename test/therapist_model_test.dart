import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_mvvm_riverpod/features/therapist/model/therapist.dart';

void main() {
  test('parses a therapist directory response item', () {
    final therapist = TherapistDirectoryItem.fromJson({
      'therapistId': 'therapist-123',
      'displayName': 'Dr. Example',
      'avatarUrl': '/api/therapist/avatar/therapist-123',
      'specialties': ['CBT'],
      'yearsOfExperience': 7,
      'bio': 'A professional profile.',
      'sessionFormat': 'both',
      'languages': ['en', 'ur'],
      'sessionFeePkr': 3500,
    });

    expect(therapist.therapistId, 'therapist-123');
    expect(therapist.specialties, ['CBT']);
    expect(therapist.sessionFeePkr, 3500);
    expect(therapist.avatarUrl, '/api/therapist/avatar/therapist-123');
  });

  test('parses therapist-local availability slot fields', () {
    final slot = TherapistAvailabilitySlot.fromJson({
      'id': 'slot-123',
      'date': '2026-12-20',
      'startTime': '10:00',
      'endTime': '10:50',
      'sessionFormat': 'both',
      'sessionFeePkr': 3500,
    });

    expect(slot.date, '2026-12-20');
    expect(slot.startTime, '10:00');
    expect(slot.endTime, '10:50');
    expect(slot.sessionFormat, 'both');
  });
}
