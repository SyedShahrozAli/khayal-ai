import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_mvvm_riverpod/features/wellness/ui/worry_to_step_screen.dart';

void main() {
  testWidgets('guides a concern to a small step without auto-saving', (
    tester,
  ) async {
    _setCompactViewport(tester);
    await tester.pumpWidget(_compactWorryToStepApp());

    await _tapWhenVisible(tester, find.text('A task I have been putting off'));
    await _tapWhenVisible(tester, find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Which part is within your influence?'), findsOneWidget);
    await _tapWhenVisible(tester, find.text('Yes, I can influence one part'));
    await _tapWhenVisible(tester, find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Choose one small next step'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('worry-step-input')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('worry-step-input')),
      'Open the document for five minutes',
    );
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('worry-action-path')));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const ValueKey('worry-action-path')),
      const Offset(100, 25),
    );
    await tester.pump();
    await _tapWhenVisible(tester, find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('The situation'), findsOneWidget);
    expect(find.text('A task I have been putting off'), findsOneWidget);
    expect(find.text('Open the document for five minutes'), findsOneWidget);
    expect(find.text('Save reflection to journal'), findsOneWidget);
    expect(find.text('Saved to your journal.'), findsNothing);
  });

  testWidgets('allows setting aside a concern without requiring an action', (
    tester,
  ) async {
    _setCompactViewport(tester);
    await tester.pumpWidget(_compactWorryToStepApp());

    await tester.ensureVisible(
      find.byKey(const ValueKey('worry-situation-input')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('worry-situation-input')),
      'Waiting for someone else to make a decision',
    );
    await tester.pump();
    await _tapWhenVisible(tester, find.text('Continue'));
    await tester.pumpAndSettle();

    await _tapWhenVisible(
      tester,
      find.text('Not something I can control right now'),
    );
    await _tapWhenVisible(tester, find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Set it down for this moment'), findsOneWidget);
    await _tapWhenVisible(tester, find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('You can pause here'), findsOneWidget);
    expect(find.text('This is outside my control right now.'), findsOneWidget);
    expect(find.textContaining('Saving is optional.'), findsOneWidget);
  });

  testWidgets('activity has readable surfaces in dark mode', (tester) async {
    _setCompactViewport(tester);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: ThemeData.dark(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(1.3)),
            child: child!,
          ),
          home: const WorryToStepScreen(),
        ),
      ),
    );
    expect(tester.takeException(), isNull);

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, const Color(0xFF201E27));
    expect(find.text('What is taking up space in your mind?'), findsOneWidget);
    expect(find.textContaining('This stays in the activity'), findsOneWidget);
  });
}

void _setCompactViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _compactWorryToStepApp() {
  return ProviderScope(
    child: MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(1.3)),
        child: child!,
      ),
      home: const WorryToStepScreen(),
    ),
  );
}

Future<void> _tapWhenVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pump();
}
