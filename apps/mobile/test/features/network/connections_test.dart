import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mecraa/app.dart';
import 'package:mecraa/core/router/app_router.dart';
import 'package:mecraa/core/widgets/connection_button.dart';
import 'package:mecraa/features/auth/data/auth_repository.dart';
import 'package:mecraa/features/auth/data/session_store.dart';
import 'package:mecraa/features/health/data/health_repository.dart';
import 'package:mecraa/features/location/data/district_repository.dart';
import 'package:mecraa/features/location/data/location_service.dart';
import 'package:mecraa/features/network/domain/connection.dart';
import 'package:mecraa/features/network/presentation/connections_screen.dart';
import 'package:mecraa/features/posts/data/post_repository.dart';
import 'package:mecraa/features/profile/data/profile_repository.dart';
import 'package:mecraa/features/profile/domain/profile.dart';
import 'package:mecraa/features/profile/presentation/user_profile_screen.dart';

import '../../support/fakes.dart';
import '../../support/navigation.dart';

const _defne = NetworkUser(
  id: 'user-2',
  username: 'defne.kaya',
  displayName: 'Defne Kaya',
);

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

  Future<void> openOwnList(WidgetTester tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Network'));
    await tester.pumpAndSettle();
  }

  Future<void> openProfile(WidgetTester tester, String username) async {
    await pumpApp(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MecraaApp)),
    );
    unawaited(
      container.read(appRouterProvider).push(AppRoutes.userProfile(username)),
    );
    await tester.pumpAndSettle();
  }

  setUp(() {
    store = InMemorySessionStore(testSession);
    profiles = FakeProfileRepository(store)
      ..stats = const ProfileStats(
        engagementScore: 0,
        postCount: 0,
        networkCount: 2,
      );
    network = FakeNetworkRepository()..people = [_defne, elif];
  });

  group('own list', () {
    testWidgets('opens from the Network counter and lists the connections', (
      tester,
    ) async {
      await openOwnList(tester);

      expect(find.byType(ConnectionsScreen), findsOneWidget);
      expect(network.listed, [(userId: testUser.id, cursor: null)]);
      expect(find.text('defne.kaya'), findsOneWidget);
      expect(find.text('Defne Kaya'), findsOneWidget);
      expect(find.text('elif.lens'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Çıkar'), findsNWidgets(2));
    });

    testWidgets('a person opens their profile', (tester) async {
      await openOwnList(tester);

      await tester.tap(find.text('defne.kaya'));
      await tester.pumpAndSettle();

      expect(find.byType(UserProfileScreen), findsOneWidget);
      expect(profiles.fetchedUsernames, ['defne.kaya']);
    });

    testWidgets('removes a connection only after asking', (tester) async {
      await openOwnList(tester);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Çıkar').first);
      await tester.pumpAndSettle();
      expect(find.text('Bağlantı kaldırılsın mı?'), findsOneWidget);
      expect(
        find.text('defne.kaya ile Network bağlantın sona erer.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();
      expect(network.disconnected, isEmpty);
      expect(find.text('defne.kaya'), findsOneWidget);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Çıkar').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kaldır'));
      await tester.pumpAndSettle();

      expect(network.disconnected, ['user-2']);
      expect(find.text('defne.kaya'), findsNothing);
      expect(find.text('elif.lens'), findsOneWidget);
      expect(find.text("defne.kaya Network'ünden çıkarıldı."), findsOneWidget);
    });

    testWidgets('the counter on the profile follows a removal', (tester) async {
      await openOwnList(tester);
      final fetchesBefore = profiles.fetchCalls;

      await tester.tap(find.widgetWithText(OutlinedButton, 'Çıkar').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kaldır'));
      await tester.pumpAndSettle();
      // The profile underneath catches up once it is in front again.
      profiles.stats = const ProfileStats(
        engagementScore: 0,
        postCount: 0,
        networkCount: 1,
      );
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(profiles.fetchCalls, greaterThan(fetchesBefore));
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('a removal that failed keeps the person and says so', (
      tester,
    ) async {
      await openOwnList(tester);
      network.error = const NetworkFailure(offline: true);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Çıkar').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kaldır'));
      await tester.pumpAndSettle();

      expect(find.text('İşlem tamamlanamadı. Tekrar dene.'), findsOneWidget);
      expect(find.text('defne.kaya'), findsOneWidget);
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Çıkar').first,
            )
            .onPressed,
        isNotNull,
      );
    });

    testWidgets('explains an empty list', (tester) async {
      network.people = [];
      await openOwnList(tester);

      expect(find.text('Henüz bağlantı yok'), findsOneWidget);
      expect(
        find.text(
          'Network isteklerin kabul edildikçe bağlantıların burada görünür.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a failed load can be retried', (tester) async {
      network.error = const NetworkFailure(offline: true);
      await openOwnList(tester);
      expect(find.text('Bağlantılar yüklenemedi.'), findsOneWidget);

      network.error = null;
      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();

      expect(find.text('defne.kaya'), findsOneWidget);
    });

    testWidgets('loads the next page near the end of the list', (tester) async {
      network
        ..pageSize = 12
        ..people = [
          for (var i = 0; i < 30; i++)
            NetworkUser(id: 'person-$i', username: 'person.$i'),
        ];
      await openOwnList(tester);
      expect(network.listed, hasLength(1));
      expect(find.text('person.29'), findsNothing);

      for (var i = 0; i < 6; i++) {
        await tester.drag(find.byType(ListView).last, const Offset(0, -600));
        await tester.pumpAndSettle();
      }

      expect(network.listed.map((call) => call.cursor), [null, '12', '24']);
      expect(find.text('person.29'), findsOneWidget);
    });
  });

  group('someone else’s list', () {
    testWidgets('opens for a connection, without a way to remove anyone', (
      tester,
    ) async {
      network
        ..states['user-2'] = const ConnectionStanding(
          NetworkConnectionStatus.connected,
        )
        ..othersPeople['user-2'] = [elif];
      await openProfile(tester, 'defne.kaya');

      await tester.tap(find.text('Network').first);
      await tester.pumpAndSettle();

      expect(find.byType(ConnectionsScreen), findsOneWidget);
      expect(network.listed, [(userId: 'user-2', cursor: null)]);
      expect(find.text('elif.lens'), findsOneWidget);
      expect(find.text('Çıkar'), findsNothing);
    });

    testWidgets('stays closed to someone who is not a connection', (
      tester,
    ) async {
      await openProfile(tester, 'defne.kaya');

      await tester.tap(find.text('Network').first);
      await tester.pumpAndSettle();

      expect(find.byType(ConnectionsScreen), findsNothing);
      expect(network.listed, isEmpty);
    });
  });
}
