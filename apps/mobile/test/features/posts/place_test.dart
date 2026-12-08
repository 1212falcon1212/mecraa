import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mecraa/app.dart';
import 'package:mecraa/core/media/media_image.dart';
import 'package:mecraa/core/router/app_router.dart';
import 'package:mecraa/features/auth/data/auth_repository.dart';
import 'package:mecraa/features/auth/data/session_store.dart';
import 'package:mecraa/features/health/data/health_repository.dart';
import 'package:mecraa/features/location/data/district_repository.dart';
import 'package:mecraa/features/location/data/location_service.dart';
import 'package:mecraa/features/posts/data/post_repository.dart';
import 'package:mecraa/features/posts/domain/post.dart';
import 'package:mecraa/features/posts/domain/post_failure.dart';
import 'package:mecraa/features/posts/presentation/place_screen.dart';
import 'package:mecraa/features/posts/presentation/post_screen.dart';
import 'package:mecraa/features/profile/data/profile_repository.dart';

import '../../support/fakes.dart';

void main() {
  late InMemorySessionStore store;
  late FakePostRepository posts;
  late FakeFeedRepository feed;

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...socialOverrides(feed: feed),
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
  }

  Future<void> openPlace(WidgetTester tester, [String id = 'place-1']) async {
    await pumpApp(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MecraaApp)),
    );
    unawaited(container.read(appRouterProvider).push(AppRoutes.place(id)));
    await tester.pumpAndSettle();
  }

  setUp(() {
    store = InMemorySessionStore(testSession);
    feed = FakeFeedRepository();
    posts = FakePostRepository()
      ..placeDetails['place-1'] = const PlaceDetail(
        id: 'place-1',
        name: 'Montag Coffee',
        district: kadikoy,
        postCount: 5,
      );
  });

  testWidgets('shows the place with its district, counter and posts', (
    tester,
  ) async {
    posts.byPlace['place-1'] = [
      testPost('p1', text: 'Sabah kahvesi', place: montag),
      testPost('p2', text: 'Akşam kahvesi', place: montag),
    ];
    await openPlace(tester);

    expect(find.byType(PlaceScreen), findsOneWidget);
    expect(find.text('Montag Coffee'), findsOneWidget);
    expect(find.text('Kadıköy, ${kadikoy.provinceName}'), findsOneWidget);
    expect(find.text('5 gönderi'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Sabah kahvesi')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Akşam kahvesi')), findsOneWidget);
    expect(posts.placeListed.single, (placeId: 'place-1', cursor: null));
  });

  testWidgets('opens a post from the grid', (tester) async {
    final post = testPost('p1', text: 'Sabah kahvesi', place: montag);
    posts.byPlace['place-1'] = [post];
    posts.byUser['sahin.k'] = [post];
    await openPlace(tester);

    await tester.tap(find.bySemanticsLabel(RegExp('Sabah kahvesi')));
    await tester.pumpAndSettle();

    expect(find.byType(PostScreen), findsOneWidget);
  });

  testWidgets('loads further pages on request', (tester) async {
    posts.pageSize = 3;
    posts.byPlace['place-1'] = [
      for (var i = 1; i <= 5; i++) testPost('p$i', text: 'Not $i'),
    ];
    await openPlace(tester);
    expect(find.bySemanticsLabel(RegExp('Not 4')), findsNothing);

    await tester.tap(find.text('Daha fazla göster'));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel(RegExp('Not 5')), findsOneWidget);
    expect(posts.placeListed.last, (placeId: 'place-1', cursor: '3'));
    expect(find.text('Daha fazla göster'), findsNothing);
  });

  testWidgets('shows an empty state when nothing was shared there', (
    tester,
  ) async {
    await openPlace(tester);

    expect(find.text('Montag Coffee'), findsOneWidget);
    expect(find.text('Henüz gönderi yok'), findsOneWidget);
  });

  testWidgets('explains a place that is gone or in another district', (
    tester,
  ) async {
    await openPlace(tester, 'missing');

    expect(find.text('Mekan bulunamadı'), findsOneWidget);
  });

  testWidgets('offers a retry when the place cannot be loaded', (tester) async {
    posts.placeError = const PostFailure(PostFailureCode.network);
    await openPlace(tester);
    expect(find.text('Mekan yüklenemedi.'), findsOneWidget);

    posts.placeError = null;
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();

    expect(find.text('Montag Coffee'), findsOneWidget);
  });

  testWidgets('the place tag of a post in the feed opens the place', (
    tester,
  ) async {
    feed.feeds.values.first.add(
      testPost('p1', text: 'Sabah kahvesi', place: montag),
    );
    await pumpApp(tester);

    await tester.tap(find.text('Montag Coffee'));
    await tester.pumpAndSettle();

    expect(find.byType(PlaceScreen), findsOneWidget);
    expect(find.text('5 gönderi'), findsOneWidget);
  });
}
