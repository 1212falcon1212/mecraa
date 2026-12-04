import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mecraa/app.dart';
import 'package:mecraa/core/theme/app_theme.dart';
import 'package:mecraa/features/auth/data/auth_repository.dart';
import 'package:mecraa/features/auth/data/session_store.dart';
import 'package:mecraa/features/auth/domain/auth_failure.dart';
import 'package:mecraa/features/auth/domain/auth_models.dart';
import 'package:mecraa/features/feed/presentation/home_screen.dart';
import 'package:mecraa/features/health/data/health_repository.dart';
import 'package:mecraa/features/location/data/location_service.dart';
import 'package:mecraa/features/posts/data/post_repository.dart';
import 'package:mecraa/features/profile/data/profile_repository.dart';

import '../../support/fakes.dart';
import '../../support/navigation.dart';

void main() {
  late InMemorySessionStore store;
  late FakeAuthRepository auth;

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...socialOverrides(),
          sessionStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(auth),
          healthRepositoryProvider.overrideWithValue(FakeHealthRepository()),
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
  }

  Future<void> enterPhone(WidgetTester tester, String phone) async {
    await tester.enterText(find.byType(TextField), phone);
    await tester.tap(find.text('Kod gönder'));
    await tester.pumpAndSettle();
  }

  setUp(() {
    store = InMemorySessionStore();
    auth = FakeAuthRepository();
  });

  group('startup', () {
    testWidgets('signed out: opens the phone screen', (tester) async {
      await pumpApp(tester);

      expect(find.text('Telefon numaranla devam et'), findsOneWidget);
      expect(find.text('Profili düzenle'), findsNothing);
    });

    testWidgets('stored session: opens the app without signing in', (
      tester,
    ) async {
      store.session = testSession;
      await pumpApp(tester);

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('Kadıköy, İstanbul'), findsOneWidget);
      expect(auth.requestedPhones, isEmpty);
    });
  });

  group('phone screen', () {
    testWidgets('rejects an invalid number without calling the API', (
      tester,
    ) async {
      await pumpApp(tester);
      await enterPhone(tester, '532 123');

      expect(
        find.text('Geçerli bir cep telefonu numarası gir.'),
        findsOneWidget,
      );
      expect(auth.requestedPhones, isEmpty);
    });

    testWidgets('formats the number and sends it in E.164', (tester) async {
      await pumpApp(tester);
      await enterPhone(tester, '05321234567');

      expect(auth.requestedPhones, ['+905321234567']);
      expect(find.text('Doğrulama kodunu gir'), findsOneWidget);
      expect(
        find.text(
          '+90 532 123 45 67 numarasına gönderdiğimiz 6 haneli kodu gir.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('shows progress and blocks a second request while sending', (
      tester,
    ) async {
      final pending = Completer<OtpChallenge>();
      auth.onRequestOtp = (_) => pending.future;
      await pumpApp(tester);

      await tester.enterText(find.byType(TextField), '5321234567');
      await tester.tap(find.text('Kod gönder'));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Kod gönder'), findsNothing);
      expect(auth.requestedPhones, hasLength(1));

      pending.complete(
        const OtpChallenge(phone: '+905321234567', resendInSeconds: 60),
      );
      await tester.pumpAndSettle();
      expect(find.text('Doğrulama kodunu gir'), findsOneWidget);
    });

    testWidgets('explains rate limiting and network failures', (tester) async {
      await pumpApp(tester);

      auth.onRequestOtp = (_) =>
          Future.error(const AuthFailure(AuthFailureCode.rateLimited));
      await enterPhone(tester, '5321234567');
      expect(
        find.text(
          'Bu numara için çok fazla kod istendi. Daha sonra tekrar dene.',
        ),
        findsOneWidget,
      );

      auth.onRequestOtp = (_) =>
          Future.error(const AuthFailure(AuthFailureCode.network));
      await tester.tap(find.text('Kod gönder'));
      await tester.pumpAndSettle();
      expect(
        find.text('Sunucuya ulaşılamadı. Bağlantını kontrol edip tekrar dene.'),
        findsOneWidget,
      );
      expect(find.text('Telefon numaranla devam et'), findsOneWidget);
    });

    testWidgets('goes on to the code screen when a code was sent moments ago', (
      tester,
    ) async {
      auth.onRequestOtp = (_) => Future.error(
        const AuthFailure(AuthFailureCode.resendTooSoon, retryAfterSeconds: 45),
      );
      await pumpApp(tester);
      await enterPhone(tester, '5321234567');

      expect(find.text('Doğrulama kodunu gir'), findsOneWidget);
      expect(find.text('Yeniden gönder (0:45)'), findsOneWidget);
    });
  });

  group('code screen', () {
    Future<void> openCodeScreen(WidgetTester tester) async {
      await pumpApp(tester);
      await enterPhone(tester, '5321234567');
    }

    testWidgets('verifies automatically at six digits and signs in', (
      tester,
    ) async {
      await openCodeScreen(tester);

      await tester.enterText(find.byType(TextField), '12345');
      await tester.pump();
      expect(auth.verifiedCodes, isEmpty);

      await tester.enterText(find.byType(TextField), '123456');
      await tester.pumpAndSettle();

      expect(auth.verifiedCodes, ['123456']);
      expect(store.session?.tokens.refreshToken, 'refresh-1');
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('Doğrulama kodunu gir'), findsNothing);
    });

    testWidgets('wrong code: clears the field and shows attempts left', (
      tester,
    ) async {
      auth.onVerifyOtp = (_, _) => Future.error(
        const AuthFailure(AuthFailureCode.codeInvalid, attemptsLeft: 4),
      );
      await openCodeScreen(tester);

      await tester.enterText(find.byType(TextField), '000000');
      await tester.pumpAndSettle();

      expect(find.text('Kod hatalı. 4 deneme hakkın kaldı.'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        isEmpty,
      );
      expect(store.session, isNull);
      expect(find.text('Doğrulama kodunu gir'), findsOneWidget);
    });

    testWidgets('explains expired and locked codes', (tester) async {
      await openCodeScreen(tester);

      auth.onVerifyOtp = (_, _) =>
          Future.error(const AuthFailure(AuthFailureCode.codeExpired));
      await tester.enterText(find.byType(TextField), '111111');
      await tester.pumpAndSettle();
      expect(
        find.text('Kodun süresi doldu. Yeni bir kod iste.'),
        findsOneWidget,
      );

      auth.onVerifyOtp = (_, _) =>
          Future.error(const AuthFailure(AuthFailureCode.attemptsExceeded));
      await tester.enterText(find.byType(TextField), '222222');
      await tester.pumpAndSettle();
      expect(
        find.text('Çok fazla hatalı deneme yapıldı. Yeni bir kod iste.'),
        findsOneWidget,
      );
    });

    testWidgets(
      'resend is locked during the countdown, then sends a new code',
      (tester) async {
        await openCodeScreen(tester);

        expect(find.text('Yeniden gönder (1:00)'), findsOneWidget);
        await tester.tap(find.text('Yeniden gönder (1:00)'));
        await tester.pump();
        expect(auth.requestedPhones, hasLength(1));

        await tester.pump(const Duration(seconds: 30));
        expect(find.text('Yeniden gönder (0:30)'), findsOneWidget);

        await tester.pump(const Duration(seconds: 30));
        await tester.tap(find.text('Kodu yeniden gönder'));
        await tester.pumpAndSettle();

        expect(auth.requestedPhones, ['+905321234567', '+905321234567']);
        expect(find.text('Yeni kod gönderildi.'), findsOneWidget);
        expect(find.text('Yeniden gönder (1:00)'), findsOneWidget);
      },
    );

    testWidgets('change number returns to the phone screen', (tester) async {
      await openCodeScreen(tester);

      await tester.tap(find.text('Numarayı değiştir'));
      await tester.pumpAndSettle();

      expect(find.text('Telefon numaranla devam et'), findsOneWidget);
    });
  });

  group('sign out', () {
    testWidgets('clears the session and returns to the phone screen', (
      tester,
    ) async {
      store.session = testSession;
      await pumpApp(tester);
      await showMyProfileIfHome(tester);

      await tester.tap(find.byTooltip('Menü'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Çıkış yap'));
      await tester.pumpAndSettle();

      expect(auth.logoutCalls, 1);
      expect(store.session, isNull);
      expect(find.text('Telefon numaranla devam et'), findsOneWidget);
    });

    testWidgets('still signs out locally when the API is unreachable', (
      tester,
    ) async {
      store.session = testSession;
      auth.onLogout = () => Future.error(Exception('offline'));
      await pumpApp(tester);
      await showMyProfileIfHome(tester);

      await tester.tap(find.byTooltip('Menü'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Çıkış yap'));
      await tester.pumpAndSettle();

      expect(store.session, isNull);
      expect(find.text('Telefon numaranla devam et'), findsOneWidget);
    });
  });

  testWidgets('sign-in screens render in the dark theme', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await pumpApp(tester);

    expect(
      Theme.of(tester.element(find.byType(TextField))).colorScheme,
      AppTheme.dark.colorScheme,
    );
    await enterPhone(tester, '5321234567');
    expect(find.text('Doğrulama kodunu gir'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
