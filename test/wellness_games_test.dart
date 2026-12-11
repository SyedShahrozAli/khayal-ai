import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_mvvm_riverpod/features/wellness/model/wellness_catalog.dart';
import 'package:flutter_mvvm_riverpod/features/wellness/ui/games/sand_hue_game.dart';
import 'package:flutter_mvvm_riverpod/features/wellness/ui/wellness_games_screen.dart';

void main() {
  test('mini-game categories retain existing games and include new games', () {
    final gameIds = WellnessGames.all.map((game) => game.id).toSet();

    expect(gameIds, containsAll(['bubble_pop', 'colour_breathing']));
    expect(
      gameIds,
      containsAll([
        'breath_tide',
        'ink_embers',
        'lantern_drift',
        'sand_hue',
        'chime_stones',
      ]),
    );
    expect(WellnessGames.categories, hasLength(3));
    for (final category in WellnessGames.categories) {
      expect(WellnessGames.gamesForCategory(category.id), isNotEmpty);
    }
  });

  testWidgets('mini-game collection cards remain legible in dark theme', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final theme = ThemeData.dark().copyWith(
      colorScheme: const ColorScheme.light().copyWith(
        brightness: Brightness.dark,
      ),
    );
    await tester.pumpWidget(
      _compactApp(theme: theme, home: const WellnessGamesScreen()),
    );
    expect(tester.takeException(), isNull);

    final categoryCard = tester.widget<Card>(find.byType(Card).first);
    expect(
      categoryCard.color,
      Color.alphaBlend(
        WellnessGames.categories.first.color.withValues(alpha: 0.2),
        const Color(0xFF303030),
      ),
    );
    final categoryTitle = tester.widget<Text>(
      find.text(WellnessGames.categories.first.title),
    );
    expect(categoryTitle.style?.color, const Color(0xFFF5F5F5));
    final categoryLogo = tester.widget<Icon>(
      find.byIcon(WellnessGames.categories.first.icon),
    );
    expect(categoryLogo.color, WellnessGames.categories.first.color);

    await tester.pumpWidget(
      _compactApp(
        theme: theme,
        home: const WellnessGameCategoryScreen(categoryId: 'breathe'),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final gameCard = tester.widget<Card>(find.byType(Card).first);
    final games = WellnessGames.gamesForCategory('breathe');
    expect(
      gameCard.color,
      Color.alphaBlend(
        games.first.color.withValues(alpha: 0.16),
        const Color(0xFF303030),
      ),
    );
    for (final game in games) {
      expect(find.text(game.title), findsOneWidget);
    }
    final game = games.first;
    final gameTitle = tester.widget<Text>(find.text(game.title));
    expect(gameTitle.style?.color, const Color(0xFFF5F5F5));
    final gameLogo = tester.widget<Icon>(find.byIcon(game.icon));
    expect(gameLogo.color, const Color(0xFFF5F5F5));
  });

  testWidgets('Sand & Hue supports dark mode and groove undo', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final theme = ThemeData.dark().copyWith(
      colorScheme: const ColorScheme.light().copyWith(
        brightness: Brightness.dark,
      ),
    );
    await tester.pumpWidget(
      _compactApp(theme: theme, home: const SandHueGame()),
    );
    expect(tester.takeException(), isNull);

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, const Color(0xFF211F25));
    expect(find.byTooltip('Select hue 1'), findsOneWidget);

    final undoButtonFinder = find.ancestor(
      of: find.byIcon(Icons.undo_rounded),
      matching: find.byType(IconButton),
    );
    var undoButton = tester.widget<IconButton>(undoButtonFinder);
    expect(undoButton.onPressed, isNull);

    await tester.dragFrom(const Offset(100, 300), const Offset(160, 0));
    await tester.pump();
    undoButton = tester.widget<IconButton>(undoButtonFinder);
    expect(undoButton.onPressed, isNotNull);

    await tester.tap(find.byIcon(Icons.undo_rounded));
    await tester.pump();
    undoButton = tester.widget<IconButton>(undoButtonFinder);
    expect(undoButton.onPressed, isNull);

    await tester.dragFrom(const Offset(100, 300), const Offset(120, 0));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.delete_sweep_outlined));
    await tester.pump();
    final clearButton = tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(Icons.delete_sweep_outlined),
        matching: find.byType(IconButton),
      ),
    );
    expect(clearButton.onPressed, isNull);
  });
}

Widget _compactApp({required Widget home, ThemeData? theme}) {
  return MaterialApp(
    theme: theme,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(1.3)),
      child: child!,
    ),
    home: home,
  );
}
