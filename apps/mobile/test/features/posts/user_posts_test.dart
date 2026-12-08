import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mecraa/app.dart';
import 'package:mecraa/core/formatting/time_ago.dart';
import 'package:mecraa/core/media/media_image.dart';
import 'package:mecraa/core/router/app_router.dart';
import 'package:mecraa/core/widgets/post_card.dart';
import 'package:mecraa/features/auth/data/auth_repository.dart';
import 'package:mecraa/features/auth/data/session_store.dart';
import 'package:mecraa/features/health/data/health_repository.dart';
import 'package:mecraa/features/location/data/district_repository.dart';
import 'package:mecraa/features/location/data/location_service.dart';
import 'package:mecraa/features/posts/data/post_repository.dart';
import 'package:mecraa/features/posts/domain/post.dart';
import 'package:mecraa/features/posts/domain/post_failure.dart';
import 'package:mecraa/features/posts/presentation/post_screen.dart';
import 'package:mecraa/features/profile/data/profile_repository.dart';
import 'package:mecraa/features/profile/presentation/user_profile_screen.dart';
import 'package:mecraa/l10n/app_localizations.dart';

import '../../support/fakes.dart';
import '../../support/navigation.dart';

void main() {
  late InMemorySessionStore store;
  late FakePostRepository posts;

  Future<ProviderContainer> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...socialOverrides(),
          sessionStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
          healthRepositoryProvider.overrideWithValue(FakeHealthRepository()),
          locationServiceProvider.overrideWithValue(FakeLocationService()),
          districtRepositoryProvider.overrideWithValue(
            FakeDistrictRepository(),
          ),
          profileRepositoryProvider.overrideWithValue(
            FakeProfileRepository(store),
          ),
          postRepositoryProvider.overrideWithValue(posts),
          mediaImageResolverProvider.overrideWithValue(
            (url) => MemoryImage(tinyPng),
          ),
        ],
        child: const MecraaApp(),
      ),
    );
    await tester.pumpAndSettle();
    await showMyProfileIfHome(tester);
    return ProviderScope.containerOf(tester.element(find.byType(MecraaApp)));
  }

  Future<void> open(WidgetTester tester, String location) async {
    final container = await pumpApp(tester);
    unawaited(container.read(appRouterProvider).push(location));
    await tester.pumpAndSettle();
  }

  setUp(() {
    store = InMemorySessionStore(testSession);
    posts = FakePostRepository();
  });

  group('profile grid', () {
    testWidgets('shows my posts and marks the network-only ones', (
      tester,
    ) async {
      posts.byUser['sahin.k'] = [
        testPost('p1', type: PostType.photo, photoUrl: 'https://m.test/1.jpg'),
        testPost(
          'p2',
          text: 'Yalnızca bağlantılara',
          visibility: PostVisibility.network,
        ),
        testPost('p3', text: 'Herkese açık not'),
      ];

      await pumpApp(tester);

      expect(posts.listed.single, (username: 'sahin.k', cursor: null));
      expect(find.bySemanticsLabel('Fotoğraf gönderisi'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('Metin gönderisi: Herkese açık not')),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.group), findsOneWidget);
      expect(find.text('Henüz gönderi yok'), findsNothing);
    });

    testWidgets('shows the empty state when there are no posts', (
      tester,
    ) async {
      await pumpApp(tester);

      expect(find.text('Henüz gönderi yok'), findsOneWidget);
      expect(
        find.text('Paylaştığın fotoğraf ve yazılar burada görünecek.'),
        findsOneWidget,
      );
    });

    testWidgets('shows another user’s posts on their profile', (tester) async {
      posts.byUser['defne.kaya'] = [
        testPost(
          'd1',
          text: 'Üsküdar sabahı',
          authorId: 'user-2',
          authorUsername: 'defne.kaya',
        ),
      ];

      await open(tester, AppRoutes.userProfile('defne.kaya'));

      expect(find.byType(UserProfileScreen), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('Metin gönderisi: Üsküdar sabahı')),
        findsOneWidget,
      );
      expect(posts.listed.last.username, 'defne.kaya');
    });

    testWidgets('loads further pages on request', (tester) async {
      posts.pageSize = 3;
      posts.byUser['sahin.k'] = [
        for (var i = 1; i <= 5; i++) testPost('p$i', text: 'Not $i'),
      ];
      await pumpApp(tester);
      expect(find.bySemanticsLabel(RegExp('Not 3')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Not 4')), findsNothing);

      await tester.ensureVisible(find.text('Daha fazla göster'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Daha fazla göster'));
      await tester.pumpAndSettle();

      expect(posts.listed.last, (username: 'sahin.k', cursor: '3'));
      expect(find.bySemanticsLabel(RegExp('Not 5')), findsOneWidget);
      expect(find.text('Daha fazla göster'), findsNothing);
    });

    testWidgets('keeps loaded posts when a further page fails', (tester) async {
      posts.pageSize = 2;
      posts.byUser['sahin.k'] = [
        for (var i = 1; i <= 3; i++) testPost('p$i', text: 'Not $i'),
      ];
      await pumpApp(tester);

      posts.listError = const PostFailure(PostFailureCode.network);
      await tester.ensureVisible(find.text('Daha fazla göster'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Daha fazla göster'));
      await tester.pumpAndSettle();
      expect(find.text('Gönderiler yüklenemedi.'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Not 2')), findsOneWidget);

      posts.listError = null;
      await tester.ensureVisible(find.text('Tekrar dene'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp('Not 3')), findsOneWidget);
    });

    testWidgets('offers a retry when the first page fails', (tester) async {
      posts.listError = const PostFailure(PostFailureCode.network);
      posts.byUser['sahin.k'] = [testPost('p1', text: 'Geldi')];
      await pumpApp(tester);
      expect(find.text('Gönderiler yüklenemedi.'), findsOneWidget);

      posts.listError = null;
      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel(RegExp('Geldi')), findsOneWidget);
    });
  });

  group('post screen', () {
    testWidgets('opens a post from the grid', (tester) async {
      posts.byUser['sahin.k'] = [
        testPost(
          'p1',
          type: PostType.photo,
          photoUrl: 'https://m.test/1.jpg',
          text: 'Pazar sabahı #kahvekeyfi',
          place: montag,
          createdAt: DateTime.now().subtract(const Duration(hours: 2)),
        ),
      ];
      await pumpApp(tester);

      await tester.tap(find.bySemanticsLabel('Fotoğraf gönderisi'));
      await tester.pumpAndSettle();

      expect(find.byType(PostScreen), findsOneWidget);
      final card = tester.widget<PostCard>(find.byType(PostCard));
      expect(card.authorName, 'sahin.k');
      expect(card.placeName, 'Montag Coffee');
      expect(card.caption, 'Pazar sabahı #kahvekeyfi');
      expect(card.media, isNotNull);
      expect(find.text('2 SA'), findsOneWidget);
    });

    testWidgets('shows a text post without media', (tester) async {
      posts.byUser['sahin.k'] = [testPost('p1', text: 'Günün notu')];

      await open(tester, AppRoutes.post('p1'));

      final card = tester.widget<PostCard>(find.byType(PostCard));
      expect(card.media, isNull);
      expect(card.caption, 'Günün notu');
      expect(find.text('ŞİMDİ'), findsOneWidget);
    });

    testWidgets('explains a post that is hidden or gone', (tester) async {
      await open(tester, AppRoutes.post('missing'));

      expect(find.text('Gönderi bulunamadı'), findsOneWidget);
      expect(find.text('Tekrar dene'), findsNothing);
    });
  });

  testWidgets('formatTimeAgo is compact and falls back to the date', (
    tester,
  ) async {
    late AppLocalizations l10n;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            l10n = AppLocalizations.of(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    final now = DateTime(2026, 12, 3, 12);
    String ago(Duration age) =>
        formatTimeAgo(l10n, now.subtract(age), now: now);

    expect(ago(const Duration(seconds: 40)), 'ŞİMDİ');
    expect(ago(const Duration(minutes: 5)), '5 DK');
    expect(ago(const Duration(hours: 23, minutes: 59)), '23 SA');
    expect(ago(const Duration(days: 6)), '6 G');
    expect(ago(const Duration(days: 7)), '26 Kas 2026');
  });

  group('PostFailure.fromDio', () {
    PostFailureCode codeFor(int status, [Object? body]) {
      final options = RequestOptions(path: '/posts');
      return PostFailure.fromDio(
        DioException(
          requestOptions: options,
          response: Response(
            requestOptions: options,
            statusCode: status,
            data: body,
          ),
        ),
      ).code;
    }

    test('maps API codes', () {
      expect(
        codeFor(413, {'code': 'photo_too_large'}),
        PostFailureCode.photoTooLarge,
      );
      expect(
        codeFor(415, {'code': 'photo_unsupported'}),
        PostFailureCode.photoUnsupported,
      );
      expect(
        codeFor(400, {'code': 'media_invalid'}),
        PostFailureCode.photoRejected,
      );
      expect(
        codeFor(400, {'code': 'place_outside_district'}),
        PostFailureCode.placeUnavailable,
      );
      expect(
        codeFor(404, {'code': 'place_not_found'}),
        PostFailureCode.placeUnavailable,
      );
      expect(
        codeFor(409, {'code': 'district_required'}),
        PostFailureCode.districtRequired,
      );
      expect(
        codeFor(404, {'code': 'post_not_found'}),
        PostFailureCode.notFound,
      );
      expect(codeFor(400, {'message': 'bad'}), PostFailureCode.invalid);
      expect(codeFor(413, 'too big'), PostFailureCode.photoTooLarge);
      expect(codeFor(500), PostFailureCode.unknown);
    });

    test('treats a missing response as a network failure', () {
      final failure = PostFailure.fromDio(
        DioException(requestOptions: RequestOptions(path: '/posts')),
      );
      expect(failure.code, PostFailureCode.network);
    });
  });

  test('Post.fromJson reads the API shape', () {
    final post = Post.fromJson({
      'id': 'p1',
      'type': 'photo',
      'text': null,
      'media': [
        {
          'id': 'm1',
          'url': 'https://m.test/1.jpg',
          'width': 1536,
          'height': 2048,
        },
      ],
      'place': {'id': 'pl1', 'name': 'Montag Coffee'},
      'district': kadikoy.toJson(),
      'visibility': 'network',
      'commentsEnabled': false,
      'createdAt': '2026-12-03T09:30:00.000Z',
      'author': {'id': 'user-1', 'username': 'sahin.k', 'displayName': null},
    });

    expect(post.type, PostType.photo);
    expect(post.text, isNull);
    expect(post.media.single.height, 2048);
    expect(post.place?.name, 'Montag Coffee');
    expect(post.district.id, kadikoy.id);
    expect(post.visibility, PostVisibility.network);
    expect(post.commentsEnabled, isFalse);
    expect(post.createdAt, DateTime.utc(2026, 12, 3, 9, 30));
    expect(post.authorUsername, 'sahin.k');
  });
}
