import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../routing/routes.dart';
import '../model/wellness_catalog.dart';

const _darkPageBackground = Color(0xFF222222);
const _darkCardBackground = Color(0xFF303030);
const _darkPrimaryText = Color(0xFFF5F5F5);
const _darkSecondaryText = Color(0xFFCCCCCC);

class WellnessGamesScreen extends StatelessWidget {
  const WellnessGamesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark
          ? _darkPageBackground
          : theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Mindful mini-games'),
        backgroundColor: isDark
            ? _darkCardBackground
            : theme.colorScheme.surface,
        foregroundColor: isDark
            ? _darkPrimaryText
            : theme.colorScheme.onSurface,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Text(
            'A gentle moment, at your own pace',
            style: theme.textTheme.titleLarge?.copyWith(
              color: isDark ? _darkPrimaryText : null,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Choose a collection to explore. There are no timers or scores in these moments.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: isDark
                  ? _darkSecondaryText
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          ...WellnessGames.categories.map(
            (category) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _CategoryCard(
                category: category,
                gameCount: WellnessGames.gamesForCategory(category.id).length,
                onTap: () =>
                    context.push('${Routes.wellnessGames}/${category.id}'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class WellnessGameCategoryScreen extends StatelessWidget {
  const WellnessGameCategoryScreen({required this.categoryId, super.key});

  final String categoryId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final matches = WellnessGames.categories
        .where((category) => category.id == categoryId)
        .toList(growable: false);
    if (matches.isEmpty) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('This game collection is unavailable.')),
      );
    }

    final category = matches.first;
    final games = WellnessGames.gamesForCategory(categoryId);
    return Scaffold(
      backgroundColor: isDark
          ? _darkPageBackground
          : theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(category.title),
        backgroundColor: isDark
            ? _darkCardBackground
            : theme.colorScheme.surface,
        foregroundColor: isDark
            ? _darkPrimaryText
            : theme.colorScheme.onSurface,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Text(
            category.subtitle,
            style: theme.textTheme.titleMedium?.copyWith(
              color: isDark
                  ? _darkSecondaryText
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 18),
          ...games.map(
            (game) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _GameCard(
                game: game,
                onTap: () => context.push(Routes.wellnessGame, extra: game.id),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.category,
    required this.gameCount,
    required this.onTap,
  });

  final WellnessGameCategory category;
  final int gameCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Card(
      color: isDark
          ? Color.alphaBlend(
              category.color.withValues(alpha: 0.2),
              _darkCardBackground,
            )
          : category.color,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: isDark
                      ? theme.colorScheme.onSurface.withValues(alpha: 0.1)
                      : Colors.white.withValues(alpha: 0.72),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  category.icon,
                  size: 28,
                  color: isDark ? category.color : null,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: isDark ? _darkPrimaryText : null,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      category.subtitle,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: isDark ? _darkSecondaryText : null,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '$gameCount ${gameCount == 1 ? 'experience' : 'experiences'}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: isDark ? _darkSecondaryText : null,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: isDark ? _darkSecondaryText : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({required this.game, required this.onTap});

  final WellnessGameInfo game;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accentColor = isDark
        ? Color.lerp(game.color, Colors.white, 0.3)!
        : game.color;
    return Card(
      color: isDark
          ? Color.alphaBlend(
              game.color.withValues(alpha: 0.16),
              _darkCardBackground,
            )
          : game.color.withValues(alpha: 0.16),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: isDark
                      ? accentColor.withValues(alpha: 0.18)
                      : game.color.withValues(alpha: 0.24),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  game.icon,
                  color: isDark ? _darkPrimaryText : accentColor,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      game.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: isDark ? _darkPrimaryText : null,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      game.subtitle,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: isDark
                            ? _darkSecondaryText
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 15,
                color: isDark
                    ? _darkSecondaryText
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
