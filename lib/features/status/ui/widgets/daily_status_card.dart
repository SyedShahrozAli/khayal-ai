import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../../extensions/build_context_extension.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_theme.dart';
import '../../model/daily_user_status.dart';
import '../view_model/daily_user_status_view_model.dart';

class DailyStatusCard extends ConsumerWidget {
  final VoidCallback? onWriteJournal;
  final VoidCallback? onOpenActivities;

  const DailyStatusCard({
    super.key,
    this.onWriteJournal,
    this.onOpenActivities,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statusAsync = ref.watch(dailyUserStatusViewModelProvider);

    return statusAsync.when(
      loading: () => Container(
        height: 140,
        decoration: BoxDecoration(
          color: context.isDarkMode
              ? const Color(0xFF1D2033)
              : Colors.white,
          borderRadius: BorderRadius.circular(24),
        ),
        child: const Center(
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: Color(0xFFF7A81B),
          ),
        ),
      ),
      error: (_, __) => const SizedBox.shrink(),
      data: (status) => _buildCard(context, ref, status),
    );
  }

  Widget _buildCard(
    BuildContext context,
    WidgetRef ref,
    DailyUserStatus status,
  ) {
    final isAnalyzed = status.isAnalyzed && status.aiInsight != null;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.isDarkMode
            ? const Color(0xFF1D2033)
            : Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header Row: Title & Severity Badge ────────────────────────────
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF7A81B).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Center(
                        child: HugeIcon(
                          icon: HugeIcons.strokeRoundedHeartCheck,
                          color: Color(0xFFF7A81B),
                          size: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        'Daily Mental Status',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.title18.copyWith(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (isAnalyzed) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: status.severityColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(status.severityEmoji, style: const TextStyle(fontSize: 12)),
                      const SizedBox(width: 4),
                      Text(
                        status.friendlySeverityLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: status.severityColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),

          // ── One-Line Statement from Conversational Model ──────────────────
          if (isAnalyzed)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: context.isDarkMode
                    ? const Color(0xFF161722)
                    : const Color(0xFFF6F2EB),
                borderRadius: BorderRadius.circular(16),
                border: Border(
                  left: BorderSide(
                    color: status.severityColor,
                    width: 3.5,
                  ),
                ),
              ),
              child: Text(
                '“${status.aiInsight!}”',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.45,
                  fontStyle: FontStyle.italic,
                  color: context.primaryTextColor,
                ),
              ),
            )
          else
            Text(
              status.hasData
                  ? 'Complete your day or tap below to analyze your mental status with XLM-RoBERTa & Khayal-AI.'
                  : 'Check in with your mood, write reflections, or complete activities to track your daily mental wellness.',
              style: TextStyle(
                fontSize: 12,
                color: context.secondaryTextColor,
                height: 1.4,
              ),
            ),
          const SizedBox(height: 14),

          // ── Component Badges: Check-in, Journals, Activities ──────────────
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildMetricChip(
                icon: Icons.mood_rounded,
                label: status.checkInMoodLabel != null
                    ? 'Mood: ${status.checkInMoodLabel}'
                    : 'Check-in pending',
                active: status.checkInMoodLabel != null,
                context: context,
              ),
              _buildMetricChip(
                icon: Icons.edit_note_rounded,
                label: status.journalCount > 0
                    ? '${status.journalCount} reflection(s)'
                    : 'No journals yet',
                active: status.journalCount > 0,
                context: context,
                onTap: onWriteJournal,
              ),
              _buildMetricChip(
                icon: Icons.spa_outlined,
                label: status.activitiesCount > 0
                    ? '${status.activitiesCount} activity(ies)'
                    : 'No activities yet',
                active: status.activitiesCount > 0,
                context: context,
                onTap: onOpenActivities,
              ),
            ],
          ),
          const SizedBox(height: 14),

          // ── Action Row: Analyze & Re-evaluate ──────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: () {
                  ref.read(dailyUserStatusViewModelProvider.notifier).analyzeNow();
                },
                icon: const Icon(Icons.auto_awesome_rounded, size: 14),
                label: Text(
                  isAnalyzed ? 'Re-analyze Today' : 'Generate Daily Status',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFC47B00),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricChip({
    required IconData icon,
    required String label,
    required bool active,
    required BuildContext context,
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? (context.isDarkMode
                  ? const Color(0xFF282B42)
                  : const Color(0xFFEDE6DA))
              : (context.isDarkMode
                  ? Colors.white.withValues(alpha: 0.04)
                  : const Color(0xFFF6F2EB)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: active
                  ? const Color(0xFFF7A81B)
                  : context.secondaryTextColor.withValues(alpha: 0.6),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active
                    ? context.primaryTextColor
                    : context.secondaryTextColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
