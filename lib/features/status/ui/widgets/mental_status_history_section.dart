import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../extensions/build_context_extension.dart';
import '../../../../theme/app_theme.dart';
import '../../model/daily_wellbeing_checkin.dart';
import '../../repository/daily_wellbeing_checkin_repository.dart';

class MentalStatusHistorySection extends ConsumerWidget {
  const MentalStatusHistorySection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(dailyWellbeingCheckInHistoryProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Your last 7 days',
          style: AppTheme.title18.copyWith(
            fontWeight: FontWeight.w800,
            fontSize: 16,
            color: context.primaryTextColor,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Your private journal is not included in this history or shared state.',
          style: TextStyle(fontSize: 12, color: context.secondaryTextColor),
        ),
        const SizedBox(height: 14),
        historyAsync.when(
          loading: () => const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
          error: (_, __) => _empty(
            context,
            'Your check-in history could not be loaded. Try again when you are online.',
          ),
          data: (history) => history.isEmpty
              ? _empty(
                  context,
                  'Complete a daily check-in to begin your 7-day history.',
                )
              : Column(
                  children: history
                      .map((entry) => _historyCard(context, entry))
                      .toList(),
                ),
        ),
      ],
    );
  }

  Widget _empty(BuildContext context, String message) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: context.isDarkMode ? const Color(0xFF1D2033) : Colors.white,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      message,
      style: TextStyle(color: context.secondaryTextColor, height: 1.4),
    ),
  );

  Widget _historyCard(BuildContext context, DailyWellbeingCheckIn item) {
    String date = item.date;
    try {
      final parsed = DateTime.parse(item.date);
      final now = DateTime.now();
      date =
          item.date ==
              '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}'
          ? 'Today'
          : DateFormat('EEE, MMM d').format(parsed);
    } catch (_) {}
    const mood = ['Very sad', 'Sad', 'Okay', 'Happy', 'Excited'];
    const levels = ['Very low', 'Low', 'Moderate', 'High', 'Very high'];
    const sleepLevels = ['Very poor', 'Poor', 'Fair', 'Good', 'Very good'];
    const functionLevels = [
      'Very difficult',
      'Difficult',
      'Moderate',
      'Easy',
      'Very easy',
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.isDarkMode ? const Color(0xFF1D2033) : Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            date,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _badge('Mood', mood[item.mood.clamp(0, 4).toInt()], context),
              _badge(
                'Stress',
                levels[item.stress.clamp(0, 4).toInt()],
                context,
              ),
              _badge(
                'Anxiety',
                levels[item.anxiety.clamp(0, 4).toInt()],
                context,
              ),
              _badge(
                'Sleep',
                sleepLevels[item.sleepQuality.clamp(0, 4).toInt()],
                context,
              ),
              _badge(
                'Energy',
                levels[item.energy.clamp(0, 4).toInt()],
                context,
              ),
              _badge(
                'Functioning',
                functionLevels[item.dailyFunctioning.clamp(0, 4).toInt()],
                context,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _badge(String title, String value, BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: context.isDarkMode
          ? const Color(0xFF282B42)
          : const Color(0xFFF3F0EA),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      '$title: $value',
      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
    ),
  );
}
