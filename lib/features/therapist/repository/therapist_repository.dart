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

final therapistAvailabilityProvider =
    FutureProvider.family<List<TherapistAvailabilitySlot>, String>((ref, id) {
      final today = DateTime.now();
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
    required String therapistId,
    required String slotId,
    required String sessionFormat,
    required bool consentToShareData,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('Sign in before booking a session.');
    }
    final accessToken = await user.getIdToken();
    if (accessToken == null || accessToken.isEmpty) {
      throw StateError('Could not get an access token. Please sign in again.');
    }

    final response = await _apiClient.post<Map<String, dynamic>>(
      '/seeker/appointments',
      data: {
        'therapistId': therapistId,
        'slotId': slotId,
        'sessionFormat': sessionFormat,
        'consentToShareData': consentToShareData,
      },
      options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
    );
    final data = Map<String, dynamic>.from(response);
    final appointmentId = data['id'];
    if (appointmentId is! String || appointmentId.isEmpty) {
      throw const FormatException(
        'Booking response did not include an appointment ID.',
      );
    }
    return appointmentId;
  }
}
