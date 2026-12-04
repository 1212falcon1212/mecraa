import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mecraa/app.dart';
import 'package:mecraa/core/theme/app_theme.dart';
import 'package:mecraa/features/auth/data/auth_repository.dart';
import 'package:mecraa/features/auth/data/session_store.dart';
import 'package:mecraa/features/health/data/health_repository.dart';
import 'package:mecraa/features/location/data/district_repository.dart';
import 'package:mecraa/features/location/data/location_service.dart';
import 'package:mecraa/features/location/domain/district.dart';
import 'package:mecraa/features/location/domain/location_failure.dart';
import 'package:mecraa/features/posts/data/post_repository.dart';
import 'package:mecraa/features/profile/data/profile_repository.dart';

import 'package:mecraa/features/feed/presentation/home_screen.dart';

import '../../support/fakes.dart';

const _fix = LocationFix(latitude: 40.9927, longitude: 29.0237);

void main() {
  late InMemorySessionStore store;
  late FakeLocationService location;
  late FakeDistrictRepository districts;

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...socialOverrides(),
          sessionStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
          healthRepositoryProvider.overrideWithValue(FakeHealthRepository()),
          locationServiceProvider.overrideWithValue(location),
          districtRepositoryProvider.overrideWithValue(districts),
          postRepositoryProvider.overrideWithValue(FakePostRepository()),
          profileRepositoryProvider.overrideWithValue(
            FakeProfileRepository(store),
          ),
        ],
        child: const MecraaApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> useLocation(WidgetTester tester) async {
    await tester.tap(find.text('Konumumu kullan'));
    await tester.pumpAndSettle();
  }

  setUp(() {
    store = InMemorySessionStore(newUserSession);
    location = FakeLocationService(_fix);
    districts = FakeDistrictRepository();
  });

  group('location screen', () {
    testWidgets('a signed-in user without a district lands on it', (
      tester,
    ) async {
      await pumpApp(tester);

      expect(find.text('Hangi ilçedesin?'), findsOneWidget);
      expect(find.text('Profili düzenle'), findsNothing);
      expect(
        find.text('İlçe sınırları © OpenStreetMap katkıcıları'),
        findsOneWidget,
      );
      // Nothing is read before the user asks for it.
      expect(location.askedPermission, isEmpty);
    });

    testWidgets('finds the district, then continues into the app', (
      tester,
    ) async {
      await pumpApp(tester);
      await useLocation(tester);

      expect(location.askedPermission, [true]);
      expect(districts.positions, [(40.9927, 29.0237)]);
      expect(find.text('İlçen: Kadıköy'), findsOneWidget);
      expect(find.textContaining('Kadıköy, İstanbul.'), findsOneWidget);
      // Not applied until confirmed.
      expect(store.session?.user.district, isNull);

      await tester.tap(find.text('Devam et'));
      await tester.pumpAndSettle();

      // A new user sets up a profile next.
      expect(find.text('Profilini oluştur'), findsOneWidget);
      expect(store.session?.user.district?.id, kadikoy.id);
      expect(store.session?.tokens.accessToken, 'access-1');
    });

    testWidgets('shows progress while the district is being found', (
      tester,
    ) async {
      final pending = Completer<LocationResult>();
      location.onCurrentPosition = () => pending.future;
      await pumpApp(tester);
      await tester.tap(find.text('Konumumu kullan'));
      await tester.pump();

      expect(find.text('İlçen bulunuyor…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      pending.complete(_fix);
      await tester.pumpAndSettle();
      expect(find.text('İlçen: Kadıköy'), findsOneWidget);
    });

    testWidgets('permission denied: explains and lets the user retry', (
      tester,
    ) async {
      location.result = const LocationDenied();
      await pumpApp(tester);
      await useLocation(tester);

      expect(find.textContaining('Konum izni verilmedi.'), findsOneWidget);
      expect(districts.positions, isEmpty);

      location.result = _fix;
      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();

      expect(find.text('İlçen: Kadıköy'), findsOneWidget);
    });

    testWidgets('permission denied for good: offers the app settings', (
      tester,
    ) async {
      location.result = const LocationDeniedForever();
      await pumpApp(tester);
      await useLocation(tester);

      expect(find.textContaining('Konum izni kapalı.'), findsOneWidget);
      expect(find.text('Tekrar dene'), findsNothing);

      await tester.tap(find.text('Ayarları aç'));
      await tester.pump();
      expect(location.appSettingsOpened, 1);
      expect(location.locationSettingsOpened, 0);
    });

    testWidgets('retries without prompting after returning from settings', (
      tester,
    ) async {
      location.result = const LocationDeniedForever();
      await pumpApp(tester);
      await useLocation(tester);

      location.result = _fix;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(location.askedPermission, [true, false]);
      expect(find.text('İlçen: Kadıköy'), findsOneWidget);
    });

    testWidgets('location services off: offers the location settings', (
      tester,
    ) async {
      location.result = const LocationServiceOff();
      await pumpApp(tester);
      await useLocation(tester);

      expect(
        find.textContaining('Cihazının konum servisi kapalı.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Ayarları aç'));
      await tester.pump();
      expect(location.locationSettingsOpened, 1);
      expect(location.appSettingsOpened, 0);
    });

    testWidgets('no position in time: explains and lets the user retry', (
      tester,
    ) async {
      location.result = const LocationUnavailable();
      await pumpApp(tester);
      await useLocation(tester);

      expect(find.textContaining('Konumun alınamadı.'), findsOneWidget);
      expect(find.text('Tekrar dene'), findsOneWidget);
    });

    testWidgets('position outside every district: points to manual choice', (
      tester,
    ) async {
      districts.onSetFromPosition = (_, _) =>
          throw const LocationFailure(LocationFailureCode.unsupported);
      await pumpApp(tester);
      await useLocation(tester);

      expect(
        find.textContaining('hizmet verdiği bir ilçede değil'),
        findsOneWidget,
      );
      expect(find.text('İlçemi kendim seçeyim'), findsOneWidget);
      expect(store.session?.user.district, isNull);
    });

    testWidgets('API unreachable: explains and lets the user retry', (
      tester,
    ) async {
      districts.onSetFromPosition = (_, _) =>
          throw const LocationFailure(LocationFailureCode.network);
      await pumpApp(tester);
      await useLocation(tester);

      expect(find.textContaining('Sunucuya ulaşılamadı.'), findsOneWidget);
      expect(find.text('Tekrar dene'), findsOneWidget);
    });

    testWidgets('renders in the dark theme', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await pumpApp(tester);

      final context = tester.element(find.text('Hangi ilçedesin?'));
      expect(Theme.of(context).colorScheme, AppTheme.dark.colorScheme);
    });
  });

  group('picking a district by hand', () {
    Future<void> openPicker(WidgetTester tester) async {
      await pumpApp(tester);
      await tester.tap(find.text('İlçemi kendim seçeyim'));
      await tester.pumpAndSettle();
    }

    testWidgets('province, then district, then into the app', (tester) async {
      await openPicker(tester);

      expect(find.text('İl seç'), findsOneWidget);
      await tester.tap(find.text('İstanbul'));
      await tester.pumpAndSettle();

      expect(find.text('İstanbul: ilçe seç'), findsOneWidget);
      await tester.tap(find.text('Üsküdar'));
      await tester.pumpAndSettle();

      expect(districts.manualIds, [uskudar.id]);
      expect(find.text('Profilini oluştur'), findsOneWidget);
      expect(store.session?.user.district?.id, uskudar.id);
      // The device position was never read.
      expect(location.askedPermission, isEmpty);
    });

    testWidgets('back from the districts returns to the provinces', (
      tester,
    ) async {
      await openPicker(tester);
      await tester.tap(find.text('İstanbul'));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('İl seç'), findsOneWidget);
      expect(find.text('Ankara'), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Hangi ilçedesin?'), findsOneWidget);
    });

    testWidgets('a list that fails to load can be retried', (tester) async {
      var shouldFail = true;
      districts.onProvinces = () async {
        if (shouldFail) {
          throw const LocationFailure(LocationFailureCode.network);
        }
        return const [Province(code: 34, name: 'İstanbul')];
      };
      await openPicker(tester);

      expect(find.text('Liste yüklenemedi.'), findsOneWidget);

      shouldFail = false;
      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();
      expect(find.text('İstanbul'), findsOneWidget);
    });

    testWidgets('a failed save keeps the user on the list', (tester) async {
      districts.onSetManually = (_) =>
          throw const LocationFailure(LocationFailureCode.network);
      await openPicker(tester);
      await tester.tap(find.text('İstanbul'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kadıköy'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Sunucuya ulaşılamadı.'), findsOneWidget);
      expect(find.text('İstanbul: ilçe seç'), findsOneWidget);
      expect(store.session?.user.district, isNull);
    });
  });

  group('keeping the district current', () {
    setUp(() => store = InMemorySessionStore(testSession));

    testWidgets('updates the district at startup without prompting', (
      tester,
    ) async {
      districts.onSetFromPosition = (_, _) async => uskudar;
      await pumpApp(tester);

      expect(location.askedPermission, [false]);
      expect(find.text('Üsküdar, İstanbul'), findsOneWidget);
      expect(store.session?.user.district?.id, uskudar.id);
    });

    testWidgets('does not refresh again right after coming back', (
      tester,
    ) async {
      await pumpApp(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(districts.positions, hasLength(1));
    });

    testWidgets('keeps the district when permission is missing', (
      tester,
    ) async {
      location.result = const LocationDenied();
      await pumpApp(tester);

      expect(districts.positions, isEmpty);
      expect(find.text('Kadıköy, İstanbul'), findsOneWidget);
    });

    testWidgets('keeps the district when the refresh fails', (tester) async {
      districts.onSetFromPosition = (_, _) =>
          throw const LocationFailure(LocationFailureCode.unsupported);
      await pumpApp(tester);

      expect(find.text('Kadıköy, İstanbul'), findsOneWidget);
      expect(find.byType(HomeScreen), findsOneWidget);
    });
  });
}
