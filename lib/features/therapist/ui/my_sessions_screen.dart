import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/therapist.dart';
import '../repository/therapist_repository.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import 'video_call_screen.dart';

class MySessionsScreen extends ConsumerWidget {
  const MySessionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(seekerAppointmentsProvider);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('mySessions')),
        actions: [
          IconButton(
            tooltip: context.tr('retry'),
            onPressed: () => ref.invalidate(seekerAppointmentsProvider),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: FirebaseAuth.instance.currentUser == null
          ? Center(
              child: _SessionsMessage(
                icon: Icons.lock_outline_rounded,
                title: context.tr('signInToBook'),
              ),
            )
          : sessions.when(
              loading: () => ListView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
                children: [
                  _SessionsHero(count: null),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 34),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: const Column(
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 14),
                        Text('Loading your sessions…'),
                      ],
                    ),
                  ),
                ],
              ),
              error: (error, _) => ListView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
                children: [
                  _SessionsHero(count: null),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppColors.mono20),
                    ),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.cloud_off_outlined,
                          size: 40,
                          color: AppTheme.primaryColor,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          context.tr('sessionsLoadFailed'),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 14),
                        OutlinedButton.icon(
                          onPressed: () =>
                              ref.invalidate(seekerAppointmentsProvider),
                          icon: const Icon(Icons.refresh_rounded),
                          label: Text(context.tr('retry')),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              data: (items) => RefreshIndicator(
                onRefresh: () => ref
                    .refresh(seekerAppointmentsProvider.future)
                    .then<void>((_) {}),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
                  children: [
                    _SessionsHero(count: items.length),
                    const SizedBox(height: 20),
                    if (items.isEmpty)
                      _SessionsMessage(
                        icon: Icons.event_available_outlined,
                        title: context.tr('noSessions'),
                        subtitle: context.tr('sessionsEmptyHint'),
                      )
                    else
                      ...items.map(
                        (session) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _SessionCard(session: session),
                        ),
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _SessionsHero extends StatelessWidget {
  const _SessionsHero({required this.count});
  final int? count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppTheme.primaryColor, Color(0xFF5D43C6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('sessionsSubtitle'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.9),
                    height: 1.4,
                  ),
                ),
                if (count != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    context.tr('sessionCount', args: [count.toString()]),
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(19),
            ),
            child: const Icon(
              Icons.calendar_month_rounded,
              color: Colors.white,
              size: 29,
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.session});
  final SeekerAppointment session;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = session.scheduledAtPakistan;
    final inPerson =
        session.sessionFormat == 'in-person' ||
        session.sessionFormat == 'in_person';
    final status = switch (session.status) {
      'confirmed' => context.tr('sessionConfirmed'),
      'cancelled' => context.tr('sessionCancelled'),
      'completed' => context.tr('sessionCompleted'),
      _ => session.status,
    };
    final statusColor = switch (session.status) {
      'confirmed' => const Color(0xFF148A63),
      'completed' => AppTheme.primaryColor,
      _ => AppColors.mono80,
    };

    return Card(
      margin: EdgeInsets.zero,
      elevation: 1.5,
      shadowColor: AppTheme.primaryColor.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: AppColors.mono20.withValues(alpha: 0.8)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 62,
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: Column(
                    children: [
                      Text(
                        DateFormat('MMM').format(date).toUpperCase(),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppTheme.primaryColor,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        DateFormat('d').format(date),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: AppTheme.primaryColor,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        session.therapistName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        DateFormat('EEEE, MMM d').format(date),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.mono80,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${DateFormat.jm().format(date)} PKT · ${session.durationMinutes} min',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.mono80,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    status,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: statusColor,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _SessionTag(
                  icon: inPerson
                      ? Icons.location_on_outlined
                      : Icons.videocam_outlined,
                  label: context.tr(inPerson ? 'in_person' : 'online'),
                ),
                if (session.transcriptStatus == 'processing')
                  _SessionTag(
                    icon: Icons.auto_awesome_outlined,
                    label: context.tr('notesPreparing'),
                  ),
                if (session.transcriptStatus == 'ready')
                  _SessionTag(
                    icon: Icons.notes_outlined,
                    label: context.tr('notesReady'),
                  ),
              ],
            ),
            const SizedBox(height: 15),
            Row(
              children: [
                if (!inPerson && session.status == 'confirmed')
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => VideoCallScreen(appointment: session),
                        ),
                      ),
                      icon: const Icon(Icons.video_call_outlined),
                      label: Text(context.tr('joinVideoCall')),
                    ),
                  ),
                if (!inPerson && session.status == 'confirmed')
                  const SizedBox(width: 9),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      useSafeArea: true,
                      backgroundColor: theme.colorScheme.surface,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(28),
                        ),
                      ),
                      builder: (_) => _SharedNotesSheet(appointment: session),
                    ),
                    icon: const Icon(Icons.sticky_note_2_outlined),
                    label: Text(context.tr('therapistNotes')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SessionTag extends StatelessWidget {
  const _SessionTag({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(
          context,
        ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.mono80),
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: AppColors.mono80),
          ),
        ],
      ),
    );
  }
}

class _SessionsMessage extends StatelessWidget {
  const _SessionsMessage({
    required this.icon,
    required this.title,
    this.subtitle,
  });
  final IconData icon;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.mono20),
      ),
      child: Column(
        children: [
          Icon(icon, size: 46, color: AppTheme.primaryColor),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 7),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.mono80,
                height: 1.45,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SharedNotesSheet extends ConsumerStatefulWidget {
  const _SharedNotesSheet({required this.appointment});
  final SeekerAppointment appointment;

  @override
  ConsumerState<_SharedNotesSheet> createState() => _SharedNotesSheetState();
}

class _SharedNotesSheetState extends ConsumerState<_SharedNotesSheet> {
  late final Future<List<SeekerSharedSessionNote>> _notes;

  @override
  void initState() {
    super.initState();
    _notes = ref
        .read(therapistRepositoryProvider)
        .getSharedSessionNotes(widget.appointment.id);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.78,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Theme.of(context).dividerColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                context.tr('therapistNotes'),
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: FutureBuilder<List<SeekerSharedSessionNote>>(
                  future: _notes,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return const Center(
                        child: Text('Could not load session notes.'),
                      );
                    }
                    final notes = snapshot.data ?? const [];
                    if (notes.isEmpty) {
                      return const Center(
                        child: Text(
                          'Your therapist has not shared notes for this session yet.',
                        ),
                      );
                    }
                    return ListView.separated(
                      itemCount: notes.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final note = notes[index];
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  note.therapistName,
                                  style: Theme.of(context).textTheme.labelLarge,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  DateFormat.yMMMd().add_jm().format(
                                    note.createdAt.toLocal(),
                                  ),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                const SizedBox(height: 12),
                                SelectableText(note.content),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
