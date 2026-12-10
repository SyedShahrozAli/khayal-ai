import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../common/remote/api_client.dart';
import '../model/therapist.dart';

final therapistRepositoryProvider = Provider<TherapistRepository>((ref) {
  return TherapistRepository(ref.watch(apiClientProvider));
});

final therapistDirectoryProvider = FutureProvider<List<TherapistDirectoryItem>>(
  (ref) {
    return ref.watch(therapistRepositoryProvider).getDirectory();
  },
);

final seekerAppointmentsProvider =
    FutureProvider<List<SeekerAppointment>>((ref) {
      return ref.watch(therapistRepositoryProvider).getMyAppointments();
    });

final therapistAvailabilityProvider =
    FutureProvider.family<List<TherapistAvailabilitySlot>, String>((ref, id) {
      final today = DateTime.now().toUtc().add(const Duration(hours: 5));
      final lastDay = today.add(const Duration(days: 30));
      final dateFormat = DateFormat('yyyy-MM-dd');
      return ref
          .watch(therapistRepositoryProvider)
          .getAvailability(
            id,
            from: dateFormat.format(today),
            to: dateFormat.format(lastDay),
          );
    });

class TherapistRepository {
  const TherapistRepository(this._apiClient);

  final ApiClient _apiClient;

  Future<List<TherapistDirectoryItem>> getDirectory() async {
    final response = await _apiClient.get<Map<String, dynamic>>(
      '/therapist/directory',
    );
    final data = Map<String, dynamic>.from(response);
    final therapists = data['therapists'] as List;
    return therapists
        .map(
          (item) => TherapistDirectoryItem.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
  }

  Future<List<TherapistAvailabilitySlot>> getAvailability(
    String therapistId, {
    required String from,
    required String to,
  }) async {
    final response = await _apiClient.get<Map<String, dynamic>>(
      '/therapist/directory/${Uri.encodeComponent(therapistId)}/availability',
      queryParameters: {'from': from, 'to': to},
    );
    final data = Map<String, dynamic>.from(response);
    final slots = data['slots'] as List;
    return slots
        .map(
          (item) => TherapistAvailabilitySlot.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
  }

  Future<String> bookAppointment({
    required String slotId,
    required String sessionFormat,
    required bool consentToShareData,
  }) async {
    final response = await _apiClient.post<Map<String, dynamic>>(
      '/seeker/appointments',
      data: {
        'slotId': slotId,
        'sessionFormat':
            sessionFormat == 'in_person' ? 'in-person' : sessionFormat,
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
    final response = await _apiClient.get<Map<String, dynamic>>(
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
