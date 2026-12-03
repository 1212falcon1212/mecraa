import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mecraa/app.dart';
import 'package:mecraa/core/router/app_router.dart';
import 'package:mecraa/core/theme/app_theme.dart';
import 'package:mecraa/features/auth/data/auth_repository.dart';
import 'package:mecraa/features/auth/data/session_store.dart';
import 'package:mecraa/features/health/data/health_repository.dart';
import 'package:mecraa/features/location/data/district_repository.dart';
import 'package:mecraa/features/location/data/location_service.dart';
import 'package:mecraa/features/posts/data/post_repository.dart';
import 'package:mecraa/features/profile/data/profile_repository.dart';
import 'package:mecraa/features/profile/domain/profile.dart';
import 'package:mecraa/features/profile/domain/profile_failure.dart';

import '../../support/fakes.dart';

void main() {
  late InMemorySessionStore store;
  late FakeProfileRepository profiles;

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
          healthRepositoryProvider.overrideWithValue(FakeHealthRepository()),
          locationServiceProvider.overrideWithValue(FakeLocationService()),
          districtRepositoryProvider.overrideWithValue(
            FakeDistrictRepository(),
          ),
          postRepositoryProvider.overrideWithValue(FakePostRepository()),
          profileRepositoryProvider.overrideWithValue(profiles),
        ],
        child: const MecraaApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Opens `/u/<username>` the way a link from a post or search will.
  Future<void> openProfile(
    WidgetTester tester,
    String username, {
    bool settle = true,
  }) async {
    await pumpApp(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MecraaApp)),
    );
    unawaited(
      container.read(appRouterProvider).push(AppRoutes.userProfile(username)),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }
  }

  setUp(() {
    store = InMemorySessionStore(testSession);
    profiles = FakeProfileRepository(store);
  });

  testWidgets('shows another user with their own district and counters', (
    tester,
  ) async {
    await openProfile(tester, 'defne.kaya');

    expect(profiles.fetchedUsernames, ['defne.kaya']);
    expect(find.text('defne.kaya'), findsOneWidget);
    // Their district, not the viewer's.
    expect(find.text('Üsküdar, İstanbul'), findsOneWidget);
    expect(find.text('Defne Kaya'), findsOneWidget);
    expect(find.text('Ege sabahları ve sakin rotalar.'), findsOneWidget);
    expect(find.text('960'), findsOneWidget);
    expect(find.text('68'), findsOneWidget);
    expect(find.text('12.400'), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
  });

  testWidgets('offers nothing that does not work yet', (tester) async {
    await openProfile(tester, 'defne.kaya');

    // No editing, no menu, no Network or message buttons before their
    // features exist.
    expect(find.text('Profili düzenle'), findsNothing);
    expect(find.byTooltip('Menü'), findsNothing);
    expect(find.text('Network'), findsOneWidget); // the counter label only
    expect(find.text('Mesaj Gönder'), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('empty tabs speak about the other user', (tester) async {
    await openProfile(tester, 'defne.kaya');
    expect(find.text('defne.kaya henüz gönderi paylaşmadı.'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.person_pin_outlined).first);
    await tester.pumpAndSettle();
    expect(
      find.text(
        'defne.kaya kullanıcısının etiketlendiği paylaşımlar burada '
        'listelenir.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('looks the name up in lower case', (tester) async {
    await openProfile(tester, 'Defne.Kaya');

    expect(profiles.fetchedUsernames, ['defne.kaya']);
    expect(find.text('Defne Kaya'), findsOneWidget);
  });

  testWidgets('back returns to the own profile', (tester) async {
    await openProfile(tester, 'defne.kaya');

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.text('sahin.k'), findsOneWidget);
    expect(find.text('Profili düzenle'), findsOneWidget);
  });

  testWidgets('shows progress while loading', (tester) async {
    final pending = Completer<PublicProfile>();
    profiles.onFetchByUsername = (_) => pending.future;
    await openProfile(tester, 'defne.kaya', settle: false);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('defne.kaya'), findsOneWidget);

    pending.complete(defne);
    await tester.pumpAndSettle();
    expect(find.text('Defne Kaya'), findsOneWidget);
  });

  testWidgets('an unknown user is explained, without a retry', (tester) async {
    await openProfile(tester, 'nobody');

    expect(find.text('Kullanıcı bulunamadı'), findsOneWidget);
    expect(find.text('Tekrar dene'), findsNothing);
    expect(find.byType(BackButton), findsOneWidget);
  });

  testWidgets('a failed load can be retried', (tester) async {
    var shouldFail = true;
    profiles.onFetchByUsername = (_) async {
      if (shouldFail) throw const ProfileFailure(ProfileFailureCode.network);
      return defne;
    };
    await openProfile(tester, 'defne.kaya');

    expect(find.text('Profil yüklenemedi.'), findsOneWidget);
    expect(find.textContaining('Sunucuya ulaşılamadı.'), findsOneWidget);

    shouldFail = false;
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();

    expect(find.text('Defne Kaya'), findsOneWidget);
    expect(find.text('Profil yüklenemedi.'), findsNothing);
  });

  testWidgets('pulling down refreshes; a failure keeps the profile', (
    tester,
  ) async {
    await openProfile(tester, 'defne.kaya');

    profiles.onFetchByUsername = (_) =>
        throw const ProfileFailure(ProfileFailureCode.network);
    await tester.fling(
      find.text('Henüz gönderi yok'),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();

    expect(profiles.fetchedUsernames, hasLength(2));
    expect(find.text('Defne Kaya'), findsOneWidget);
    expect(find.textContaining('Profil güncellenemedi'), findsOneWidget);
  });

  testWidgets('the own username opens the own profile', (tester) async {
    await openProfile(tester, 'Sahin.K');

    expect(profiles.fetchedUsernames, isEmpty);
    expect(find.text('Profili düzenle'), findsOneWidget);
    // Opened on top of where the user was, so they can go back.
    expect(find.byType(BackButton), findsOneWidget);
  });

  testWidgets('the developer screen opens a profile by name', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Menü'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Geliştirici ekranı'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Profil aç'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), ' defne.kaya ');
    await tester.tap(find.text('Aç'));
    await tester.pumpAndSettle();

    expect(find.text('Defne Kaya'), findsOneWidget);
  });

  testWidgets('renders in the dark theme', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await openProfile(tester, 'defne.kaya');

    final context = tester.element(find.text('Defne Kaya'));
    expect(
      Theme.of(context).colorScheme.surface,
      AppTheme.dark.colorScheme.surface,
    );
  });
}
