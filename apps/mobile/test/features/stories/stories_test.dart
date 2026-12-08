import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mecraa/app.dart';
import 'package:mecraa/core/media/media_image.dart';
import 'package:mecraa/core/media/photo_picker.dart';
import 'package:mecraa/core/media/video_picker.dart';
import 'package:mecraa/core/widgets/card_avatar.dart';
import 'package:mecraa/features/auth/data/auth_repository.dart';
import 'package:mecraa/features/auth/data/session_store.dart';
import 'package:mecraa/features/feed/data/feed_repository.dart';
import 'package:mecraa/features/feed/presentation/home_screen.dart';
import 'package:mecraa/features/health/data/health_repository.dart';
import 'package:mecraa/features/location/data/district_repository.dart';
import 'package:mecraa/features/location/data/location_service.dart';
import 'package:mecraa/features/messaging/domain/conversation.dart';
import 'package:mecraa/features/messaging/presentation/chat_screen.dart';
import 'package:mecraa/features/network/domain/connection.dart';
import 'package:mecraa/features/posts/data/post_repository.dart';
import 'package:mecraa/features/posts/domain/post.dart';
import 'package:mecraa/features/posts/domain/post_failure.dart';
import 'package:mecraa/features/profile/data/profile_repository.dart';
import 'package:mecraa/features/profile/presentation/user_profile_screen.dart';
import 'package:mecraa/features/stories/domain/story.dart';
import 'package:mecraa/features/stories/presentation/create_story_screen.dart';
import 'package:mecraa/features/stories/presentation/story_viewer_screen.dart';

import '../../support/fakes.dart';

