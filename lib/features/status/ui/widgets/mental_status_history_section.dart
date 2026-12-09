import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../extensions/build_context_extension.dart';
import '../../../../theme/app_theme.dart';
import '../../model/daily_user_status.dart';
import '../view_model/daily_user_status_view_model.dart';

class MentalStatusHistorySection extends ConsumerWidget {
  const MentalStatusHistorySection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(dailyStatusHistoryProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Mental Wellness Journey',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.title18.copyWith(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: context.primaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Daily classifications & AI reflections',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: context.secondaryTextColor,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFF7A81B).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'XLM + AI',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFC47B00),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        historyAsync.when(
          loading: () => const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFF7A81B)),
            ),
          ),
          error: (_, __) => const SizedBox.shrink(),
          data: (history) {
            final analyzedItems = history.where((h) => h.hasData).toList();
            if (analyzedItems.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: context.isDarkMode
                      ? const Color(0xFF1D2033)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    const Text('🌱', style: TextStyle(fontSize: 28)),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        'Your long-term mental timeline begins today. Check in daily, reflect, and complete wellness activities to build your mental health trend.',
                        style: TextStyle(
                          fontSize: 12,
                          color: context.secondaryTextColor,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }

            return Column(
              children: analyzedItems.take(7).map((item) {
                return _buildHistoryCard(context, item);
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildHistoryCard(BuildContext context, DailyUserStatus item) {
    String formattedDate = item.date;
    try {
      final parsed = DateTime.parse(item.date);
      final now = DateTime.now();
      if (item.date ==
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}') {
        formattedDate = 'Today';
      } else {
        formattedDate = DateFormat('EEE, MMM d').format(parsed);
      }
    } catch (_) {}

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.isDarkMode
            ? const Color(0xFF1D2033)
            : Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  formattedDate,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (item.severityLabel != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: item.severityColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(item.severityEmoji, style: const TextStyle(fontSize: 11)),
                      const SizedBox(width: 4),
                      Text(
                        item.friendlySeverityLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: item.severityColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          if (item.aiInsight != null && item.aiInsight!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              '“${item.aiInsight!}”',
              style: TextStyle(
                fontSize: 12,
                fontStyle: FontStyle.italic,
                height: 1.4,
                color: context.primaryTextColor,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              if (item.checkInMoodLabel != null)
                _buildSmallBadge(
                  Icons.mood_rounded,
                  item.checkInMoodLabel!,
                  context,
                ),
              if (item.journalCount > 0) ...[
                const SizedBox(width: 6),
                _buildSmallBadge(
                  Icons.edit_note_rounded,
                  '${item.journalCount} journal',
                  context,
                ),
              ],
              if (item.activitiesCount > 0) ...[
                const SizedBox(width: 6),
                _buildSmallBadge(
                  Icons.spa_outlined,
                  '${item.activitiesCount} activity',
                  context,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSmallBadge(IconData icon, String label, BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: context.isDarkMode
            ? Colors.white.withValues(alpha: 0.05)
            : const Color(0xFFF6F2EB),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: const Color(0xFFC47B00)),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: context.secondaryTextColor,
            ),
          ),
        ],
      ),
    );
  }
}
