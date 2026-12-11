import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../model/daily_wellbeing_checkin.dart';
import '../../repository/daily_wellbeing_checkin_repository.dart';

Future<bool?> showDailyWellbeingCheckIn(BuildContext context) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const DailyWellbeingCheckInSheet(),
  );
}

class DailyWellbeingCheckInSheet extends ConsumerStatefulWidget {
  const DailyWellbeingCheckInSheet({super.key});

  @override
  ConsumerState<DailyWellbeingCheckInSheet> createState() =>
      _DailyWellbeingCheckInSheetState();
}

class _DailyWellbeingCheckInSheetState
    extends ConsumerState<DailyWellbeingCheckInSheet> {
  static const _labels = ['Very low', 'Low', 'Moderate', 'High', 'Very high'];
  static const _moodLabels = ['Very sad', 'Sad', 'Okay', 'Happy', 'Excited'];
  static const _stressLabels = [
    'Very low',
    'Low',
    'Moderate',
    'High',
    'Very high',
  ];
  static const _sleepLabels = [
    'Very poor',
    'Poor',
    'Fair',
    'Good',
    'Very good',
  ];
  static const _functioningLabels = [
    'Very difficult',
    'Difficult',
    'Moderate',
    'Easy',
    'Very easy',
  ];
  final _values = <String, int>{
    'mood': 2,
    'stress': 2,
    'anxiety': 2,
    'sleepQuality': 2,
    'energy': 2,
    'dailyFunctioning': 2,
  };
  bool _shareWithAi = false;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final existing = await ref
          .read(dailyWellbeingCheckInRepositoryProvider)
          .getToday();
      if (!mounted) return;
      if (existing != null) {
        _values.addAll({
          'mood': existing.mood,
          'stress': existing.stress,
          'anxiety': existing.anxiety,
          'sleepQuality': existing.sleepQuality,
          'energy': existing.energy,
          'dailyFunctioning': existing.dailyFunctioning,
        });
        _shareWithAi = existing.shareWithAi;
      }
    } catch (_) {
      if (mounted) _error = 'Could not load today’s check-in.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() => _error = 'Sign in to save your check-in.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final repository = ref.read(dailyWellbeingCheckInRepositoryProvider);
      await repository.save(
        DailyWellbeingCheckIn(
          date: repository.dateKey(),
          userId: user.uid,
          mood: _values['mood']!,
          stress: _values['stress']!,
          anxiety: _values['anxiety']!,
          sleepQuality: _values['sleepQuality']!,
          energy: _values['energy']!,
          dailyFunctioning: _values['dailyFunctioning']!,
          shareWithAi: _shareWithAi,
          updatedAt: DateTime.now(),
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not save. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 4, 20, bottomInset + 20),
        child: _loading
            ? const SizedBox(
                height: 260,
                child: Center(child: CircularProgressIndicator()),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'How are you today?',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'A few quick ratings help you notice patterns over the week.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          _rating('Mood', 'mood', mood: true),
                          _rating('Stress', 'stress'),
                          _rating('Anxiety', 'anxiety'),
                          _rating('Sleep quality', 'sleepQuality'),
                          _rating('Energy', 'energy'),
                          _rating('Daily functioning', 'dailyFunctioning'),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'Use these check-ins to personalize AI replies',
                            ),
                            subtitle: const Text(
                              'Only check-ins you opt into are shared with Khayal-AI. Journals are never included.',
                            ),
                            value: _shareWithAi,
                            onChanged: (value) =>
                                setState(() => _shareWithAi = value),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _saving ? null : _save,
                      child: Text(_saving ? 'Saving…' : 'Save check-in'),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _rating(String title, String key, {bool mood = false}) {
    final value = _values[key]!;
    final labels = mood
        ? _moodLabels
        : key == 'stress' || key == 'anxiety'
        ? _stressLabels
        : key == 'sleepQuality'
        ? _sleepLabels
        : key == 'dailyFunctioning'
        ? _functioningLabels
        : _labels;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                labels[value],
                style: TextStyle(color: Theme.of(context).colorScheme.primary),
              ),
            ],
          ),
          Slider(
            value: value.toDouble(),
            min: 0,
            max: 4,
            divisions: 4,
            label: labels[value],
            onChanged: (next) => setState(() => _values[key] = next.round()),
          ),
        ],
      ),
    );
  }
}
