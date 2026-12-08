import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mecraa/app.dart';
import 'package:mecraa/core/media/media_image.dart';
import 'package:mecraa/core/router/app_router.dart';
import 'package:mecraa/core/widgets/post_card.dart';
import 'package:mecraa/features/auth/data/auth_repository.dart';
import 'package:mecraa/features/auth/data/session_store.dart';
import 'package:mecraa/features/engagement/domain/comment.dart';
import 'package:mecraa/features/feed/data/feed_repository.dart';
import 'package:mecraa/features/feed/presentation/city_wall_screen.dart';
import 'package:mecraa/features/feed/presentation/home_screen.dart';
import 'package:mecraa/features/health/data/health_repository.dart';
import 'package:mecraa/features/location/data/district_repository.dart';
import 'package:mecraa/features/location/data/location_service.dart';
import 'package:mecraa/features/messaging/presentation/inbox_screen.dart';
import 'package:mecraa/core/widgets/app_icon_button.dart';
import 'package:mecraa/features/messaging/domain/conversation.dart';
import 'package:mecraa/features/network/domain/connection.dart';
import 'package:mecraa/features/notifications/domain/app_notification.dart';
import 'package:mecraa/features/posts/data/post_repository.dart';
import 'package:mecraa/features/posts/domain/post.dart';
import 'package:mecraa/features/posts/domain/post_failure.dart';
import 'package:mecraa/features/profile/data/profile_repository.dart';
import 'package:mecraa/features/profile/presentation/my_profile_screen.dart';

import '../../support/fakes.dart';

