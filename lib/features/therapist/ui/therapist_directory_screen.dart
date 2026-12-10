import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/remote/api_client.dart';
import '../model/therapist.dart';
import '../repository/therapist_repository.dart';
import 'my_sessions_screen.dart';

class TherapistDirectoryScreen extends ConsumerWidget {
  const TherapistDirectoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final therapists = ref.watch(therapistDirectoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('therapistsTitle')),
        actions: [
          IconButton(
            tooltip: context.tr('mySessions'),
            icon: const Icon(Icons.event_note_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const MySessionsScreen()),
            ),
          ),
        ],
      ),
      body: therapists.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _LoadError(
          error: error,
          onRetry: () => ref.invalidate(therapistDirectoryProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return Center(child: Text(context.tr('noTherapists')));
          }
          return RefreshIndicator(
            onRefresh: () => ref
                .refresh(therapistDirectoryProvider.future)
                .then<void>((_) {}),
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) => _TherapistCard(
                therapist: items[index],
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        TherapistDetailsScreen(therapist: items[index]),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class TherapistDetailsScreen extends ConsumerStatefulWidget {
  const TherapistDetailsScreen({required this.therapist, super.key});

  final TherapistDirectoryItem therapist;

  @override
  ConsumerState<TherapistDetailsScreen> createState() =>
      _TherapistDetailsScreenState();
}

class _TherapistDetailsScreenState
    extends ConsumerState<TherapistDetailsScreen> {
  String? _selectedSlotId;
  String _sessionFormat = 'online';
  bool _consentToShareData = false;
  bool _isBooking = false;

  List<String> _formatsFor(TherapistAvailabilitySlot slot) {
    if (slot.sessionFormat == 'both') return const ['online', 'in-person'];
    if (slot.sessionFormat == 'in-person' ||
        slot.sessionFormat == 'in_person') {
      return const ['in-person'];
    }
    return const ['online'];
  }

  Future<void> _book(TherapistAvailabilitySlot slot) async {
    setState(() => _isBooking = true);
    try {
      await ref
          .read(therapistRepositoryProvider)
          .bookAppointment(
            slotId: slot.id,
            sessionFormat: _sessionFormat,
            consentToShareData: _consentToShareData,
          );
      if (!mounted) return;
      setState(() {
        _selectedSlotId = null;
        _isBooking = false;
      });
      ref.invalidate(
        therapistAvailabilityProvider(widget.therapist.therapistId),
      );
      ref.invalidate(seekerAppointmentsProvider);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.tr('bookingSuccess'))));
    } catch (error) {
      if (!mounted) return;
      setState(() => _isBooking = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${context.tr('bookingFailed')}: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final therapist = widget.therapist;
    final availability = ref.watch(
      therapistAvailabilityProvider(therapist.therapistId),
    );
    final availableSlots = availability.asData?.value;
    final selectedSlots = availableSlots == null
        ? const <TherapistAvailabilitySlot>[]
        : availableSlots
              .where((slot) => slot.id == _selectedSlotId)
              .toList();
    final selectedSlot = selectedSlots.isEmpty ? null : selectedSlots.first;
    final formats = selectedSlot == null
        ? const <String>[]
        : _formatsFor(selectedSlot);
    final canBook =
        selectedSlot != null &&
        formats.contains(_sessionFormat) &&
        FirebaseAuth.instance.currentUser != null &&
        !_isBooking;

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('therapistDetails'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          Center(child: _TherapistAvatar(therapist: therapist, size: 96)),
          const SizedBox(height: 12),
          Text(
            therapist.displayName,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              context.tr(
                'yearsExperience',
                args: [therapist.yearsOfExperience.toString()],
              ),
            ),
          ),
          if (therapist.specialties.isNotEmpty) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: therapist.specialties
                  .map((specialty) => Chip(label: Text(specialty)))
                  .toList(),
            ),
          ],
          const SizedBox(height: 16),
          Text(therapist.bio),
          if (therapist.languages.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              '${context.tr('languages')}: ${therapist.languages.join(', ')}',
            ),
          ],
          const SizedBox(height: 12),
          Text(
            '${context.tr('sessionFee')}: PKR ${NumberFormat.decimalPattern().format(therapist.sessionFeePkr)}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 24),
          Text(
            context.tr('availableSlots'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          availability.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => _LoadError(
              error: error,
              onRetry: () => ref.invalidate(
                therapistAvailabilityProvider(therapist.therapistId),
              ),
            ),
            data: (slots) {
              if (slots.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text(context.tr('noAvailableSlots')),
                );
              }
              return Column(
                children: slots
                    .map(
                      (slot) => _SlotCard(
                        slot: slot,
                        selected: slot.id == _selectedSlotId,
                        onTap: () {
                          setState(() {
                            _selectedSlotId = slot.id;
                            _sessionFormat = _formatsFor(slot).first;
                          });
                        },
                      ),
                    )
                    .toList(),
              );
            },
          ),
          if (selectedSlot != null) ...[
            const SizedBox(height: 12),
            Text(
              context.tr('sessionFormat'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Wrap(
              spacing: 8,
              children: formats
                  .map(
                    (format) => ChoiceChip(
                      label: Text(context.tr(format)),
                      selected: _sessionFormat == format,
                      onSelected: (_) =>
                          setState(() => _sessionFormat = format),
                    ),
                  )
                  .toList(),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _consentToShareData,
              onChanged: (value) =>
                  setState(() => _consentToShareData = value ?? false),
              title: Text(context.tr('consentToShareData')),
            ),
            if (FirebaseAuth.instance.currentUser == null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  context.tr('signInToBook'),
                  textAlign: TextAlign.center,
                ),
              ),
            FilledButton(
              onPressed: canBook ? () => _book(selectedSlot) : null,
              child: _isBooking
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(context.tr('bookSession')),
            ),
          ] else if (FirebaseAuth.instance.currentUser == null) ...[
            const SizedBox(height: 8),
            Text(context.tr('signInToBook'), textAlign: TextAlign.center),
          ],
        ],
      ),
    );
  }
}

