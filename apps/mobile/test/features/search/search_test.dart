import 'dart:async';

import 'package:dio/dio.dart';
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
import 'package:mecraa/features/network/domain/connection.dart';
import 'package:mecraa/features/posts/data/post_repository.dart';
import 'package:mecraa/features/posts/domain/post.dart';
import 'package:mecraa/features/posts/presentation/place_screen.dart';
import 'package:mecraa/features/posts/presentation/post_screen.dart';
import 'package:mecraa/features/profile/data/profile_repository.dart';
import 'package:mecraa/features/profile/presentation/user_profile_screen.dart';
import 'package:mecraa/features/search/domain/search.dart';
import 'package:mecraa/features/search/presentation/search_controller.dart';
import 'package:mecraa/features/search/presentation/search_screen.dart';

import '../../support/fakes.dart';

const _defne = NetworkUser(
  id: 'user-2',
  username: 'defne.kaya',
  displayName: 'Defne Kaya',
);

const _montag = PlaceDetail(
  id: 'place-1',
  name: 'Montag Coffee',
  district: kadikoy,
  postCount: 4,
);

void main() {
  late InMemorySessionStore store;
  late FakeSearchRepository search;
  late FakeNetworkRepository network;
  late FakePostRepository posts;

  final post = testPost(
    'p1',
    text: 'Montag kahvesi',
    authorId: 'user-2',
    authorUsername: 'defne.kaya',
  );

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...socialOverrides(search: search, network: network),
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

  Future<void> openSearch(WidgetTester tester) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Ara'));
    await tester.pumpAndSettle();
  }

  /// Types and waits for the search that follows a pause in typing.
  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump(SearchQueryController.debounce);
    await tester.pumpAndSettle();
  }

  setUp(() {
    store = InMemorySessionStore(testSession);
    network = FakeNetworkRepository();
    posts = FakePostRepository()
      ..byUser['defne.kaya'] = [post]
      ..placeDetails['place-1'] = _montag;
    search = FakeSearchRepository()
      ..results[SearchKind.all] = SearchResults(
        people: const SearchGroup(items: [_defne], total: 5),
        places: const SearchGroup(items: [_montag], total: 1),
        posts: SearchGroup(items: [post], total: 1),
      );
  });

  testWidgets('opens from the home header with a short guide', (tester) async {
    await openSearch(tester);

    expect(find.byType(SearchScreen), findsOneWidget);
    expect(find.text('Kadıköy içinde ara'), findsOneWidget);
    expect(find.text('Tümü'), findsOneWidget);
    expect(search.searches, isEmpty);
  });

  testWidgets('searches a moment after typing stops', (tester) async {
    await openSearch(tester);

    await tester.enterText(find.byType(TextField), 'mo');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField), 'mont');
    await tester.pump(const Duration(milliseconds: 100));
    expect(search.searches, isEmpty);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pump(SearchQueryController.debounce);
    await tester.pumpAndSettle();

    expect(search.searches.single, (
      query: 'mont',
      kind: SearchKind.all,
      cursor: null,
    ));
  });

  testWidgets('groups people, places and posts with their counts', (
    tester,
  ) async {
    await openSearch(tester);
    await type(tester, 'mont');

    expect(find.text('defne.kaya'), findsOneWidget);
    expect(find.text('Defne Kaya'), findsOneWidget);
    expect(find.text('5 sonuç'), findsOneWidget);
    expect(find.text('Montag Coffee'), findsOneWidget);
    expect(find.text('Kadıköy · 4 gönderi'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('Metin gönderisi: Montag kahvesi')),
      findsOneWidget,
    );
    // Only the people have more than what is shown.
    expect(find.text('Tümünü gör'), findsOneWidget);
  });

  testWidgets('a kind tab searches that kind and pages through it', (
    tester,
  ) async {
    search.results[SearchKind.people] = const SearchResults(
      people: SearchGroup(items: [_defne], total: 2, nextCursor: '20'),
    );
    search.pages['20'] = const SearchResults(
      people: SearchGroup(items: [elif], total: 2),
    );
    await openSearch(tester);
    await type(tester, 'kaya');

    await tester.tap(find.text('Tümünü gör'));
    await tester.pumpAndSettle();

    expect(search.searches.last, (
      query: 'kaya',
      kind: SearchKind.people,
      cursor: null,
    ));
    expect(find.text('Montag Coffee'), findsNothing);
    expect(find.text(elif.username), findsNothing);

    await tester.tap(find.text('Daha fazla göster'));
    await tester.pumpAndSettle();

    expect(search.searches.last.cursor, '20');
    expect(find.text('defne.kaya'), findsOneWidget);
    expect(find.text(elif.username), findsOneWidget);
    expect(find.text('Daha fazla göster'), findsNothing);
  });

  testWidgets('keeps the results when a further page fails', (tester) async {
    search.results[SearchKind.people] = const SearchResults(
      people: SearchGroup(items: [_defne], total: 2, nextCursor: '20'),
    );
    await openSearch(tester);
    await tester.tap(find.text('Kişiler'));
    await type(tester, 'kaya');

    search.error = const SearchFailure(SearchFailureCode.network);
    await tester.tap(find.text('Daha fazla göster'));
    await tester.pumpAndSettle();

    expect(find.text('defne.kaya'), findsOneWidget);
    expect(find.text('Devamı yüklenemedi.'), findsOneWidget);
  });

  testWidgets('says so when nothing matches', (tester) async {
    search.results[SearchKind.all] = const SearchResults(
      people: SearchGroup(items: []),
      places: SearchGroup(items: []),
      posts: SearchGroup(items: []),
    );
    await openSearch(tester);
    await type(tester, 'zzz');

    expect(find.text('Sonuç bulunamadı'), findsOneWidget);
    expect(
      find.text('Farklı bir kişi, mekan veya anahtar kelime deneyebilirsin.'),
      findsOneWidget,
    );
  });

  testWidgets('clearing the box brings the guide back', (tester) async {
    await openSearch(tester);
    await type(tester, 'mont');
    expect(find.text('Montag Coffee'), findsOneWidget);

    await tester.tap(find.byTooltip('Aramayı temizle'));
    await tester.pumpAndSettle();

    expect(find.text('Montag Coffee'), findsNothing);
    expect(find.text('Kadıköy içinde ara'), findsOneWidget);
    expect(find.byTooltip('Aramayı temizle'), findsNothing);
  });

  testWidgets('explains a failed search and tries again', (tester) async {
    search.error = const SearchFailure(SearchFailureCode.unavailable);
    await openSearch(tester);
    await type(tester, 'mont');

    expect(
      find.text('Arama şu an kullanılamıyor. Biraz sonra tekrar dene.'),
      findsOneWidget,
    );

    search.error = null;
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();

    expect(find.text('Montag Coffee'), findsOneWidget);
    expect(search.searches, hasLength(2));
  });

  testWidgets('drops the answer to a search that was replaced', (tester) async {
    final first = Completer<void>();
    search.beforeSearch = (query) async {
      if (query == 'eski') await first.future;
    };
    await openSearch(tester);

    await tester.enterText(find.byType(TextField), 'eski');
    await tester.pump(SearchQueryController.debounce);
    search.results[SearchKind.all] = const SearchResults(
      places: SearchGroup(items: [_montag], total: 1),
    );
    await type(tester, 'yeni');
    expect(find.text('Montag Coffee'), findsOneWidget);

    // The old search answers late, with something else.
    search.results[SearchKind.all] = const SearchResults(
      people: SearchGroup(items: [_defne], total: 1),
    );
    first.complete();
    await tester.pumpAndSettle();

    expect(find.text('Montag Coffee'), findsOneWidget);
  });

  testWidgets('a person row sends a connection request', (tester) async {
    await openSearch(tester);
    await type(tester, 'defne');

    await tester.tap(find.text('Network'));
    await tester.pumpAndSettle();

    expect(network.requested, ['user-2']);
  });

  testWidgets('results open the profile, the place and the post', (
    tester,
  ) async {
    await openSearch(tester);
    await type(tester, 'mont');
    final router = ProviderScope.containerOf(
      tester.element(find.byType(MecraaApp)),
    ).read(appRouterProvider);

    await tester.tap(find.text('defne.kaya'));
    await tester.pumpAndSettle();
    expect(find.byType(UserProfileScreen), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Montag Coffee'));
    await tester.pumpAndSettle();
    expect(find.byType(PlaceScreen), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();

    // Coming back keeps what was searched.
    expect(find.text('Montag Coffee'), findsOneWidget);
    await tester.tap(
      find.bySemanticsLabel(RegExp('Metin gönderisi: Montag kahvesi')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PostScreen), findsOneWidget);
  });

  group('SearchFailure.fromDio', () {
    SearchFailureCode code(int? status, [String? code]) {
      final options = RequestOptions(path: '/search');
      return SearchFailure.fromDio(
        DioException(
          requestOptions: options,
          response: status == null
              ? null
              : Response<dynamic>(
                  requestOptions: options,
                  statusCode: status,
                  data: {'code': code},
                ),
        ),
      ).code;
    }

    test('maps the API codes', () {
      expect(
        code(409, 'district_required'),
        SearchFailureCode.districtRequired,
      );
      expect(code(503, 'search_unavailable'), SearchFailureCode.unavailable);
      expect(code(400, 'search_input_invalid'), SearchFailureCode.invalid);
      expect(code(null), SearchFailureCode.network);
      expect(code(500), SearchFailureCode.unknown);
    });
  });
}
