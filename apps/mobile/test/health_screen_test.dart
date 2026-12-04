import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mecraa/app.dart';
import 'package:mecraa/features/auth/data/session_store.dart';
import 'package:mecraa/features/health/data/health_repository.dart';
import 'package:mecraa/features/health/domain/health_status.dart';
import 'package:mecraa/features/location/data/location_service.dart';
import 'package:mecraa/features/posts/data/post_repository.dart';
import 'package:mecraa/features/profile/data/profile_repository.dart';

import 'support/fakes.dart';
import 'support/navigation.dart';

class _FakeHealthRepository implements HealthRepository {
  _FakeHealthRepository(this._fetch);

  final Future<HealthStatus> Function() _fetch;
  int calls = 0;

  @override
  Future<HealthStatus> fetch() {
    calls++;
    return _fetch();
  }
}

/// Opens the developer screen, which sits behind sign-in in the profile
/// menu. The last frames are pumped by hand because the screen may show a
/// spinner that never settles.
Future<void> _pumpApp(WidgetTester tester, HealthRepository repository) async {
  final store = InMemorySessionStore(testSession);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...socialOverrides(),
        sessionStoreProvider.overrideWithValue(store),
        healthRepositoryProvider.overrideWithValue(repository),
        locationServiceProvider.overrideWithValue(FakeLocationService()),
        postRepositoryProvider.overrideWithValue(FakePostRepository()),
        profileRepositoryProvider.overrideWithValue(
          FakeProfileRepository(store),
        ),
      ],
      child: const MecraaApp(),
    ),
  );
  await tester.pumpAndSettle();
  await showMyProfileIfHome(tester);
  await tester.tap(find.byTooltip('Menü'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Geliştirici ekranı'));
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('shows a progress indicator while the check is running', (
    tester,
  ) async {
    final pending = Completer<HealthStatus>();
    await _pumpApp(tester, _FakeHealthRepository(() => pending.future));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Sunucu kontrol ediliyor…'), findsOneWidget);
  });

  testWidgets('shows the healthy state returned by the API', (tester) async {
    await _pumpApp(
      tester,
      _FakeHealthRepository(
        () async => const HealthStatus(isOk: true, isDatabaseUp: true),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sunucu çalışıyor'), findsOneWidget);
    expect(find.text('Veritabanı bağlantısı: çalışıyor'), findsOneWidget);
  });

  testWidgets('shows the degraded state when the database is down', (
    tester,
  ) async {
    await _pumpApp(
      tester,
      _FakeHealthRepository(
        () async => const HealthStatus(isOk: false, isDatabaseUp: false),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sunucu hizmet veremiyor'), findsOneWidget);
    expect(find.text('Veritabanı bağlantısı: kapalı'), findsOneWidget);
  });

  testWidgets('shows an error and retries on demand', (tester) async {
    var shouldFail = true;
    final repository = _FakeHealthRepository(() async {
      if (shouldFail) throw Exception('connection refused');
      return const HealthStatus(isOk: true, isDatabaseUp: true);
    });
    await _pumpApp(tester, repository);
    await tester.pumpAndSettle();

    expect(find.text('Sunucuya ulaşılamadı'), findsOneWidget);
    expect(repository.calls, 1);

    shouldFail = false;
    await tester.tap(find.text('Yeniden dene'));
    await tester.pumpAndSettle();

    expect(find.text('Sunucu çalışıyor'), findsOneWidget);
    expect(repository.calls, 2);
  });
}
