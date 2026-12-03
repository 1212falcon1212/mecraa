import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mecraa/app.dart';
import 'package:mecraa/core/theme/app_theme.dart';
import 'package:mecraa/core/widgets/card_avatar.dart';
import 'package:mecraa/features/auth/data/auth_repository.dart';
import 'package:mecraa/features/auth/data/session_store.dart';
import 'package:mecraa/features/auth/domain/auth_models.dart';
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
  late FakeAuthRepository auth;

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(auth),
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

  Finder field(String label) => find.widgetWithText(TextField, label);

  void useStore(StoredSession session) {
    store = InMemorySessionStore(session);
    profiles = FakeProfileRepository(store);
  }

  setUp(() {
    auth = FakeAuthRepository();
    useStore(testSession);
  });

  group('profile setup', () {
    setUp(() => useStore(profilelessSession));

    testWidgets('a user without a username lands on it', (tester) async {
      await pumpApp(tester);

      expect(find.text('Profilini oluştur'), findsOneWidget);
      expect(find.text('Profili düzenle'), findsNothing);
      // The profile is not fetched before it exists.
      expect(profiles.fetchCalls, 0);
    });

    testWidgets('explains an invalid username without asking the API', (
      tester,
    ) async {
      await pumpApp(tester);

      await tester.enterText(field('Kullanıcı adı'), 'şahin');
      await tester.pumpAndSettle();

      expect(find.textContaining('Türkçe karakter olmadan'), findsOneWidget);
      expect(profiles.checkedUsernames, isEmpty);
    });

    testWidgets('checks availability once typing pauses', (tester) async {
      await pumpApp(tester);

      await tester.enterText(field('Kullanıcı adı'), 'sah');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(field('Kullanıcı adı'), 'Sahin.K');
      await tester.pumpAndSettle();

      // Only the last value, normalized.
      expect(profiles.checkedUsernames, ['sahin.k']);
      expect(find.text('Bu kullanıcı adı uygun.'), findsOneWidget);
    });

    testWidgets('shows a taken username and refuses to save it', (
      tester,
    ) async {
      profiles.onCheckUsername = (_) async => UsernameStatus.taken;
      await pumpApp(tester);

      await tester.enterText(field('Kullanıcı adı'), 'defne');
      await tester.enterText(field('Ad'), 'Defne');
      await tester.pumpAndSettle();
      expect(find.text('Bu kullanıcı adı alınmış.'), findsOneWidget);

      await tester.tap(find.text('Devam et'));
      await tester.pumpAndSettle();

      expect(profiles.updates, isEmpty);
      expect(find.text('Profilini oluştur'), findsOneWidget);
    });

    testWidgets('requires a display name', (tester) async {
      await pumpApp(tester);

      await tester.enterText(field('Kullanıcı adı'), 'sahin.k');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Devam et'));
      await tester.pumpAndSettle();

      expect(find.text('Adını yaz.'), findsOneWidget);
      expect(profiles.updates, isEmpty);
    });

    testWidgets('saves and continues to the profile', (tester) async {
      await pumpApp(tester);

      await tester.enterText(field('Kullanıcı adı'), 'sahin.k');
      await tester.enterText(field('Ad'), '  Şahin   Kaya ');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Devam et'));
      await tester.pumpAndSettle();

      expect(profiles.updates, [
        (username: 'sahin.k', displayName: 'Şahin Kaya', bio: ''),
      ]);
      expect(store.session?.user.username, 'sahin.k');
      expect(store.session?.tokens.accessToken, 'access-1');
      expect(find.text('Profilini oluştur'), findsNothing);
      expect(find.text('sahin.k'), findsOneWidget);
      expect(find.text('Şahin Kaya'), findsOneWidget);
    });

    testWidgets('a name taken in the meantime is reported on the field', (
      tester,
    ) async {
      profiles.updateError = const ProfileFailure(
        ProfileFailureCode.usernameTaken,
      );
      await pumpApp(tester);

      await tester.enterText(field('Kullanıcı adı'), 'sahin.k');
      await tester.enterText(field('Ad'), 'Şahin');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Devam et'));
      await tester.pumpAndSettle();

      expect(find.text('Bu kullanıcı adı alınmış.'), findsOneWidget);
      expect(find.text('Profilini oluştur'), findsOneWidget);
      expect(store.session?.user.username, isNull);
    });

    testWidgets('a network error keeps what was typed', (tester) async {
      profiles.updateError = const ProfileFailure(ProfileFailureCode.network);
      await pumpApp(tester);

      await tester.enterText(field('Kullanıcı adı'), 'sahin.k');
      await tester.enterText(field('Ad'), 'Şahin');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Devam et'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Sunucuya ulaşılamadı.'), findsOneWidget);
      expect(find.text('sahin.k'), findsOneWidget);
    });
  });

  group('my profile', () {
    testWidgets('shows the header, counters, name and bio', (tester) async {
      await pumpApp(tester);

      expect(find.text('sahin.k'), findsOneWidget);
      expect(find.text('Kadıköy, İstanbul'), findsOneWidget);
      expect(find.text('Şahin Kaya'), findsOneWidget);
      expect(find.text('Kadıköy sokaklarında.'), findsOneWidget);
      expect(find.text('Etkileşim Puanı'), findsOneWidget);
      expect(find.text('Gönderi'), findsOneWidget);
      expect(find.text('Network'), findsOneWidget);
      expect(find.text('0'), findsNWidgets(3));
      expect(profiles.fetchCalls, 1);

      final avatar = tester.widget<CardAvatar>(find.byType(CardAvatar));
      expect(avatar.size, CardAvatarSize.profile);
      expect(avatar.name, 'Şahin Kaya');
    });

    testWidgets('formats the counters the API returns', (tester) async {
      profiles.stats = const ProfileStats(
        engagementScore: 12400,
        postCount: 7,
        networkCount: 42,
      );
      await pumpApp(tester);

      expect(find.text('7'), findsOneWidget);
      expect(find.text('42'), findsOneWidget);
      expect(find.text('0'), findsNothing);
    });

    testWidgets('shows placeholders while the counters load', (tester) async {
      final pending = Completer<MyProfile>();
      profiles.onFetchMine = () => pending.future;
      await pumpApp(tester);

      // The session already knows who the user is.
      expect(find.text('sahin.k'), findsOneWidget);
      expect(find.text('–'), findsNWidgets(3));

      pending.complete(
        const MyProfile(user: testUser, stats: ProfileStats.zero),
      );
      await tester.pumpAndSettle();
      expect(find.text('0'), findsNWidgets(3));
    });

    testWidgets('each tab has its own empty state', (tester) async {
      await pumpApp(tester);
      expect(find.text('Henüz gönderi yok'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.play_circle_outline));
      await tester.pumpAndSettle();
      expect(find.text('Henüz video yok'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.person_pin_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Etiketlenen gönderiler'), findsOneWidget);
      expect(find.text('Henüz video yok'), findsNothing);
    });

    testWidgets('a failed load keeps the known profile and can be retried', (
      tester,
    ) async {
      var shouldFail = true;
      profiles.onFetchMine = () async {
        if (shouldFail) throw const ProfileFailure(ProfileFailureCode.network);
        return const MyProfile(user: testUser, stats: ProfileStats.zero);
      };
      await pumpApp(tester);

      expect(find.textContaining('Profil güncellenemedi'), findsOneWidget);
      expect(find.text('sahin.k'), findsOneWidget);

      shouldFail = false;
      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Profil güncellenemedi'), findsNothing);
      expect(find.text('0'), findsNWidgets(3));
    });

    testWidgets('pulling down fetches the profile again', (tester) async {
      await pumpApp(tester);

      await tester.fling(
        find.text('Henüz gönderi yok'),
        const Offset(0, 400),
        1000,
      );
      await tester.pumpAndSettle();

      expect(profiles.fetchCalls, 2);
    });

    testWidgets('changes made elsewhere reach the session', (tester) async {
      profiles.onFetchMine = () async => const MyProfile(
        user: AuthUser(
          id: 'user-1',
          phone: '+905321234567',
          accountType: 'individual',
          username: 'sahin.yeni',
          displayName: 'Şahin',
          // A district on its way out must not undo the device's own.
          district: uskudar,
        ),
        stats: ProfileStats.zero,
      );
      await pumpApp(tester);

      expect(find.text('sahin.yeni'), findsOneWidget);
      expect(store.session?.user.username, 'sahin.yeni');
      expect(store.session?.user.bio, isNull);
      expect(store.session?.user.district?.id, kadikoy.id);
    });

    testWidgets('the menu signs out', (tester) async {
      await pumpApp(tester);

      await tester.tap(find.byTooltip('Menü'));
      await tester.pumpAndSettle();
      expect(find.text('Geliştirici ekranı'), findsOneWidget);
      await tester.tap(find.text('Çıkış yap'));
      await tester.pumpAndSettle();

      expect(auth.logoutCalls, 1);
      expect(store.session, isNull);
      expect(find.text('Telefon numaranla devam et'), findsOneWidget);
    });

    testWidgets('renders in the dark theme', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await pumpApp(tester);

      final context = tester.element(find.text('Şahin Kaya'));
      expect(
        Theme.of(context).colorScheme.surface,
        AppTheme.dark.colorScheme.surface,
      );
    });
  });

  group('edit profile', () {
    Future<void> openEditor(WidgetTester tester) async {
      await pumpApp(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Profili düzenle'));
      await tester.pumpAndSettle();
    }

    testWidgets('opens with the current values', (tester) async {
      await openEditor(tester);

      expect(find.widgetWithText(TextField, 'sahin.k'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Şahin Kaya'), findsOneWidget);
      expect(
        find.widgetWithText(TextField, 'Kadıköy sokaklarında.'),
        findsOneWidget,
      );
      expect(find.text('21/150'), findsOneWidget);
      // The user's own name is not checked.
      expect(profiles.checkedUsernames, isEmpty);
    });

    testWidgets('the menu opens it too', (tester) async {
      await pumpApp(tester);
      await tester.tap(find.byTooltip('Menü'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Profili düzenle'));
      await tester.pumpAndSettle();

      expect(find.text('Kaydet'), findsOneWidget);
    });

    testWidgets('saves the changes and returns to the profile', (tester) async {
      await openEditor(tester);

      await tester.enterText(field('Ad'), 'Şahin K.');
      await tester.enterText(field('Biyografi (isteğe bağlı)'), '');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();

      // An unchanged username is not sent; an empty bio clears it.
      expect(profiles.updates, [
        (username: null, displayName: 'Şahin K.', bio: ''),
      ]);
      expect(find.text('Profil güncellendi.'), findsOneWidget);
      expect(find.text('Kaydet'), findsNothing);
      expect(find.text('Şahin K.'), findsOneWidget);
      expect(find.text('Kadıköy sokaklarında.'), findsNothing);
      expect(store.session?.user.bio, isNull);
    });

    testWidgets('a new username is checked and sent', (tester) async {
      await openEditor(tester);

      await tester.enterText(field('Kullanıcı adı'), 'sahin.kaya');
      await tester.pumpAndSettle();
      expect(profiles.checkedUsernames, ['sahin.kaya']);
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();

      expect(profiles.updates.single.username, 'sahin.kaya');
      expect(find.text('sahin.kaya'), findsOneWidget);
    });

    testWidgets('a reserved username stays on the form', (tester) async {
      profiles.updateError = const ProfileFailure(
        ProfileFailureCode.usernameReserved,
      );
      await openEditor(tester);

      await tester.enterText(field('Kullanıcı adı'), 'mecraa');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();

      expect(find.text('Bu kullanıcı adı kullanılamıyor.'), findsOneWidget);
      expect(find.text('Kaydet'), findsOneWidget);
      expect(store.session?.user.username, 'sahin.k');
    });

    testWidgets('leaves at once when nothing changed', (tester) async {
      await openEditor(tester);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(find.text('Değişiklikler kaydedilmedi'), findsNothing);
      expect(find.text('Kaydet'), findsNothing);
    });

    testWidgets('asks before dropping unsaved changes', (tester) async {
      await openEditor(tester);
      await tester.enterText(field('Ad'), 'Başka Ad');
      await tester.pumpAndSettle();

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Değişiklikler kaydedilmedi'), findsOneWidget);

      await tester.tap(find.text('Düzenlemeye devam et'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'Başka Ad'), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();

      expect(find.text('Kaydet'), findsNothing);
      expect(find.text('Şahin Kaya'), findsOneWidget);
      expect(profiles.updates, isEmpty);
    });
  });
}