void main() {
  late InMemorySessionStore store;
  late FakeFeedRepository feed;
  late FakeStoryRepository stories;
  late FakeMessagingRepository messaging;
  late FakePostRepository posts;
  late FakePhotoPicker picker;
  late FakeVideoPicker videos;

  /// Long enough for a route to finish coming in, far too short for a
  /// story to end.
  const settle = Duration(milliseconds: 400);

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...socialOverrides(
            feed: feed,
            stories: stories,
            messaging: messaging,
          ),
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
          photoPickerProvider.overrideWithValue(picker),
          videoPickerProvider.overrideWithValue(videos),
          mediaImageResolverProvider.overrideWithValue(
            (url) => MemoryImage(tinyPng),
          ),
        ],
        child: const MecraaApp(),
      ),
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

  Future<void> tapRight(WidgetTester tester) async {
    await tester.tapAt(const Offset(300, 400));
    await step(tester);
  }

  Future<void> tapLeft(WidgetTester tester) async {
    await tester.tapAt(const Offset(40, 400));
    await step(tester);
  }

  CardAvatarRing ringOf(WidgetTester tester, String authorId) => tester
      .widget<CardAvatar>(
        find.descendant(
          of: find.byKey(ValueKey('story-$authorId')),
          matching: find.byType(CardAvatar),
        ),
      )
      .ring;

  /// Text inside the viewer; the home screen stays underneath it.
  Finder shown(String text) => find.descendant(
    of: find.byType(StoryViewerScreen),
    matching: find.text(text),
  );

  Finder pages() => find.descendant(
    of: find.byType(StoryViewerScreen),
    matching: find.byType(PageView),
  );

  Finder position(int current, int total) =>
      find.bySemanticsLabel('Hikaye $current / $total');

  setUp(() {
    store = InMemorySessionStore(testSession);
    feed = FakeFeedRepository();
    stories = FakeStoryRepository();
    messaging = FakeMessagingRepository();
    posts = FakePostRepository();
    picker = FakePhotoPicker();
    videos = FakeVideoPicker();
  });

  group('rail', () {
    testWidgets('offers to add a story even when there are none', (
      tester,
    ) async {
      await pumpApp(tester);

      expect(find.bySemanticsLabel('Hikayene ekle'), findsOneWidget);
      expect(find.byKey(const ValueKey('story-mine')), findsNothing);
      // The empty feed is still explained underneath.
      expect(find.byIcon(Icons.location_city_outlined), findsOneWidget);
    });

    testWidgets('shows who has stories, ringed until they are watched', (
      tester,
    ) async {
      feed.feeds[FeedKind.city] = [testPost('p1', text: 'Merhaba')];
      stories.groups = [
        StoryGroup(connected: true, stories: [testStory('s1')]),
        StoryGroup(
          stories: [
            testStory(
              's2',
              authorId: 'user-3',
              authorUsername: 'elif.lens',
              seenByMe: true,
            ),
          ],
        ),
      ];
      await pumpApp(tester);

      expect(find.bySemanticsLabel('defne.kaya hikayesi'), findsOneWidget);
      expect(find.bySemanticsLabel('elif.lens hikayesi'), findsOneWidget);
      expect(ringOf(tester, 'user-2'), CardAvatarRing.unseen);
      expect(ringOf(tester, 'user-3'), CardAvatarRing.seen);
      expect(find.textContaining('Merhaba'), findsOneWidget);
    });

    testWidgets('still offers to add a story when the rail cannot load', (
      tester,
    ) async {
      stories.railError = const PostFailure(PostFailureCode.network);
      await pumpApp(tester);

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.bySemanticsLabel('Hikayene ekle'), findsOneWidget);
    });
  });

  group('viewer', () {
    setUp(() {
      stories.groups = [
        StoryGroup(
          connected: true,
          stories: [
            testStory(
              's1',
              caption: 'Sahilde gün batımı',
              place: modaSahil,
              createdAt: DateTime.now().subtract(const Duration(hours: 2)),
            ),
            testStory('s2', caption: 'Kahve molası'),
          ],
        ),
        StoryGroup(
          stories: [
            testStory(
              's3',
              authorId: 'user-3',
              authorUsername: 'elif.lens',
              caption: 'Yeni sergi',
            ),
          ],
        ),
      ];
    });

    testWidgets('shows the story with its author, age, place and caption', (
      tester,
    ) async {
      await pumpApp(tester);
      await open(tester, 'defne.kaya hikayesi');

      expect(shown('defne.kaya'), findsOneWidget);
      expect(shown('2 SA'), findsOneWidget);
      expect(shown('Moda Sahil Parkı'), findsOneWidget);
      expect(shown('Sahilde gün batımı'), findsOneWidget);
      expect(position(1, 2), findsOneWidget);
      expect(find.byTooltip('Hikayeyi sil'), findsNothing);
      expect(stories.seen, ['s1']);
    });

    testWidgets('moves on with a tap on the right, back with one on the left', (
      tester,
    ) async {
      await pumpApp(tester);
      await open(tester, 'defne.kaya hikayesi');

      await tapRight(tester);
      expect(shown('Kahve molası'), findsOneWidget);
      expect(position(2, 2), findsOneWidget);

      await tapLeft(tester);
      expect(shown('Sahilde gün batımı'), findsOneWidget);

      // Past a person's last story comes the next person, then the end.
      await tapRight(tester);
      await tapRight(tester);
      expect(shown('elif.lens'), findsOneWidget);
      expect(shown('Yeni sergi'), findsOneWidget);
      await tapRight(tester);
      await tester.pumpAndSettle();
      expect(find.byType(StoryViewerScreen), findsNothing);
      expect(stories.seen, ['s1', 's2', 's3']);
    });

    testWidgets('moves on by itself after a few seconds', (tester) async {
      await pumpApp(tester);
      await open(tester, 'defne.kaya hikayesi');

      await step(tester, const Duration(seconds: 3));
      expect(shown('Sahilde gün batımı'), findsOneWidget);
      await step(tester, const Duration(seconds: 3));
      expect(shown('Kahve molası'), findsOneWidget);
    });

    testWidgets('waits while a finger is held down', (tester) async {
      await pumpApp(tester);
      await open(tester, 'defne.kaya hikayesi');

      final gesture = await tester.startGesture(const Offset(300, 400));
      await step(tester, const Duration(seconds: 8));
      expect(shown('Sahilde gün batımı'), findsOneWidget);

      await gesture.up();
      await step(tester, const Duration(seconds: 6));
      expect(shown('Kahve molası'), findsOneWidget);
    });

    testWidgets('swipes between people', (tester) async {
      await pumpApp(tester);
      await open(tester, 'defne.kaya hikayesi');

      await tester.fling(pages(), const Offset(-300, 0), 1000);
      await step(tester);
      expect(shown('elif.lens'), findsOneWidget);

      await tester.fling(pages(), const Offset(300, 0), 1000);
      await step(tester);
      expect(shown('defne.kaya'), findsOneWidget);
    });

    testWidgets('starts at the first story not yet watched', (tester) async {
      stories.groups = [
        StoryGroup(
          stories: [
            testStory('s1', caption: 'Eski', seenByMe: true),
            testStory('s2', caption: 'Yeni'),
          ],
        ),
      ];
      await pumpApp(tester);
      await open(tester, 'defne.kaya hikayesi');

      expect(shown('Yeni'), findsOneWidget);
      expect(stories.seen, ['s2']);
    });

    testWidgets('fades the ring once everything was watched', (tester) async {
      await pumpApp(tester);
      expect(ringOf(tester, 'user-3'), CardAvatarRing.unseen);
      await open(tester, 'elif.lens hikayesi');

      await tester.tap(find.byTooltip('Kapat'));
      await tester.pumpAndSettle();

      expect(find.byType(StoryViewerScreen), findsNothing);
      expect(ringOf(tester, 'user-3'), CardAvatarRing.seen);
      expect(ringOf(tester, 'user-2'), CardAvatarRing.unseen);
    });

    testWidgets('opens the author’s profile from their name', (tester) async {
      await pumpApp(tester);
      await open(tester, 'defne.kaya hikayesi');

      await tester.tap(shown('defne.kaya'));
      await tester.pumpAndSettle();

      expect(find.byType(StoryViewerScreen), findsNothing);
      expect(find.byType(UserProfileScreen), findsOneWidget);
    });

    testWidgets('offers sound for a video', (tester) async {
      stories.groups = [
        StoryGroup(stories: [testStory('v1', video: true)]),
      ];
      await pumpApp(tester);
      await open(tester, 'defne.kaya hikayesi');

      expect(find.byTooltip('Sesi aç'), findsOneWidget);
      await tester.tap(find.byTooltip('Sesi aç'));
      await step(tester);
      expect(find.byTooltip('Sesi kapat'), findsOneWidget);
    });
  });

  group('own stories', () {
    setUp(() {
      stories.mine = [
        testStory(
          'm1',
          authorId: testUser.id,
          authorUsername: 'sahin.k',
          caption: 'Benim hikayem',
          seenByMe: true,
        ),
      ];
    });

    testWidgets('open from the rail without being counted as watched', (
      tester,
    ) async {
      await pumpApp(tester);
      await open(tester, 'Hikayen');

      expect(shown('Benim hikayem'), findsOneWidget);
      expect(find.byTooltip('Hikayeyi sil'), findsOneWidget);
      expect(stories.seen, isEmpty);
    });

    testWidgets('can be deleted after a confirmation', (tester) async {
      await pumpApp(tester);
      await open(tester, 'Hikayen');

      await tester.tap(find.byTooltip('Hikayeyi sil'));
      await step(tester);
      expect(find.text('Bu hikaye herkes için kaldırılır.'), findsOneWidget);
      // Nothing moves on behind the question.
      await step(tester, const Duration(seconds: 8));
      expect(shown('Benim hikayem'), findsOneWidget);

      await tester.tap(find.text('Sil'));
      await tester.pumpAndSettle();

      expect(stories.deleted, ['m1']);
      expect(find.byType(StoryViewerScreen), findsNothing);
      expect(find.byKey(const ValueKey('story-mine')), findsNothing);
    });

    testWidgets('stay when the deletion is called off or fails', (
      tester,
    ) async {
      await pumpApp(tester);
      await open(tester, 'Hikayen');

      await tester.tap(find.byTooltip('Hikayeyi sil'));
      await step(tester);
      await tester.tap(find.text('Vazgeç'));
      await step(tester);
      expect(stories.deleted, isEmpty);
      expect(shown('Benim hikayem'), findsOneWidget);

      stories.deleteError = const PostFailure(PostFailureCode.network);
      await tester.tap(find.byTooltip('Hikayeyi sil'));
      await step(tester);
      await tester.tap(find.text('Sil'));
      await step(tester);
      expect(find.text('Hikaye silinemedi. Tekrar dene.'), findsOneWidget);
      expect(shown('Benim hikayem'), findsOneWidget);
    });
  });

  group('composer', () {
    Future<void> openComposer(WidgetTester tester) async {
      await pumpApp(tester);
      await tester.tap(find.bySemanticsLabel('Hikayene ekle'));
      await tester.pumpAndSettle();
      expect(find.byType(CreateStoryScreen), findsOneWidget);
    }

    Future<void> pick(WidgetTester tester, String kind) async {
      await tester.tap(find.text(kind));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Galeriden seç'));
      await tester.pumpAndSettle();
    }

    Finder submit() => find.widgetWithText(FilledButton, 'Hikayeyi Paylaş');

    Future<void> reveal(WidgetTester tester, Finder finder) async {
      await tester.scrollUntilVisible(
        finder,
        200,
        scrollable: find
            .descendant(
              of: find.byType(CreateStoryScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
    }

    Future<void> share(WidgetTester tester) async {
      await reveal(tester, submit());
      await tester.tap(submit());
      await tester.pumpAndSettle();
    }

    Future<bool> canShare(WidgetTester tester) async {
      await reveal(tester, submit());
      return tester.widget<FilledButton>(submit()).onPressed != null;
    }

    testWidgets('shares a photo with a caption for connections only', (
      tester,
    ) async {
      await openComposer(tester);
      expect(await canShare(tester), isFalse);

      await pick(tester, 'Fotoğraf');
      expect(picker.sources, [PhotoSource.gallery]);
      await tester.enterText(
        find.widgetWithText(TextField, 'Açıklama'),
        ' Sahilde gün batımı ',
      );
      await tester.pump();
      await reveal(tester, find.text('Networklerim görebilir'));
      await tester.tap(find.text('Networklerim görebilir'));
      await tester.pump();
      expect(
        find.text('Bu hikayeyi yalnızca Network bağlantıların 24 saat görür.'),
        findsOneWidget,
      );
      await share(tester);

      expect(posts.uploads, hasLength(1));
      final (:draft, :mediaId) = stories.created.single;
      expect(mediaId, 'media-1');
      expect(draft.caption.trim(), 'Sahilde gün batımı');
      expect(draft.visibility, PostVisibility.network);
      expect(draft.video, isNull);

      expect(find.byType(CreateStoryScreen), findsNothing);
      expect(find.text('Hikayen paylaşıldı.'), findsOneWidget);
      expect(find.byKey(const ValueKey('story-mine')), findsOneWidget);
    });

    testWidgets('says who will see a public story', (tester) async {
      await openComposer(tester);
      await reveal(tester, submit());

      expect(
        find.text('Bu hikaye Kadıköy ilçesindeki herkese 24 saat görünür.'),
        findsOneWidget,
      );
    });

    testWidgets('shares a video once it has been processed', (tester) async {
      await openComposer(tester);

      await pick(tester, 'Video');
      expect(find.text('clip.mov'), findsOneWidget);
      await share(tester);

      expect(posts.videoUploads, hasLength(1));
      expect(posts.awaitedVideos, ['video-1']);
      expect(stories.created.single.mediaId, 'video-1');
      expect(stories.created.single.draft.video, isNotNull);
    });

    testWidgets('tags a place of the district', (tester) async {
      await openComposer(tester);
      await pick(tester, 'Fotoğraf');

      await tester.tap(find.text('Mekan veya işletme ekle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Montag Coffee'));
      await tester.pumpAndSettle();
      await share(tester);

      final place = stories.created.single.draft.place;
      expect(place, isA<ExistingPlace>());
      expect(place?.name, 'Montag Coffee');
    });

    testWidgets(
      'keeps the form when sharing fails, and does not upload twice',
      (tester) async {
        stories.createError = const PostFailure(PostFailureCode.network);
        await openComposer(tester);
        await pick(tester, 'Fotoğraf');
        await share(tester);

        expect(find.byType(CreateStoryScreen), findsOneWidget);
        expect(find.byType(SnackBar), findsNothing);
        expect(stories.created, isEmpty);

        stories.createError = null;
        await share(tester);

        expect(posts.uploads, hasLength(1));
        expect(stories.created, hasLength(1));
        expect(find.byType(CreateStoryScreen), findsNothing);
      },
    );

    testWidgets('asks before throwing a prepared story away', (tester) async {
      await openComposer(tester);
      await pick(tester, 'Fotoğraf');

      await tester.tap(find.byTooltip('Kapat'));
      await tester.pumpAndSettle();
      expect(find.text('Hikaye silinsin mi?'), findsOneWidget);
      await tester.tap(find.text('Düzenlemeye devam et'));
      await tester.pumpAndSettle();
      expect(find.byType(CreateStoryScreen), findsOneWidget);

      await tester.tap(find.byTooltip('Kapat'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sil'));
      await tester.pumpAndSettle();
      expect(find.byType(CreateStoryScreen), findsNothing);
      expect(stories.created, isEmpty);
    });

    testWidgets('explains a photo that cannot be used', (tester) async {
      picker.error = const PhotoPickFailure(PhotoPickFailureCode.tooLarge);
      await openComposer(tester);
      await pick(tester, 'Fotoğraf');

      expect(find.textContaining('büyük'), findsOneWidget);
      expect(await canShare(tester), isFalse);
    });
  });

  group('answers', () {
    setUp(() {
      stories.groups = [
        StoryGroup(
          connected: true,
          stories: [testStory('s1', caption: 'Sahilde gün batımı')],
        ),
      ];
    });

    testWidgets('sends words to the author and keeps the story up', (
      tester,
    ) async {
      await pumpApp(tester);
      await open(tester, 'defne.kaya hikayesi');

      expect(find.byTooltip('Kalp gönder'), findsOneWidget);
      await tester.tap(find.byType(TextField));
      await step(tester);
      await tester.enterText(find.byType(TextField), '  Çok güzel!  ');
      await step(tester);
      // Nothing moves on while an answer is being written.
      await step(tester, const Duration(seconds: 8));
      expect(shown('Sahilde gün batımı'), findsOneWidget);
      expect(find.byTooltip('Kalp gönder'), findsNothing);

      await tester.tap(find.byTooltip('Gönder'));
      await step(tester);

      expect(stories.replies, [(storyId: 's1', text: 'Çok güzel!')]);
      expect(find.text('Yanıtın gönderildi.'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        '',
      );
      expect(shown('Sahilde gün batımı'), findsOneWidget);
    });

    testWidgets('sends a heart with one tap', (tester) async {
      await pumpApp(tester);
      await open(tester, 'defne.kaya hikayesi');
      expect(find.byIcon(Icons.favorite), findsNothing);

      await tester.tap(find.byTooltip('Kalp gönder'));
      await step(tester);

      expect(stories.replies, [(storyId: 's1', text: null)]);
      expect(find.text('Kalp gönderildi.'), findsOneWidget);
      expect(find.byIcon(Icons.favorite), findsOneWidget);
    });

    testWidgets('explains an answer that could not be sent', (tester) async {
      stories.replyError = const MessagingFailure(
        MessagingFailureCode.requestPending,
      );
      await pumpApp(tester);
      await open(tester, 'defne.kaya hikayesi');

      await tester.tap(find.byTooltip('Kalp gönder'));
      await step(tester);
      expect(
        find.text('İlk mesajın kabul edilmeden yenisini gönderemezsin.'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.favorite), findsNothing);
    });

    testWidgets('says so when the story ended meanwhile', (tester) async {
      stories.replyError = const MessagingFailure(
        MessagingFailureCode.notFound,
      );
      await pumpApp(tester);
      await open(tester, 'defne.kaya hikayesi');

      await tester.enterText(find.byType(TextField), 'Merhaba');
      await step(tester);
      await tester.tap(find.byTooltip('Gönder'));
      await step(tester);

      expect(find.text('Bu hikaye artık yok.'), findsOneWidget);
      // What was written is still there.
      expect(find.text('Merhaba'), findsOneWidget);
    });
  });

  group('viewers', () {
    setUp(() {
      stories.mine = [
        testStory(
          'm1',
          authorId: testUser.id,
          authorUsername: 'sahin.k',
          caption: 'Benim hikayem',
          seenByMe: true,
          viewCount: 3,
        ),
      ];
      stories.watchers['m1'] = [
        StoryViewer(
          user: const NetworkUser(id: 'user-2', username: 'defne.kaya'),
          viewedAt: DateTime.now().subtract(const Duration(minutes: 5)),
        ),
        StoryViewer(
          user: elif,
          viewedAt: DateTime.now().subtract(const Duration(hours: 1)),
        ),
        StoryViewer(
          user: const NetworkUser(id: 'user-9', username: 'can.brew'),
          viewedAt: DateTime.now().subtract(const Duration(hours: 3)),
        ),
      ];
    });

    testWidgets('are counted on the own story, which has no reply bar', (
      tester,
    ) async {
      await pumpApp(tester);
      await open(tester, 'Hikayen');

      expect(shown('3 görüntüleme'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.byTooltip('Kalp gönder'), findsNothing);
    });

    testWidgets('are listed with when they watched', (tester) async {
      stories.viewerPageSize = 2;
      await pumpApp(tester);
      await open(tester, 'Hikayen');

      await tester.tap(shown('3 görüntüleme'));
      await step(tester);
      expect(find.text('Görenler'), findsOneWidget);
      expect(find.text('defne.kaya'), findsWidgets);
      expect(find.text('5 DK'), findsOneWidget);
      expect(find.text('can.brew'), findsNothing);
      // The story waits behind the list.
      await step(tester, const Duration(seconds: 8));
      expect(shown('Benim hikayem'), findsOneWidget);

      await tester.tap(find.text('Daha fazla göster'));
      await step(tester);
      expect(find.text('can.brew'), findsOneWidget);
      expect(find.text('Daha fazla göster'), findsNothing);
    });

    testWidgets('say so when nobody has watched yet', (tester) async {
      stories.watchers.clear();
      await pumpApp(tester);
      await open(tester, 'Hikayen');

      await tester.tap(shown('3 görüntüleme'));
      await step(tester);
      expect(find.text('Henüz kimse görmedi.'), findsOneWidget);
    });

    testWidgets('can be asked for again when they do not load', (tester) async {
      stories.viewersError = const PostFailure(PostFailureCode.network);
      await pumpApp(tester);
      await open(tester, 'Hikayen');

      await tester.tap(shown('3 görüntüleme'));
      await step(tester);
      expect(find.text('Görenler yüklenemedi.'), findsOneWidget);

      stories.viewersError = null;
      await tester.tap(find.text('Tekrar dene'));
      await step(tester);
      expect(find.text('elif.lens'), findsOneWidget);
    });
  });

  group('in a chat', () {
    final story = testStory(
      's1',
      authorId: 'user-1',
      authorUsername: 'sahin.k',
      caption: 'Benim hikayem',
    );

    Future<void> openChat(WidgetTester tester, List<ChatMessage> thread) async {
      messaging.conversations = [
        Conversation(
          id: 'c1',
          peer: const NetworkUser(id: 'user-2', username: 'defne.kaya'),
          lastMessage: thread.first,
        ),
      ];
      messaging.threads['c1'] = thread;
      await pumpApp(tester);
      await tester.tap(find.bySemanticsLabel(RegExp('^Mesajlar')));
      await tester.pumpAndSettle();
    }

    testWidgets('an answer is named in the message list', (tester) async {
      await openChat(tester, [
        testMessage(
          'm1',
          'Çok güzel!',
          type: ChatMessageType.story,
          story: story,
        ),
      ]);

      expect(find.text('Hikayeye yanıt: Çok güzel!'), findsOneWidget);
    });

    testWidgets('an answer shows the story and opens it', (tester) async {
      stories.running['s1'] = story;
      await openChat(tester, [
        testMessage(
          'm2',
          storyHeart,
          type: ChatMessageType.story,
          story: story,
        ),
        testMessage(
          'm1',
          'Çok güzel!',
          type: ChatMessageType.story,
          story: story,
        ),
      ]);
      await tester.tap(find.text('defne.kaya'));
      await tester.pumpAndSettle();
      expect(find.byType(ChatScreen), findsOneWidget);

      expect(find.text('Hikayene yanıt verdi'), findsNWidgets(2));
      expect(find.text('Çok güzel!'), findsOneWidget);
      expect(find.text(storyHeart), findsOneWidget);

      await tester.tap(find.text('Hikayene yanıt verdi').first);
      await step(tester);
      expect(find.byType(StoryViewerScreen), findsOneWidget);
      expect(shown('Benim hikayem'), findsOneWidget);
    });

    testWidgets('an answer to a story that ended says so', (tester) async {
      await openChat(tester, [
        testMessage(
          'm2',
          'Hâlâ orada mısın?',
          senderId: 'user-1',
          type: ChatMessageType.story,
          story: testStory('s9'),
        ),
        testMessage('m1', 'Çok güzel!', type: ChatMessageType.story),
      ]);
      await tester.tap(find.text('defne.kaya'));
      await tester.pumpAndSettle();

      // Gone already when the thread was loaded.
      expect(find.text('Bu hikaye artık yok.'), findsOneWidget);
      expect(find.text('Hikayesine yanıt verdin'), findsOneWidget);

      // Ended between loading the thread and the tap.
      await tester.tap(find.text('Hikayesine yanıt verdin'));
      await tester.pumpAndSettle();
      expect(find.byType(StoryViewerScreen), findsNothing);
      expect(find.text('Bu hikaye artık yok.'), findsNWidgets(2));
    });
  });
}
