import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mecraa/app.dart';
import 'package:mecraa/core/router/app_router.dart';
import 'package:mecraa/core/theme/app_theme.dart';
import 'package:mecraa/core/widgets/connection_button.dart';
import 'package:mecraa/features/network/domain/connection.dart';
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
import '../../support/navigation.dart';

void main() {
  late InMemorySessionStore store;
  late FakeProfileRepository profiles;
  late FakeNetworkRepository network;

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...socialOverrides(network: network),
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
    await showMyProfileIfHome(tester);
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
    network = FakeNetworkRepository();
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

  testWidgets('offers no editing and no messaging', (tester) async {
    await openProfile(tester, 'defne.kaya');

    expect(find.text('Profili düzenle'), findsNothing);
    expect(find.byTooltip('Menü'), findsNothing);
    expect(find.text('Mesaj Gönder'), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
  });

  group('Network button', () {
    ConnectionButton button(WidgetTester tester) =>
        tester.widget<ConnectionButton>(find.byType(ConnectionButton));

    testWidgets('sends a request, which then waits for the other side', (
      tester,
    ) async {
      await openProfile(tester, 'defne.kaya');
      expect(button(tester).status, NetworkConnectionStatus.none);

      await tester.tap(find.byType(ConnectionButton));
      await tester.pumpAndSettle();

      expect(network.requested, ['user-2']);
      // Asking is not being connected.
      expect(button(tester).status, NetworkConnectionStatus.requestSent);
      expect(find.text('İstek gönderildi'), findsOneWidget);

      // Tapping again withdraws the request.
      await tester.tap(find.byType(ConnectionButton));
      await tester.pumpAndSettle();
      expect(network.removedRequests, ['request-sent']);
      expect(button(tester).status, NetworkConnectionStatus.none);
    });

    testWidgets('accepts a request the other user sent', (tester) async {
      network.states['user-2'] = const ConnectionStanding(
        NetworkConnectionStatus.requestReceived,
        requestId: 'request-9',
      );
      await openProfile(tester, 'defne.kaya');
      expect(find.text('Kabul et'), findsOneWidget);

      await tester.tap(find.byType(ConnectionButton));
      await tester.pumpAndSettle();

      expect(network.accepted, ['request-9']);
      expect(button(tester).status, NetworkConnectionStatus.connected);
      // The profile is loaded again: its posts and counters may have opened.
      expect(profiles.fetchedUsernames, ['defne.kaya', 'defne.kaya']);
    });

    testWidgets('ends a connection only after asking', (tester) async {
      network.states['user-2'] = const ConnectionStanding(
        NetworkConnectionStatus.connected,
      );
      await openProfile(tester, 'defne.kaya');

      await tester.tap(find.byType(ConnectionButton));
      await tester.pumpAndSettle();
      expect(find.text('Bağlantı kaldırılsın mı?'), findsOneWidget);
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();
      expect(network.disconnected, isEmpty);

      await tester.tap(find.byType(ConnectionButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kaldır'));
      await tester.pumpAndSettle();
      expect(network.disconnected, ['user-2']);
      expect(button(tester).status, NetworkConnectionStatus.none);
    });

    testWidgets('says so when the request could not be sent', (tester) async {
      await openProfile(tester, 'defne.kaya');
      network.error = const NetworkFailure(offline: true);

      await tester.tap(find.byType(ConnectionButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('İşlem tamamlanamadı. Tekrar dene.'), findsOneWidget);
    });
  });

  group('blocking', () {
    Future<void> openMenu(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Diğer seçenekler'));
      await tester.pumpAndSettle();
    }

    testWidgets('asks first and then replaces the profile', (tester) async {
      await openProfile(tester, 'defne.kaya');
      await openMenu(tester);
      await tester.tap(find.text('Engelle'));
      await tester.pumpAndSettle();
      expect(find.text('defne.kaya engellensin mi?'), findsOneWidget);

      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();
      expect(network.blocked, isEmpty);
      expect(find.text('Defne Kaya'), findsOneWidget);

      await openMenu(tester);
      await tester.tap(find.text('Engelle'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Engelle'));
      await tester.pumpAndSettle();

      expect(network.blocked, ['user-2']);
      expect(find.text('defne.kaya engellendi.'), findsOneWidget);
      expect(find.text('Bu kullanıcıyı engelledin'), findsOneWidget);
      // Nothing of the profile is left to look at or to act on.
      expect(find.text('Defne Kaya'), findsNothing);
      expect(find.byType(ConnectionButton), findsNothing);
    });

    testWidgets('can be lifted from the blocked profile', (tester) async {
      network.states['user-2'] = const ConnectionStanding(
        NetworkConnectionStatus.none,
        blocked: true,
      );
      await openProfile(tester, 'defne.kaya');
      expect(find.text('Bu kullanıcıyı engelledin'), findsOneWidget);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Engeli kaldır'));
      await tester.pumpAndSettle();

      expect(network.unblocked, ['user-2']);
      expect(find.text('Engel kaldırıldı.'), findsOneWidget);
      expect(find.text('Defne Kaya'), findsOneWidget);
      // The old connection does not come back by itself.
      expect(
        tester.widget<ConnectionButton>(find.byType(ConnectionButton)).status,
        NetworkConnectionStatus.none,
      );
    });

    testWidgets('can be lifted from the menu too', (tester) async {
      network.states['user-2'] = const ConnectionStanding(
        NetworkConnectionStatus.none,
        blocked: true,
      );
      await openProfile(tester, 'defne.kaya');

      await openMenu(tester);
      expect(find.text('Engelle'), findsNothing);
      await tester.tap(
        find.widgetWithText(PopupMenuItem<void>, 'Engeli kaldır'),
      );
      await tester.pumpAndSettle();

      expect(network.unblocked, ['user-2']);
    });

    testWidgets('says so when it could not be saved', (tester) async {
      await openProfile(tester, 'defne.kaya');
      network.error = const NetworkFailure(offline: true);

      await openMenu(tester);
      await tester.tap(find.text('Engelle'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Engelle'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('İşlem tamamlanamadı. Tekrar dene.'), findsOneWidget);
    });

    testWidgets('is not offered for a user who was not found', (tester) async {
      await openProfile(tester, 'nobody');

      expect(find.byTooltip('Diğer seçenekler'), findsNothing);
    });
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