void main() {
  late InMemorySessionStore store;
  late FakeFeedRepository feed;
  late FakeEngagementRepository engagement;
  late FakeNetworkRepository network;
  late FakeMessagingSocket socket;
  late FakeNotificationsRepository notifications;

  /// A post by someone else in the district.
  Post fromDefne(
    String id, {
    String text = 'Moda sahilinde gün batımı',
    PostVisibility visibility = PostVisibility.public,
    bool commentsEnabled = true,
    int likeCount = 0,
    int commentCount = 0,
  }) {
    return Post(
      id: id,
      type: PostType.text,
      text: text,
      media: const [],
      district: kadikoy,
      visibility: visibility,
      commentsEnabled: commentsEnabled,
      createdAt: DateTime.now(),
      authorId: 'user-2',
      authorUsername: 'defne.kaya',
      likeCount: likeCount,
      commentCount: commentCount,
    );
  }

  void serve(List<Post> city, {List<Post> connections = const []}) {
    feed.feeds[FeedKind.city] = city;
    feed.feeds[FeedKind.network] = connections;
    engagement.posts = [...city, ...connections];
  }

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...socialOverrides(
            feed: feed,
            engagement: engagement,
            network: network,
            socket: socket,
            notifications: notifications,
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
          postRepositoryProvider.overrideWithValue(FakePostRepository()),
          mediaImageResolverProvider.overrideWithValue(
            (url) => MemoryImage(tinyPng),
          ),
        ],
        child: const MecraaApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  PostCard card(WidgetTester tester) =>
      tester.widget<PostCard>(find.byType(PostCard).first);

  setUp(() {
    store = InMemorySessionStore(testSession);
    feed = FakeFeedRepository();
    engagement = FakeEngagementRepository();
    network = FakeNetworkRepository();
    socket = FakeMessagingSocket();
    notifications = FakeNotificationsRepository();
  });

  group('home', () {
    testWidgets('opens on Kent Duvarı of the user’s district', (tester) async {
      serve([fromDefne('p1', likeCount: 4, commentCount: 2)]);
      await pumpApp(tester);

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('Kadıköy, İstanbul'), findsOneWidget);
      expect(find.text('defne.kaya'), findsWidgets);
      expect(find.textContaining('Moda sahilinde gün batımı'), findsOneWidget);
      expect(card(tester).likeCount, 4);
      expect(find.text('2 yorumun tümünü gör'), findsOneWidget);
      expect(feed.fetched.first, (kind: FeedKind.city, cursor: null));
    });

    testWidgets('invites the first post when the wall is empty', (
      tester,
    ) async {
      await pumpApp(tester);

      expect(find.text('Kent Duvarı henüz boş'), findsOneWidget);
      expect(
        find.text('Kadıköy, İstanbul için ilk gönderiyi sen paylaş.'),
        findsOneWidget,
      );
    });

    testWidgets('keeps connections’ posts on the Network tab', (tester) async {
      serve(
        [fromDefne('p1')],
        connections: [fromDefne('p2', text: 'Yalnızca bağlantılarıma')],
      );
      await pumpApp(tester);
      expect(find.textContaining('Yalnızca bağlantılarıma'), findsNothing);

      await tester.tap(find.widgetWithText(Tab, 'Network'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Yalnızca bağlantılarıma'), findsOneWidget);
    });

    testWidgets('explains an empty Network feed', (tester) async {
      serve([fromDefne('p1')]);
      await pumpApp(tester);

      await tester.tap(find.widgetWithText(Tab, 'Network'));
      await tester.pumpAndSettle();

      expect(find.text('Network akışın boş'), findsOneWidget);
    });

    testWidgets('offers to try again when the feed cannot be loaded', (
      tester,
    ) async {
      feed.error = const PostFailure(PostFailureCode.network);
      await pumpApp(tester);
      expect(find.text('Akış yüklenemedi.'), findsOneWidget);

      feed.error = null;
      serve([fromDefne('p1')]);
      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Moda sahilinde'), findsOneWidget);
    });

    testWidgets('loads the next page while scrolling', (tester) async {
      feed.pageSize = 3;
      serve([
        for (var i = 1; i <= 7; i++) fromDefne('p$i', text: 'Gönderi $i'),
      ]);
      await pumpApp(tester);

      await tester.scrollUntilVisible(
        find.textContaining('Gönderi 7'),
        400,
        // The feed's own list; the story rail inside it scrolls sideways.
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );

      expect(feed.fetched.where((call) => call.kind == FeedKind.city), [
        (kind: FeedKind.city, cursor: null),
        (kind: FeedKind.city, cursor: '3'),
        (kind: FeedKind.city, cursor: '6'),
      ]);
    });

    testWidgets('moves between its destinations from the bottom bar', (
      tester,
    ) async {
      serve([fromDefne('p1')]);
      await pumpApp(tester);

      await tester.tap(find.bySemanticsLabel('Profil'));
      await tester.pumpAndSettle();
      expect(find.byType(MyProfileScreen), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Mesajlar'));
      await tester.pumpAndSettle();
      expect(find.byType(InboxScreen), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Anasayfa'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
    });
  });

  group('likes', () {
    testWidgets('show at once and are saved', (tester) async {
      serve([fromDefne('p1', likeCount: 4)]);
      await pumpApp(tester);

      await tester.tap(find.bySemanticsLabel('Beğen'));
      await tester.pump();
      expect(card(tester).isLiked, isTrue);
      expect(card(tester).likeCount, 5);
      await tester.pumpAndSettle();
      expect(engagement.likes, [(postId: 'p1', liked: true)]);

      await tester.tap(find.bySemanticsLabel('Beğeniyi geri al'));
      await tester.pumpAndSettle();
      expect(engagement.likes.last, (postId: 'p1', liked: false));
      expect(card(tester).isLiked, isFalse);
      expect(card(tester).likeCount, 4);
    });

    testWidgets('are taken back when they could not be saved', (tester) async {
      serve([fromDefne('p1', likeCount: 4)]);
      engagement.likeError = const PostFailure(PostFailureCode.network);
      await pumpApp(tester);

      await tester.tap(find.bySemanticsLabel('Beğen'));
      await tester.pumpAndSettle();

      expect(card(tester).isLiked, isFalse);
      expect(card(tester).likeCount, 4);
      expect(find.text('Beğeni kaydedilemedi. Tekrar dene.'), findsOneWidget);
    });
  });

  group('comments', () {
    testWidgets('are listed, added and counted', (tester) async {
      serve([fromDefne('p1', commentCount: 1)]);
      engagement.commentsByPost['p1'] = [
        Comment(
          id: 'c0',
          text: 'Harika bir kare',
          createdAt: DateTime.now(),
          authorId: 'user-3',
          authorUsername: 'elif.lens',
        ),
      ];
      await pumpApp(tester);

      await tester.tap(find.bySemanticsLabel('Yorum yap'));
      await tester.pumpAndSettle();
      expect(find.text('Yorumlar'), findsOneWidget);
      expect(find.text('Harika bir kare'), findsOneWidget);
      // Someone else's comment on someone else's post cannot be removed.
      expect(find.byTooltip('Yorumu sil'), findsNothing);

      await tester.enterText(find.byType(TextField), '  Çok güzel  ');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Paylaş'));
      await tester.pumpAndSettle();

      expect(engagement.added, [(postId: 'p1', text: 'Çok güzel')]);
      expect(find.text('Çok güzel'), findsOneWidget);
      expect(card(tester).commentCount, 2);

      // One's own comment can be removed again.
      await tester.tap(find.byTooltip('Yorumu sil'));
      await tester.pumpAndSettle();
      expect(engagement.removed, ['comment-1']);
      expect(find.text('Çok güzel'), findsNothing);
      expect(card(tester).commentCount, 1);
    });

    testWidgets('invite the first comment', (tester) async {
      serve([fromDefne('p1')]);
      await pumpApp(tester);

      await tester.tap(find.bySemanticsLabel('Yorum yap'));
      await tester.pumpAndSettle();

      expect(find.text('Henüz yorum yok'), findsOneWidget);
      // Nothing to send yet.
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Paylaş'))
            .onPressed,
        isNull,
      );
    });

    testWidgets('cannot be written when the author turned them off', (
      tester,
    ) async {
      serve([fromDefne('p1', commentsEnabled: false)]);
      await pumpApp(tester);

      await tester.tap(find.bySemanticsLabel('Yorum yap'));
      await tester.pumpAndSettle();

      expect(find.text('Bu gönderide yorumlar kapalı.'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });
  });

  group('sharing', () {
    testWidgets('sends the post to the chosen connections', (tester) async {
      serve([fromDefne('p1')]);
      network.people = [elif];
      await pumpApp(tester);

      await tester.tap(find.byTooltip('Paylaş'));
      await tester.pumpAndSettle();
      expect(find.text('Network’e Gönder'), findsOneWidget);
      expect(find.text('Bağlantı seçerek gönderiyi ilet'), findsOneWidget);
      final send = find.widgetWithText(FilledButton, 'Gönder');
      expect(tester.widget<FilledButton>(send).onPressed, isNull);

      await tester.tap(find.text('elif.lens'));
      await tester.pumpAndSettle();
      await tester.tap(send);
      await tester.pumpAndSettle();

      expect(engagement.shares.single.recipientIds, ['user-3']);
      expect(find.text('Gönderildi'), findsOneWidget);
    });

    testWidgets('explains that there is nobody to send to yet', (tester) async {
      serve([fromDefne('p1')]);
      await pumpApp(tester);

      await tester.tap(find.byTooltip('Paylaş'));
      await tester.pumpAndSettle();

      expect(find.text('Henüz bağlantın yok'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Gönder'), findsNothing);
    });

    testWidgets('is not offered for posts meant for connections only', (
      tester,
    ) async {
      serve([fromDefne('p1', visibility: PostVisibility.network)]);
      await pumpApp(tester);

      expect(card(tester).onShare, isNull);
    });
  });

  group('notifications', () {
    AppNotification line(
      String id,
      NotificationKind kind, {
      NetworkUser actor = elif,
      int actorCount = 1,
      String? postId,
      String? requestId,
      String? preview,
      bool read = false,
    }) {
      return AppNotification(
        id: id,
        kind: kind,
        actors: [actor],
        actorCount: actorCount,
        postId: postId,
        requestId: requestId,
        preview: preview,
        read: read,
        createdAt: DateTime.now(),
      );
    }

    bool dot(WidgetTester tester) => tester
        .widget<AppIconButton>(
          find.widgetWithIcon(AppIconButton, Icons.favorite_border),
        )
        .showDot;

    Future<void> openCentre(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Bildirimler'));
      await tester.pumpAndSettle();
    }

    testWidgets('list connection requests, which can be accepted', (
      tester,
    ) async {
      serve([fromDefne('p1')]);
      notifications.items = [
        line('n1', NotificationKind.connectionRequest, requestId: 'r1'),
      ];
      await pumpApp(tester);

      await openCentre(tester);
      expect(
        find.textContaining(
          'sana bağlantı isteği gönderdi.',
          findRichText: true,
        ),
        findsOneWidget,
      );

      await tester.tap(find.widgetWithText(FilledButton, 'Kabul et'));
      await tester.pumpAndSettle();

      expect(network.accepted, ['r1']);
      expect(find.text('Yeni bildirim yok'), findsOneWidget);
    });

    testWidgets('let a request be declined', (tester) async {
      notifications.items = [
        line('n1', NotificationKind.connectionRequest, requestId: 'r1'),
      ];
      await pumpApp(tester);

      await openCentre(tester);
      await tester.tap(find.byTooltip('İsteği reddet'));
      await tester.pumpAndSettle();

      expect(network.removedRequests, ['r1']);
      expect(network.accepted, isEmpty);
      expect(find.text('Yeni bildirim yok'), findsOneWidget);
    });

    testWidgets('say what happened and who else did it', (tester) async {
      notifications.items = [
        line('n1', NotificationKind.like, postId: 'p1', actorCount: 4),
        line(
          'n2',
          NotificationKind.comment,
          postId: 'p1',
          preview: 'Harika mekan seçimi!',
        ),
        line('n3', NotificationKind.share, postId: 'p1'),
        line('n4', NotificationKind.connectionAccepted, read: true),
      ];
      await pumpApp(tester);

      await openCentre(tester);

      for (final text in [
        'elif.lens ve 3 kişi daha gönderini beğendi.',
        'elif.lens yorum yaptı: "Harika mekan seçimi!"',
        'elif.lens gönderini paylaştı.',
        'elif.lens bağlantı isteğini kabul etti.',
      ]) {
        expect(find.textContaining(text, findRichText: true), findsOneWidget);
      }
      // Nothing to answer on these.
      expect(find.widgetWithText(FilledButton, 'Kabul et'), findsNothing);
    });

    testWidgets('show a dot until the centre is opened', (tester) async {
      notifications.items = [line('n1', NotificationKind.like, postId: 'p1')];
      await pumpApp(tester);
      expect(dot(tester), isTrue);

      await openCentre(tester);

      expect(notifications.markedRead, 1);
      expect(dot(tester), isFalse);
    });

    testWidgets('do not mark anything when all is read', (tester) async {
      notifications.items = [
        line('n1', NotificationKind.like, postId: 'p1', read: true),
      ];
      await pumpApp(tester);
      expect(dot(tester), isFalse);

      await openCentre(tester);

      expect(notifications.markedRead, 0);
    });

    testWidgets('light the dot when the socket says so', (tester) async {
      await pumpApp(tester);
      expect(dot(tester), isFalse);

      socket.push(const NotificationsChanged(2));
      await tester.pumpAndSettle();
      expect(dot(tester), isTrue);

      socket.push(const NotificationsChanged(0));
      await tester.pumpAndSettle();
      expect(dot(tester), isFalse);
    });

    testWidgets('load the next page near the end of the list', (tester) async {
      notifications.pageSize = 12;
      notifications.items = [
        for (var i = 0; i < 20; i++)
          line('n$i', NotificationKind.comment, preview: 'yorum $i'),
      ];
      await pumpApp(tester);
      await openCentre(tester);
      expect(find.textContaining('yorum 19', findRichText: true), findsNothing);

      await tester.drag(find.byType(ListView).last, const Offset(0, -600));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).last, const Offset(0, -2000));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('yorum 19', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('let kinds of push be turned off', (tester) async {
      await pumpApp(tester);
      await openCentre(tester);
      await tester.tap(find.byTooltip('Bildirim ayarları'));
      await tester.pumpAndSettle();

      SwitchListTile tile(String title) => tester.widget<SwitchListTile>(
        find.widgetWithText(SwitchListTile, title),
      );
      for (final title in [
        'Beğeniler',
        'Yorumlar',
        'Paylaşımlar',
        'Bağlantı istekleri',
        'Mesajlar',
      ]) {
        expect(tile(title).value, isTrue);
      }

      await tester.tap(find.widgetWithText(SwitchListTile, 'Beğeniler'));
      await tester.pumpAndSettle();

      expect(tile('Beğeniler').value, isFalse);
      expect(tile('Yorumlar').value, isTrue);
      expect(notifications.wanted.wants(PushTopic.likes), isFalse);
      expect(notifications.wanted.wants(PushTopic.messages), isTrue);
    });

    testWidgets('put a switch back when it cannot be saved', (tester) async {
      await pumpApp(tester);
      await openCentre(tester);
      await tester.tap(find.byTooltip('Bildirim ayarları'));
      await tester.pumpAndSettle();
      notifications.error = const NotificationFailure(offline: true);

      await tester.tap(find.widgetWithText(SwitchListTile, 'Mesajlar'));
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<SwitchListTile>(
              find.widgetWithText(SwitchListTile, 'Mesajlar'),
            )
            .value,
        isTrue,
      );
      expect(find.text('Ayar kaydedilemedi. Tekrar dene.'), findsOneWidget);
    });

    testWidgets('offer to try again when they cannot be loaded', (
      tester,
    ) async {
      await pumpApp(tester);
      notifications.error = const NotificationFailure(offline: true);

      await openCentre(tester);
      expect(find.text('Bildirimler yüklenemedi.'), findsOneWidget);

      notifications.error = null;
      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();
      expect(find.text('Yeni bildirim yok'), findsOneWidget);
    });
  });

  group('full screen wall', () {
    Future<void> openWall(WidgetTester tester) async {
      await pumpApp(tester);
      await tester.tap(find.bySemanticsLabel('Kent Duvarı').last);
      await tester.pumpAndSettle();
      expect(find.byType(CityWallScreen), findsOneWidget);
    }

    testWidgets('shows one post at a time and moves between them', (
      tester,
    ) async {
      serve([
        fromDefne('p1', text: 'Birinci', likeCount: 3),
        fromDefne('p2', text: 'İkinci'),
      ]);
      await openWall(tester);

      expect(find.text('Birinci'), findsOneWidget);
      expect(find.text('1/2'), findsOneWidget);
      expect(find.text('Metin'), findsOneWidget);
      expect(find.text('İkinci'), findsNothing);

      await tester.tap(find.byTooltip('Sonraki gönderi'));
      await tester.pumpAndSettle();
      expect(find.text('İkinci'), findsOneWidget);
      expect(find.text('2/2'), findsOneWidget);

      await tester.tap(find.byTooltip('Önceki gönderi'));
      await tester.pumpAndSettle();
      expect(find.text('Birinci'), findsOneWidget);
    });

    testWidgets('likes carry over to the home feed', (tester) async {
      serve([fromDefne('p1', likeCount: 3)]);
      await openWall(tester);

      await tester.tap(find.byTooltip('Beğen'));
      await tester.pumpAndSettle();
      expect(engagement.likes, [(postId: 'p1', liked: true)]);
      expect(find.text('4'), findsOneWidget);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(MecraaApp)),
      );
      container.read(appRouterProvider).go(AppRoutes.home);
      await tester.pumpAndSettle();
      expect(card(tester).isLiked, isTrue);
      expect(card(tester).likeCount, 4);
    });

    testWidgets('says so when the district has no posts', (tester) async {
      await openWall(tester);

      expect(find.text('Kent Duvarı henüz boş'), findsOneWidget);
    });
  });
}
