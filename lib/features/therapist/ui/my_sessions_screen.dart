import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../repository/therapist_repository.dart';

class MySessionsScreen extends ConsumerWidget {
  const MySessionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(seekerAppointmentsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('mySessions'))),
      body: FirebaseAuth.instance.currentUser == null
          ? Center(child: Text(context.tr('signInToBook')))
          : sessions.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(context.tr('sessionsLoadFailed')),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () =>
                            ref.invalidate(seekerAppointmentsProvider),
                        child: Text(context.tr('retry')),
                      ),
                    ],
                  ),
                ),
              ),
              data: (items) {
                if (items.isEmpty) {
                  return Center(child: Text(context.tr('noSessions')));
                }
                return RefreshIndicator(
                  onRefresh: () => ref
                      .refresh(seekerAppointmentsProvider.future)
                      .then<void>((_) {}),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final session = items[index];
                      final when = DateFormat.yMMMd().add_jm().format(
                        session.scheduledAtPakistan,
                      );
                      final isInPerson =
                          session.sessionFormat == 'in-person' ||
                          session.sessionFormat == 'in_person';
                      final formatLabel = context.tr(
                        isInPerson ? 'in_person' : 'online',
                      );
                      final statusLabel = switch (session.status) {
                        'confirmed' => context.tr('sessionConfirmed'),
                        'cancelled' => context.tr('sessionCancelled'),
                        'completed' => context.tr('sessionCompleted'),
                        _ => session.status,
                      };
                      return Card(
                        child: ListTile(
                          leading: const CircleAvatar(
                            child: Icon(Icons.event_available_outlined),
                          ),
                          title: Text(session.therapistName),
                          subtitle: Text(
                            '$when PKT · ${session.durationMinutes} min · $formatLabel',
                          ),
                          trailing: Chip(label: Text(statusLabel)),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
    );
  }
}
