import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../common/remote/api_client.dart';
import '../../common/remote/firebase_provider.dart';
import '../model/therapist.dart';

final therapistRepositoryProvider = Provider<TherapistRepository>((ref) {
  return TherapistRepository(
    firestore: ref.watch(firebaseFirestoreProvider),
    apiClientFactory: ApiClient.new,
  );
});

final therapistDirectoryProvider = StreamProvider<List<TherapistDirectoryItem>>(
  (ref) => ref.watch(therapistRepositoryProvider).watchDirectory(),
);

final seekerAppointmentsProvider = FutureProvider<List<SeekerAppointment>>((
  ref,
) {
  // Bound the complete load, including Firebase ID token retrieval. Dio's
  // request timeout does not cover time spent waiting for getIdToken().
  return ref
      .watch(therapistRepositoryProvider)
      .getMyAppointments()
      .timeout(const Duration(seconds: 40));
});

final therapistAvailabilityProvider =
    StreamProvider.family<List<TherapistAvailabilitySlot>, String>((ref, id) {
      final today = DateTime.now().toUtc().add(const Duration(hours: 5));
      final lastDay = today.add(const Duration(days: 30));
      final dateFormat = DateFormat('yyyy-MM-dd');
      return ref
          .watch(therapistRepositoryProvider)
          .watchAvailability(
            id,
            from: dateFormat.format(today),
            to: dateFormat.format(lastDay),
          );
    });

class TherapistRepository {
  const TherapistRepository({
    required this.firestore,
    required this.apiClientFactory,
  });

  final FirebaseFirestore firestore;
  final ApiClient Function() apiClientFactory;

  /// Public directory data is read directly from Firestore so browsing
  /// therapists does not require the web portal API to be running.
  Stream<List<TherapistDirectoryItem>> watchDirectory() {
    return firestore.collection('publicTherapistProfiles').snapshots().map((
      snapshot,
    ) {
      final therapists = snapshot.docs.map((document) {
        final data = document.data();
        data['therapistId'] = data['therapistId'] ?? document.id;
        return TherapistDirectoryItem.fromJson(data);
      }).toList();
      therapists.sort(
        (a, b) =>
            a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()),
      );
      return therapists;
    });
  }

  /// Only available slots are queried from Firestore. Their public session
  /// format and fee come from the matching public therapist profile.
  Stream<List<TherapistAvailabilitySlot>> watchAvailability(
    String therapistId, {
    required String from,
    required String to,
  }) {
    final profileStream = firestore
        .collection('publicTherapistProfiles')
        .doc(therapistId)
        .snapshots();

    return profileStream.asyncExpand((profileSnapshot) {
      if (!profileSnapshot.exists) {
        return Stream.value(const <TherapistAvailabilitySlot>[]);
      }

      final profileData = profileSnapshot.data()!;
      profileData['therapistId'] = profileData['therapistId'] ?? therapistId;
      final therapist = TherapistDirectoryItem.fromJson(profileData);

      return firestore
          .collection('scheduleSlots')
          .where('therapistId', isEqualTo: therapistId)
          .where('status', isEqualTo: 'available')
          .snapshots()
          .map((snapshot) {
            final slots = snapshot.docs
                .map((document) {
                  final data = document.data();
                  final date = data['date'];
                  if (date is! String ||
                      date.compareTo(from) < 0 ||
                      date.compareTo(to) > 0) {
                    return null;
                  }
                  return TherapistAvailabilitySlot(
                    id: document.id,
                    date: date,
                    startTime: data['startTime'] as String,
                    endTime: data['endTime'] as String,
                    sessionFormat: therapist.sessionFormat,
                    sessionFeePkr: therapist.sessionFeePkr,
                  );
                })
                .whereType<TherapistAvailabilitySlot>()
                .toList();
            slots.sort(
              (a, b) => '${a.date}T${a.startTime}'.compareTo(
                '${b.date}T${b.startTime}',
              ),
            );
            return slots;
          });
    });
  }

  Future<String> bookAppointment({
    required String slotId,
    required String sessionFormat,
    required bool consentToShareData,
  }) async {
    final response = await apiClientFactory().post<Map<String, dynamic>>(
      '/seeker/appointments',
      data: {
        'slotId': slotId,
        'sessionFormat': sessionFormat == 'in_person'
            ? 'in-person'
            : sessionFormat,
        'consentToShareData': consentToShareData,
      },
      options: await _seekerAuthOptions(),
    );
    final data = Map<String, dynamic>.from(response);
    final appointment = Map<String, dynamic>.from(data['appointment'] as Map);
    final appointmentId = appointment['id'];
    if (appointmentId is! String || appointmentId.isEmpty) {
      throw const FormatException(
        'Booking response did not include an appointment ID.',
      );
    }
    return appointmentId;
  }

  Future<List<SeekerAppointment>> getMyAppointments() async {
    final response = await apiClientFactory().get<Map<String, dynamic>>(
      '/seeker/appointments',
      options: await _seekerAuthOptions(),
    );
    final data = Map<String, dynamic>.from(response);
    final appointments = data['appointments'] as List? ?? const [];
    return appointments
        .map(
          (item) => SeekerAppointment.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
  }

  Future<bool> setTranscriptionConsent(String appointmentId, bool accepted) async {
    final response = await apiClientFactory().post<Map<String, dynamic>>(
      '/seeker/appointments/$appointmentId/transcription-consent',
      data: {'accepted': accepted},
      options: await _seekerAuthOptions(),
    );
    return response['bothConsented'] as bool? ?? false;
  }

  Future<MeetingJoinInfo> createMeetingToken(String appointmentId) async {
    final response = await apiClientFactory().post<Map<String, dynamic>>(
      '/seeker/appointments/$appointmentId/meeting-token',
      options: await _seekerAuthOptions(),
    );
    return MeetingJoinInfo.fromJson(Map<String, dynamic>.from(response));
  }

  Future<List<SeekerSharedSessionNote>> getSharedSessionNotes(String appointmentId) async {
    final response = await apiClientFactory().get<Map<String, dynamic>>(
      '/seeker/shared-notes?appointmentId=$appointmentId',
      options: await _seekerAuthOptions(),
    );
    final notes = response['notes'] as List? ?? const [];
    return notes.map((item) => SeekerSharedSessionNote.fromJson(
      Map<String, dynamic>.from(item as Map),
    )).toList();
  }

  Future<Options> _seekerAuthOptions() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('Sign in to view or book sessions.');
    }
    final idToken = await user.getIdToken();
    if (idToken == null || idToken.isEmpty) {
      throw StateError('Could not get an access token. Please sign in again.');
    }
    return Options(headers: {'Authorization': 'Bearer $idToken'});
  }
}
