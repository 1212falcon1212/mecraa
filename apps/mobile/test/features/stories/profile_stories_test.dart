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
import 'package:mecraa/features/posts/domain/post_failure.dart';
import 'package:mecraa/features/profile/data/profile_repository.dart';
import 'package:mecraa/features/stories/domain/story.dart';
import 'package:mecraa/features/stories/presentation/story_viewer_screen.dart';
import 'package:mecraa/features/stories/presentation/widgets/profile_stories.dart';

import '../../support/fakes.dart';
import '../../support/navigation.dart';

void main() {
  late InMemorySessionStore store;
  late FakeStoryRepository stories;

  const settle = Duration(milliseconds: 400);

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...socialOverrides(stories: stories),
          sessionStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
          healthRepositoryProvider.overrideWithValue(FakeHealthRepository()),
          locationServiceProvider.overrideWithValue(FakeLocationService()),
          districtRepositoryProvider.overrideWithValue(
            FakeDistrictRepository(),
          ),
          postRepositoryProvider.overrideWithValue(FakePostRepository()),
          profileRepositoryProvider.overrideWithValue(
            FakeProfileRepository(store),
          ),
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

  /// The viewer never rests while a story runs, so it is pumped by hand.
  Future<void> step(WidgetTester tester, [Duration duration = settle]) async {
    await tester.pump();
    await tester.pump(duration);
  }

  Future<void> open(WidgetTester tester, String label) async {
    await tester.tap(find.bySemanticsLabel(label));
    await step(tester);
    expect(find.byType(StoryViewerScreen), findsOneWidget);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Kapat'));
    await tester.pumpAndSettle();
    expect(find.byType(StoryViewerScreen), findsNothing);
  }

  Future<void> showArchive(WidgetTester tester) async {
    await tester.tap(find.text('Hikaye Arşivi'));
    await tester.pumpAndSettle();
  }

  Finder shown(String text) => find.descendant(
    of: find.byType(StoryViewerScreen),
    matching: find.text(text),
  );

  Story mine(String id, {String? caption, bool archived = false, int age = 0}) {
    return testStory(
      id,
      authorId: testUser.id,
      authorUsername: 'sahin.k',
      caption: caption,
      seenByMe: true,
      archived: archived,
      createdAt: DateTime.now().subtract(Duration(hours: age)),
    );
  }

  setUp(() {
    store = InMemorySessionStore(testSession);
    stories = FakeStoryRepository();
  });

  group('own profile', () {
    testWidgets('offers a new story and explains an empty day', (tester) async {
      await pumpApp(tester);

      expect(find.bySemanticsLabel('Yeni hikaye ekle'), findsOneWidget);
      expect(find.text('Son 24 saatte hikaye paylaşmadın.'), findsOneWidget);
    });

    testWidgets('shows the running stories and opens the one tapped', (
      tester,
    ) async {
      stories.mine = [
        mine('m1', caption: 'İlk', age: 3),
        mine('m2', caption: 'İkinci'),
      ];
      await pumpApp(tester);

      expect(find.text('Son 24 saatte hikaye paylaşmadın.'), findsNothing);
      await open(tester, 'Hikaye 2');

      expect(shown('İkinci'), findsOneWidget);
      expect(find.bySemanticsLabel('Hikaye 2 / 2'), findsOneWidget);
    });

    testWidgets('a story is archived from the viewer', (tester) async {
      stories.mine = [mine('m1', caption: 'Saklanacak')];
      await pumpApp(tester);
      await showArchive(tester);
      expect(find.text('0/10'), findsOneWidget);
      expect(
        find.text('Arşivin boş. Bir hikayeni açıp arşive ekleyebilirsin.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Son Hikayeler'));
      await tester.pumpAndSettle();
      await open(tester, 'Hikaye 1');
      await tester.tap(find.byTooltip('Arşive ekle'));
      await step(tester);

      expect(stories.archived, ['m1']);
      expect(find.text('Hikaye arşive eklendi.'), findsOneWidget);
      expect(find.byTooltip('Arşivden çıkar'), findsOneWidget);
      // The story stays up.
      expect(shown('Saklanacak'), findsOneWidget);

      await close(tester);
      await showArchive(tester);
      expect(find.text('1/10'), findsOneWidget);
      expect(find.bySemanticsLabel('Arşivdeki hikaye 1'), findsOneWidget);
      expect(find.text('Arşivini yalnızca sen görürsün.'), findsOneWidget);
    });

    testWidgets('says so when a full archive let its oldest story go', (
      tester,
    ) async {
      stories
        ..mine = [mine('m1')]
        ..kept = [
          for (var index = 0; index < 10; index++)
            mine('old-$index', archived: true, age: 48 + index),
        ];
      await pumpApp(tester);
      await showArchive(tester);
      expect(find.text('10/10'), findsOneWidget);

      await tester.tap(find.text('Son Hikayeler'));
      await tester.pumpAndSettle();
      await open(tester, 'Hikaye 1');
      await tester.tap(find.byTooltip('Arşive ekle'));
      await step(tester);

      expect(
        find.text(
          'Hikaye arşive eklendi. Arşiv dolu olduğu için en eski hikaye '
          'çıkarıldı.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a running story leaves the archive without a question', (
      tester,
    ) async {
      final story = mine('m1', archived: true);
      stories
        ..mine = [story]
        ..kept = [story];
      await pumpApp(tester);
      await open(tester, 'Hikaye 1');

      await tester.tap(find.byTooltip('Arşivden çıkar'));
      await step(tester);

      expect(stories.unarchived, ['m1']);
      expect(find.text('Hikaye arşivden çıkarıldı.'), findsOneWidget);
      expect(find.byTooltip('Arşive ekle'), findsOneWidget);
    });

    testWidgets('an ended story is kept in the archive and can be watched', (
      tester,
    ) async {
      stories.kept = [
        mine('old', caption: 'Geçen hafta', archived: true, age: 90),
      ];
      await pumpApp(tester);

      // It no longer runs, so only the archive has it.
      expect(find.bySemanticsLabel('Hikaye 1'), findsNothing);
      await showArchive(tester);
      await open(tester, 'Arşivdeki hikaye 1');

      expect(shown('Geçen hafta'), findsOneWidget);
    });

    testWidgets('an ended story leaves the archive only after a warning', (
      tester,
    ) async {
      stories.kept = [
        mine('old', caption: 'Geçen hafta', archived: true, age: 90),
      ];
      await pumpApp(tester);
      await showArchive(tester);
      await open(tester, 'Arşivdeki hikaye 1');

      await tester.tap(find.byTooltip('Arşivden çıkar'));
      await step(tester);
      expect(
        find.text(
          'Bu hikayenin 24 saati doldu. Arşivden çıkarırsan kalıcı olarak '
          'silinir.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Vazgeç'));
      await step(tester);
      expect(stories.unarchived, isEmpty);
      expect(shown('Geçen hafta'), findsOneWidget);

      await tester.tap(find.byTooltip('Arşivden çıkar'));
      await step(tester);
      await tester.tap(find.text('Çıkar'));
      await tester.pumpAndSettle();

      expect(stories.unarchived, ['old']);
      expect(find.byType(StoryViewerScreen), findsNothing);
      expect(find.text('0/10'), findsOneWidget);
    });

    testWidgets('explains an archive change that failed', (tester) async {
      stories
        ..mine = [mine('m1')]
        ..archiveChangeError = const PostFailure(PostFailureCode.network);
      await pumpApp(tester);
      await open(tester, 'Hikaye 1');

      await tester.tap(find.byTooltip('Arşive ekle'));
      await step(tester);

      expect(find.text('Arşiv güncellenemedi. Tekrar dene.'), findsOneWidget);
      expect(find.byTooltip('Arşive ekle'), findsOneWidget);
    });

    testWidgets('an archive that does not load can be asked for again', (
      tester,
    ) async {
      stories.archiveError = const PostFailure(PostFailureCode.network);
      await pumpApp(tester);
      await showArchive(tester);
      expect(find.text('Arşiv yüklenemedi.'), findsOneWidget);

      stories
        ..archiveError = null
        ..kept = [mine('old', archived: true, age: 90)];
      await tester.tap(
        find.descendant(
          of: find.byType(ProfileStories),
          matching: find.text('Tekrar dene'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1/10'), findsOneWidget);
    });
  });

  group('someone else’s profile', () {
    testWidgets('shows their running stories without an archive', (
      tester,
    ) async {
      stories.byUsername['defne.kaya'] = [
        testStory('d1', caption: 'Moda sahili'),
      ];
      await openProfile(tester, 'defne.kaya');

      expect(find.text('Son Hikayeler'), findsOneWidget);
      expect(find.text('Hikaye Arşivi'), findsNothing);
      expect(find.bySemanticsLabel('Yeni hikaye ekle'), findsNothing);

      await open(tester, 'Hikaye 1');
      expect(shown('Moda sahili'), findsOneWidget);
      expect(stories.seen, ['d1']);
      expect(find.byTooltip('Arşive ekle'), findsNothing);
    });

    testWidgets('has no story section when nothing runs', (tester) async {
      await openProfile(tester, 'defne.kaya');

      expect(find.text('Defne Kaya'), findsOneWidget);
      expect(find.text('Son Hikayeler'), findsNothing);
    });
  });
}
