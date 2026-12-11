import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_mvvm_riverpod/features/wellness/ui/worry_to_step_screen.dart';

void main() {
  testWidgets('guides a concern to a small step without auto-saving', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: WorryToStepScreen())),
    );

    await tester.tap(find.text('A task I have been putting off'));
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Which part is within your influence?'), findsOneWidget);
    await tester.tap(find.text('Yes, I can influence one part'));
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Choose one small next step'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('worry-step-input')),
      'Open the document for five minutes',
    );
    await tester.pump();
    await tester.drag(
      find.byKey(const ValueKey('worry-action-path')),
      const Offset(100, 25),
    );
    await tester.pump();
    await tester.tap(find.text('Continue'));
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
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: WorryToStepScreen())),
    );

    await tester.enterText(
      find.byKey(const ValueKey('worry-situation-input')),
      'Waiting for someone else to make a decision',
    );
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Not something I can control right now'));
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Set it down for this moment'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('You can pause here'), findsOneWidget);
    expect(find.text('This is outside my control right now.'), findsOneWidget);
    expect(find.textContaining('Saving is optional.'), findsOneWidget);
  });

  testWidgets('activity has readable surfaces in dark mode', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: ThemeData.dark(),
          home: const WorryToStepScreen(),
        ),
      ),
    );

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, const Color(0xFF201E27));
    expect(find.text('What is taking up space in your mind?'), findsOneWidget);
    expect(find.textContaining('This stays in the activity'), findsOneWidget);
  });
}
