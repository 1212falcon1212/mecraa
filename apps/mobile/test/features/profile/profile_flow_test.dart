import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mecraa/app.dart';
import 'package:mecraa/core/media/media_image.dart';
import 'package:mecraa/core/media/photo_picker.dart';
import 'package:mecraa/core/theme/app_theme.dart';
import 'package:mecraa/core/widgets/card_avatar.dart';
import 'package:mecraa/features/auth/data/auth_repository.dart';
import 'package:mecraa/features/auth/data/session_store.dart';
import 'package:mecraa/features/auth/domain/auth_failure.dart';
import 'package:mecraa/features/auth/domain/auth_models.dart';
import 'package:mecraa/features/feed/presentation/home_screen.dart';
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
  late FakeAuthRepository auth;
  late FakePhotoPicker picker;

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...socialOverrides(),
          sessionStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(auth),
          healthRepositoryProvider.overrideWithValue(FakeHealthRepository()),
          locationServiceProvider.overrideWithValue(FakeLocationService()),
          districtRepositoryProvider.overrideWithValue(
            FakeDistrictRepository(),
          ),
          postRepositoryProvider.overrideWithValue(FakePostRepository()),
          profileRepositoryProvider.overrideWithValue(profiles),
          photoPickerProvider.overrideWithValue(picker),
          mediaImageResolverProvider.overrideWithValue(
            (url) => MemoryImage(tinyPng),
          ),
        ],
        child: const MecraaApp(),
      ),
    );
    await tester.pumpAndSettle();
    await showMyProfileIfHome(tester);
  }

  Finder field(String label) => find.widgetWithText(TextField, label);

  /// The form scrolls; the save button can be below the fold.
  Future<void> submit(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
  }

  void useStore(StoredSession session) {
    store = InMemorySessionStore(session);
    profiles = FakeProfileRepository(store);
  }

  setUp(() {
    auth = FakeAuthRepository();
    picker = FakePhotoPicker();
    useStore(testSession);
  });

  group('profile setup', () {
    setUp(() => useStore(profilelessSession));

    /// The e-mail address and password registration also asks for.
    Future<void> enterAccount(
      WidgetTester tester, {
      String email = 'sahin@example.com',
      String password = 'correct-horse',
    }) async {
      await tester.enterText(field('E-posta'), email);
      await tester.enterText(field('Şifre'), password);
    }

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

      await submit(tester, 'Devam et');
      await tester.pumpAndSettle();

      expect(profiles.updates, isEmpty);
      expect(find.text('Profilini oluştur'), findsOneWidget);
    });

    testWidgets('requires a display name', (tester) async {
      await pumpApp(tester);

      await tester.enterText(field('Kullanıcı adı'), 'sahin.k');
      await tester.pumpAndSettle();
      await submit(tester, 'Devam et');
      await tester.pumpAndSettle();

      expect(find.text('Adını yaz.'), findsOneWidget);
      expect(profiles.updates, isEmpty);
    });

    testWidgets('saves and continues to the profile', (tester) async {
      await pumpApp(tester);

      await tester.enterText(field('Kullanıcı adı'), 'sahin.k');
      await tester.enterText(field('Ad'), '  Şahin   Kaya ');
      await enterAccount(tester, email: ' Sahin@Example.com');
      await tester.pumpAndSettle();
      await submit(tester, 'Devam et');
      await tester.pumpAndSettle();
      // Setting up the profile opens the app; the profile is one tap away.
      expect(find.byType(HomeScreen), findsOneWidget);
      await showMyProfileIfHome(tester);

      expect(profiles.updates, [
        (username: 'sahin.k', displayName: 'Şahin Kaya', bio: ''),
      ]);
      expect(profiles.emailUpdates, ['sahin@example.com']);
      expect(auth.passwordsSet, ['correct-horse']);
      expect(store.session?.user.isComplete, isTrue);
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
      await enterAccount(tester);
      await tester.pumpAndSettle();
      await submit(tester, 'Devam et');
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
      await enterAccount(tester);
      await tester.pumpAndSettle();
      await submit(tester, 'Devam et');
      await tester.pumpAndSettle();

      expect(find.textContaining('Sunucuya ulaşılamadı.'), findsOneWidget);
      expect(find.text('sahin.k'), findsOneWidget);
    });

    testWidgets('requires an e-mail address and a password of eight', (
      tester,
    ) async {
      await pumpApp(tester);

      await tester.enterText(field('Kullanıcı adı'), 'sahin.k');
      await tester.enterText(field('Ad'), 'Şahin');
      await enterAccount(tester, email: 'sahin@example', password: 'short');
      await tester.pumpAndSettle();
      await submit(tester, 'Devam et');
      await tester.pumpAndSettle();

      expect(find.text('Geçerli bir e-posta adresi gir.'), findsOneWidget);
      expect(find.text('Şifre en az 8 karakter olmalı.'), findsOneWidget);
      expect(profiles.updates, isEmpty);
      expect(auth.passwordsSet, isEmpty);
    });

    testWidgets('an e-mail address in use is reported on the field', (
      tester,
    ) async {
      profiles.takenEmail = 'defne@example.com';
      await pumpApp(tester);

      await tester.enterText(field('Kullanıcı adı'), 'sahin.k');
      await tester.enterText(field('Ad'), 'Şahin');
      await enterAccount(tester, email: 'defne@example.com');
      await tester.pumpAndSettle();
      await submit(tester, 'Devam et');
      await tester.pumpAndSettle();

      expect(find.text('Bu e-posta adresi kullanılıyor.'), findsOneWidget);
      expect(auth.passwordsSet, isEmpty);
      expect(find.text('Profilini oluştur'), findsOneWidget);
    });

    testWidgets('a password that could not be set keeps the saved profile', (
      tester,
    ) async {
      auth.setPasswordError = const AuthFailure(AuthFailureCode.network);
      await pumpApp(tester);

      await tester.enterText(field('Kullanıcı adı'), 'sahin.k');
      await tester.enterText(field('Ad'), 'Şahin');
      await enterAccount(tester);
      await tester.pumpAndSettle();
      await submit(tester, 'Devam et');
      await tester.pumpAndSettle();

      expect(find.textContaining('Sunucuya ulaşılamadı.'), findsOneWidget);
      expect(find.text('Profilini oluştur'), findsOneWidget);
      expect(store.session?.user.username, 'sahin.k');
      expect(store.session?.user.email, 'sahin@example.com');
      expect(store.session?.user.hasPassword, isFalse);
    });

    testWidgets(
      'an account from before passwords fills in only what it lacks',
      (tester) async {
        useStore(
          const StoredSession(
            tokens: AuthTokens(
              accessToken: 'access-1',
              refreshToken: 'refresh-1',
            ),
            user: AuthUser(
              id: 'user-1',
              phone: '+905321234567',
              accountType: 'individual',
              username: 'sahin.k',
              displayName: 'Şahin Kaya',
              district: kadikoy,
            ),
          ),
        );
        await pumpApp(tester);

        expect(find.text('Profilini oluştur'), findsOneWidget);
        expect(find.widgetWithText(TextField, 'sahin.k'), findsOneWidget);
        expect(find.widgetWithText(TextField, 'Şahin Kaya'), findsOneWidget);

        await enterAccount(tester);
        await tester.pumpAndSettle();
        await submit(tester, 'Devam et');
        await tester.pumpAndSettle();

        expect(profiles.updates.single.username, isNull);
        expect(profiles.emailUpdates, ['sahin@example.com']);
        expect(auth.passwordsSet, ['correct-horse']);
        expect(find.byType(HomeScreen), findsOneWidget);
      },
    );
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

      final avatar = tester.widget<CardAvatar>(
        find.byWidgetPredicate(
          (widget) =>
              widget is CardAvatar && widget.size == CardAvatarSize.profile,
        ),
      );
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

      // The tabs sit below the story section, past the first screenful.
      await tester.ensureVisible(find.byIcon(Icons.play_circle_outline));
      await tester.pumpAndSettle();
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
        find.text('Profili düzenle'),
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
          email: 'sahin@example.com',
          hasPassword: true,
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
      expect(find.text("Mecraa'ya giriş yap"), findsOneWidget);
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

      expect(
        find.widgetWithText(TextField, 'sahin@example.com'),
        findsOneWidget,
      );
      // The password is not changed here.
      expect(field('Şifre'), findsNothing);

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
      await submit(tester, 'Kaydet');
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
      await submit(tester, 'Kaydet');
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
      await submit(tester, 'Kaydet');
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
  group('profile photo', () {
    const withPhoto = StoredSession(
      tokens: AuthTokens(accessToken: 'access-1', refreshToken: 'refresh-1'),
      user: AuthUser(
        id: 'user-1',
        phone: '+905321234567',
        accountType: 'individual',
        email: 'sahin@example.com',
        hasPassword: true,
        username: 'sahin.k',
        displayName: 'Şahin Kaya',
        avatarUrl: 'https://media.test/old.jpg',
        district: kadikoy,
      ),
    );

    Future<void> openEditor(WidgetTester tester) async {
      await pumpApp(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Profili düzenle'));
      await tester.pumpAndSettle();
    }

    Future<void> choose(
      WidgetTester tester,
      String button,
      String option,
    ) async {
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
      await tester.tap(find.text(option));
      await tester.pumpAndSettle();
    }

    bool heroHasPhoto(WidgetTester tester) => tester
        .widgetList<CardAvatar>(find.byType(CardAvatar))
        .any(
          (avatar) =>
              avatar.size == CardAvatarSize.profile && avatar.image != null,
        );

    testWidgets('uploads a photo from the gallery and shows it', (
      tester,
    ) async {
      await openEditor(tester);
      expect(heroHasPhoto(tester), isFalse);

      await choose(tester, 'Fotoğraf ekle', 'Galeriden seç');

      expect(picker.sources, [PhotoSource.gallery]);
      expect(profiles.avatarUploads, hasLength(1));
      expect(find.text('Fotoğrafı değiştir'), findsOneWidget);
      expect(heroHasPhoto(tester), isTrue);
      expect(store.session!.user.avatarUrl, 'https://media.test/avatar-1.jpg');

      // Nothing was typed, so the editor closes without asking, and the
      // profile shows the photo too.
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Değişiklikler kaydedilmedi'), findsNothing);
      expect(heroHasPhoto(tester), isTrue);
    });

    testWidgets('takes a photo with the camera', (tester) async {
      await openEditor(tester);

      await choose(tester, 'Fotoğraf ekle', 'Fotoğraf çek');

      expect(picker.sources, [PhotoSource.camera]);
      expect(profiles.avatarUploads, hasLength(1));
    });

    testWidgets('offers removal only when there is a photo', (tester) async {
      await openEditor(tester);

      await tester.tap(find.text('Fotoğraf ekle'));
      await tester.pumpAndSettle();

      expect(find.text('Galeriden seç'), findsOneWidget);
      expect(find.text('Fotoğrafı kaldır'), findsNothing);
    });

    testWidgets('removes the photo', (tester) async {
      useStore(withPhoto);
      await openEditor(tester);
      expect(heroHasPhoto(tester), isTrue);

      await choose(tester, 'Fotoğrafı değiştir', 'Fotoğrafı kaldır');

      expect(profiles.avatarRemovals, 1);
      expect(find.text('Fotoğraf ekle'), findsOneWidget);
      expect(heroHasPhoto(tester), isFalse);
      expect(store.session!.user.avatarUrl, isNull);
    });

    testWidgets('backing out of the picker changes nothing', (tester) async {
      picker.result = null;
      await openEditor(tester);

      await choose(tester, 'Fotoğraf ekle', 'Galeriden seç');

      expect(profiles.avatarUploads, isEmpty);
      expect(find.text('Fotoğraf ekle'), findsOneWidget);
    });

    testWidgets('explains a rejected photo and keeps the current one', (
      tester,
    ) async {
      useStore(withPhoto);
      profiles.avatarError = const ProfileFailure(
        ProfileFailureCode.photoUnsupported,
      );
      await openEditor(tester);

      await choose(tester, 'Fotoğrafı değiştir', 'Galeriden seç');

      expect(find.textContaining('Bu dosya desteklenmiyor'), findsOneWidget);
      expect(heroHasPhoto(tester), isTrue);
      expect(store.session!.user.avatarUrl, 'https://media.test/old.jpg');
    });

    testWidgets('explains missing access to the photos', (tester) async {
      picker.error = const PhotoPickFailure(PhotoPickFailureCode.denied);
      await openEditor(tester);

      await choose(tester, 'Fotoğraf ekle', 'Galeriden seç');

      expect(find.textContaining('erişim izni yok'), findsOneWidget);
      expect(profiles.avatarUploads, isEmpty);
    });

    testWidgets('can be added while setting up the profile', (tester) async {
      useStore(profilelessSession);
      await pumpApp(tester);

      await choose(tester, 'Fotoğraf ekle', 'Galeriden seç');

      expect(profiles.avatarUploads, hasLength(1));
      // Still on the setup screen: a photo alone does not finish it.
      expect(find.text('Profilini oluştur'), findsOneWidget);
      expect(find.text('Fotoğrafı değiştir'), findsOneWidget);
    });
  });
}
