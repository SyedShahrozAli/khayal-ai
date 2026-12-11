import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_mvvm_riverpod/features/main/ui/home_screen.dart';
import 'package:flutter_mvvm_riverpod/features/main/ui/view_model/home_state.dart';
import 'package:flutter_mvvm_riverpod/features/main/ui/view_model/home_view_model.dart';
import 'package:flutter_mvvm_riverpod/features/status/model/daily_user_status.dart';
import 'package:flutter_mvvm_riverpod/features/status/ui/view_model/daily_user_status_view_model.dart';
import 'package:flutter_mvvm_riverpod/features/therapist/model/therapist.dart';
import 'package:flutter_mvvm_riverpod/features/therapist/repository/therapist_repository.dart';
import 'package:flutter_mvvm_riverpod/features/therapist/ui/therapist_directory_screen.dart';
import 'package:flutter_mvvm_riverpod/features/authentication/ui/otp_screen.dart';
import 'package:flutter_mvvm_riverpod/features/community/model/community_post.dart';
import 'package:flutter_mvvm_riverpod/features/community/ui/community_screen.dart';
import 'package:flutter_mvvm_riverpod/features/community/ui/view_model/community_view_model.dart';
import 'package:flutter_mvvm_riverpod/routing/routes.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  testWidgets('Breathe starts Box Breathing and profile opens settings tab', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var selectedTab = -1;
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(1.3)),
            child: HomeScreen(
              onTabChange: (tab) {
                selectedTab = tab;
              },
            ),
          ),
        ),
        GoRoute(
          path: Routes.wellnessSession,
          builder: (_, state) {
            final extra = state.extra! as Map<String, Object>;
            return Scaffold(
              body: Text('${extra['exerciseId']}-${extra['minutes']}'),
            );
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          homeViewModelProvider.overrideWith(_TestHomeViewModel.new),
          dailyUserStatusViewModelProvider.overrideWith(
            _LoadingDailyStatusViewModel.new,
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump(const Duration(seconds: 1));

    await tester.ensureVisible(find.text('Check-in'));
    await tester.tap(find.text('Check-in'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Okay'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.ensureVisible(find.text('Breathe'));
    await tester.tap(find.text('Breathe'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('box-3'), findsOneWidget);

    router.go('/');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.ensureVisible(find.text('J'));
    await tester.tap(find.text('J'));
    expect(selectedTab, 7);
  });

  testWidgets('therapist directory cards keep contrast in both themes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const therapist = TherapistDirectoryItem(
      therapistId: 'therapist-1',
      displayName: 'Dr. Alexandra Example-Smith',
      specialties: ['CBT', 'Trauma-informed care'],
      yearsOfExperience: 7,
      bio: 'A professional profile.',
      sessionFormat: 'online',
      languages: ['English', 'Urdu'],
      sessionFeePkr: 3500,
    );

    for (final theme in [ThemeData.light(), ThemeData.dark()]) {
      await tester.pumpWidget(
        EasyLocalization(
          supportedLocales: const [Locale('en'), Locale('vi')],
          path: 'assets/translations',
          fallbackLocale: const Locale('en'),
          useOnlyLangCode: true,
          child: Builder(
            builder: (context) => ProviderScope(
              overrides: [
                therapistDirectoryProvider.overrideWith(
                  (ref) => Stream.value(const [therapist]),
                ),
              ],
              child: MaterialApp(
                theme: theme,
                localizationsDelegates: context.localizationDelegates,
                supportedLocales: context.supportedLocales,
                locale: context.locale,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(1.3)),
                  child: child!,
                ),
                home: const TherapistDirectoryScreen(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final hero = tester.widget<Container>(
        find
            .ancestor(
              of: find.text('Care that starts with the right conversation'),
              matching: find.byType(Container),
            )
            .first,
      );
      final heroDecoration = hero.decoration! as BoxDecoration;
      expect((heroDecoration.gradient! as LinearGradient).colors, const [
        Color(0xFFF9B828),
        Color(0xFFF5A310),
      ]);

      final card = tester.widget<Card>(find.byType(Card).first);
      expect(card.color, const Color(0xFFFFF8E8));
      final therapistName = tester.widget<Text>(
        find.text(therapist.displayName),
      );
      expect(therapistName.style?.color, const Color(0xFF302B34));
      final specialty = tester.widget<Text>(find.text('CBT'));
      expect(specialty.style?.color, const Color(0xFF865400));
    }
  });

  testWidgets('OTP entry fits a narrow screen with larger text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('vi')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        useOnlyLangCode: true,
        child: Builder(
          builder: (context) => ProviderScope(
            child: MaterialApp(
              localizationsDelegates: context.localizationDelegates,
              supportedLocales: context.supportedLocales,
              locale: context.locale,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(1.3)),
                child: child!,
              ),
              home: const OtpScreen(
                email: 'person@example.com',
                isRegister: false,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('community empty state fits a narrow screen with larger text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          communityViewModelProvider.overrideWith(_EmptyCommunityViewModel.new),
        ],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(1.3)),
            child: child!,
          ),
          home: const CommunityScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No conversations here yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _TestHomeViewModel extends HomeViewModel {
  @override
  Future<HomeState> build() async => const HomeState();
}

class _LoadingDailyStatusViewModel extends DailyUserStatusViewModel {
  @override
  Future<DailyUserStatus> build() => Completer<DailyUserStatus>().future;
}

class _EmptyCommunityViewModel extends CommunityViewModel {
  @override
  Future<List<CommunityPost>> build() async => const [];
}