class _TherapistCard extends StatelessWidget {
  const _TherapistCard({required this.therapist, required this.onTap});

  final TherapistDirectoryItem therapist;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _TherapistAvatar(therapist: therapist, size: 64),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      therapist.displayName,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context.tr(
                        'yearsExperience',
                        args: [therapist.yearsOfExperience.toString()],
                      ),
                    ),
                    if (therapist.specialties.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(therapist.specialties.join(' · ')),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      'PKR ${NumberFormat.decimalPattern().format(therapist.sessionFeePkr)}',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

class _SlotCard extends StatelessWidget {
  const _SlotCard({
    required this.slot,
    required this.selected,
    required this.onTap,
  });

  final TherapistAvailabilitySlot slot;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final date = DateFormat('EEE, d MMM').format(DateTime.parse(slot.date));
    final start = DateFormat.jm().format(
      DateFormat('HH:mm').parse(slot.startTime),
    );
    final end = DateFormat.jm().format(DateFormat('HH:mm').parse(slot.endTime));
    return Card(
      color: selected ? Theme.of(context).colorScheme.secondaryContainer : null,
      child: ListTile(
        onTap: onTap,
        leading: Icon(
          selected ? Icons.radio_button_checked : Icons.radio_button_off,
        ),
        title: Text(date),
        subtitle: Text('$start – $end'),
        trailing: Text(
          'PKR ${NumberFormat.decimalPattern().format(slot.sessionFeePkr)}',
        ),
      ),
    );
  }
}

class _TherapistAvatar extends StatelessWidget {
  const _TherapistAvatar({required this.therapist, required this.size});

  final TherapistDirectoryItem therapist;
  final double size;

  @override
  Widget build(BuildContext context) {
    final avatar = therapist.avatarUrl?.trim();
    final avatarUri = avatar == null || avatar.isEmpty
        ? null
        : ApiClient.resolveUri(avatar);
    final initials = therapist.displayName.trim().isEmpty
        ? '?'
        : therapist.displayName.trim()[0].toUpperCase();
    return CircleAvatar(
      radius: size / 2,
      backgroundImage: avatarUri == null
          ? null
          : NetworkImage(avatarUri.toString()),
      onBackgroundImageError: avatarUri == null ? null : (_, _) {},
      child: avatarUri == null ? Text(initials) : null,
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${context.tr('unexpectedErrorOccurred')}: $error'),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: onRetry,
              child: Text(context.tr('retry')),
            ),
          ],
        ),
      ),
    );
  }
}
