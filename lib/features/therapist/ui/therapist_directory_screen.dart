import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/therapist.dart';
import '../repository/therapist_repository.dart';
import 'my_sessions_screen.dart';

class TherapistDirectoryScreen extends ConsumerStatefulWidget {
  const TherapistDirectoryScreen({super.key});

  @override
  ConsumerState<TherapistDirectoryScreen> createState() =>
      _TherapistDirectoryScreenState();
}

class _TherapistDirectoryScreenState
    extends ConsumerState<TherapistDirectoryScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final therapists = ref.watch(therapistDirectoryProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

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
          final query = _query.trim().toLowerCase();
          final visibleItems = items.where((therapist) {
            if (query.isEmpty) return true;
            return therapist.displayName.toLowerCase().contains(query) ||
                therapist.specialties.any(
                  (item) => item.toLowerCase().contains(query),
                ) ||
                therapist.languages.any(
                  (item) => item.toLowerCase().contains(query),
                );
          }).toList();

          return RefreshIndicator(
            onRefresh: () => ref
                .refresh(therapistDirectoryProvider.future)
                .then<void>((_) {}),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 30),
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFF9B828), Color(0xFFF5A310)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: const Color(0xFFDF9100)),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFF5A310).withValues(alpha: 0.22),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFF221400,
                          ).withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.spa_outlined,
                          color: Color(0xFF221400),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        context.tr('therapistDirectoryIntro'),
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: const Color(0xFF221400),
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        context.tr('therapistDirectorySupport'),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: const Color(0xFF4E3003),
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                TextField(
                  onChanged: (value) => setState(() => _query = value),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: context.tr('searchTherapists'),
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: theme.colorScheme.surface,
                    contentPadding: const EdgeInsets.symmetric(vertical: 16),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide(
                        color: theme.colorScheme.outlineVariant,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide(
                        color: theme.colorScheme.outlineVariant,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.tr('availableTherapists'),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF493617)
                            : const Color(0xFFFFF0CE),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${visibleItems.length}',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: isDark
                              ? const Color(0xFFFFD166)
                              : const Color(0xFF865400),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (visibleItems.isEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 36,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: theme.colorScheme.outlineVariant,
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          items.isEmpty
                              ? Icons.support_agent_outlined
                              : Icons.search_off_rounded,
                          size: 42,
                          color: isDark
                              ? const Color(0xFFFFD166)
                              : const Color(0xFF865400),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          items.isEmpty
                              ? context.tr('noTherapists')
                              : context.tr('noTherapistMatches'),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  ...visibleItems.map(
                    (therapist) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _TherapistCard(
                        therapist: therapist,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                TherapistDetailsScreen(therapist: therapist),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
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
        : availableSlots.where((slot) => slot.id == _selectedSlotId).toList();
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
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(color: Colors.black),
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
    final theme = Theme.of(context);
    const accent = Color(0xFF865400);
    const accentSurface = Color(0xFFFFF0CE);
    const cardSurface = Color(0xFFFFF8E8);
    const cardText = Color(0xFF302B34);
    const cardSecondaryText = Color(0xFF665F57);
    const cardBorder = Color(0xFFE8DCC6);
    final isOnline =
        therapist.sessionFormat == 'online' ||
        therapist.sessionFormat == 'both';
    return Card(
      color: cardSurface,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      elevation: 2,
      shadowColor: const Color(0xFFF5A310).withValues(alpha: 0.12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(26),
        side: const BorderSide(color: cardBorder),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(26),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: accent.withValues(alpha: 0.55),
                        width: 2.5,
                      ),
                    ),
                    child: _TherapistAvatar(therapist: therapist, size: 62),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          therapist.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: cardText,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          context.tr(
                            'yearsExperience',
                            args: [therapist.yearsOfExperience.toString()],
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cardSecondaryText,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _ProfileTag(
                              icon: isOnline
                                  ? Icons.videocam_outlined
                                  : Icons.location_on_outlined,
                              label: context.tr(
                                isOnline ? 'online' : 'in_person',
                              ),
                            ),
                            if (therapist.languages.isNotEmpty)
                              _ProfileTag(
                                icon: Icons.translate_rounded,
                                label: therapist.languages.join(' · '),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 16,
                    color: accent,
                  ),
                ],
              ),
              if (therapist.specialties.isNotEmpty) ...[
                const SizedBox(height: 14),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: therapist.specialties
                      .take(3)
                      .map(
                        (specialty) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: accentSurface,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            specialty,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
              const SizedBox(height: 14),
              const Divider(height: 1, color: cardBorder),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: accentSurface,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.payments_outlined, size: 17, color: accent),
                        const SizedBox(width: 6),
                        Text(
                          'PKR ${NumberFormat.decimalPattern().format(therapist.sessionFeePkr)}',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: accent,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          context.tr('viewTherapistProfile'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: accent,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 17,
                        color: accent,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileTag extends StatelessWidget {
  const _ProfileTag({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFF2EAD8),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: const Color(0xFF665F57)),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: const Color(0xFF665F57)),
            ),
          ),
        ],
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
    final parsedAvatar = avatar == null || avatar.isEmpty
        ? null
        : Uri.tryParse(avatar);
    final avatarUri =
        parsedAvatar != null &&
            parsedAvatar.hasAuthority &&
            (parsedAvatar.scheme == 'https' || parsedAvatar.scheme == 'http')
        ? parsedAvatar
        : null;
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
