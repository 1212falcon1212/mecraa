import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mecraa/app.dart';
import 'package:mecraa/core/formatting/chat_time.dart';
import 'package:mecraa/core/media/media_image.dart';
import 'package:mecraa/core/media/photo_picker.dart';
import 'package:mecraa/core/media/video_picker.dart';
import 'package:mecraa/core/router/app_router.dart';
import 'package:mecraa/core/widgets/app_bottom_nav.dart';
import 'package:mecraa/features/auth/data/auth_repository.dart';
import 'package:mecraa/features/auth/data/session_store.dart';
import 'package:mecraa/features/health/data/health_repository.dart';
import 'package:mecraa/features/location/data/district_repository.dart';
import 'package:mecraa/features/location/data/location_service.dart';
import 'package:mecraa/features/messaging/data/messaging_socket.dart';
import 'package:mecraa/features/messaging/domain/conversation.dart';
import 'package:mecraa/features/messaging/presentation/chat_screen.dart';
import 'package:mecraa/features/messaging/presentation/inbox_screen.dart';
import 'package:mecraa/features/messaging/presentation/media_viewer.dart';
import 'package:mecraa/features/messaging/presentation/presence_widgets.dart';
import 'package:mecraa/features/messaging/presentation/requests_screen.dart';
import 'package:mecraa/features/network/domain/connection.dart';
import 'package:mecraa/features/posts/data/post_repository.dart';
import 'package:mecraa/features/posts/domain/post.dart';
import 'package:mecraa/features/posts/domain/post_failure.dart';
import 'package:mecraa/features/posts/presentation/post_screen.dart';
import 'package:mecraa/features/profile/data/profile_repository.dart';
import 'package:mecraa/features/profile/presentation/user_profile_screen.dart';
import 'package:mecraa/l10n/app_localizations_tr.dart';

import '../../support/fakes.dart';

const _defne = NetworkUser(id: 'user-2', username: 'defne.kaya');

void main() {
  late InMemorySessionStore store;
  late FakeMessagingRepository messaging;
  late FakeMessagingSocket socket;
  late FakeNetworkRepository network;
  late FakePostRepository posts;
  late FakePhotoPicker picker;
  late FakeVideoPicker videoPicker;

  // Just now, so that it is today whenever the tests run.
  final recent = DateTime.now().subtract(const Duration(seconds: 5));

  Conversation withDefne({
    int unreadCount = 0,
    ChatMessage? lastMessage,
    bool canSend = true,
    bool awaitingAcceptance = false,
  }) {
    return Conversation(
      id: 'c1',
      peer: _defne,
      unreadCount: unreadCount,
      lastMessage:
          lastMessage ?? testMessage('m1', 'Kahve molası?', createdAt: recent),
      canSend: canSend,
      awaitingAcceptance: awaitingAcceptance,
    );
  }

  Conversation withElif({int unreadCount = 0}) {
    return Conversation(
      id: 'c2',
      peer: elif,
      unreadCount: unreadCount,
      lastMessage: testMessage(
        'e1',
        'Yarın geçerim',
        conversationId: 'c2',
        senderId: testUser.id,
        createdAt: recent.subtract(const Duration(days: 1)),
      ),
    );
  }

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...socialOverrides(
            network: network,
            messaging: messaging,
            socket: socket,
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
          videoPickerProvider.overrideWithValue(videoPicker),
          mediaImageResolverProvider.overrideWithValue(
            (url) => MemoryImage(tinyPng),
          ),
        ],
        child: const MecraaApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  GoRouterLike router(WidgetTester tester) => GoRouterLike(
    ProviderScope.containerOf(tester.element(find.byType(MecraaApp)))
        .read(appRouterProvider),
  );

  Future<void> openInbox(WidgetTester tester) async {
    await pumpApp(tester);
    await tester.tap(find.bySemanticsLabel(RegExp('^Mesajlar')));
    await tester.pumpAndSettle();
    expect(find.byType(InboxScreen), findsOneWidget);
  }

  Future<void> openChat(WidgetTester tester) async {
    await openInbox(tester);
    await tester.tap(find.text('defne.kaya'));
    await tester.pumpAndSettle();
    expect(find.byType(ChatScreen), findsOneWidget);
  }

  setUp(() {
    store = InMemorySessionStore(testSession);
    messaging = FakeMessagingRepository();
    socket = FakeMessagingSocket();
    network = FakeNetworkRepository();
    posts = FakePostRepository();
    picker = FakePhotoPicker();
    videoPicker = FakeVideoPicker();
  });

  group('message list', () {
    testWidgets('shows each conversation with its last message', (
      tester,
    ) async {
      messaging.conversations = [withDefne(unreadCount: 2), withElif()];
      await openInbox(tester);

      expect(find.text('defne.kaya'), findsOneWidget);
      expect(find.text('Kahve molası?'), findsOneWidget);
      expect(
        find.text(formatInboxTime(AppLocalizationsTr(), recent)),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp('2 okunmamış mesaj')),
        findsOneWidget,
      );
      // One's own last message says so, and yesterday is named.
      expect(find.text('Sen: Yarın geçerim'), findsOneWidget);
      expect(find.text('Dün'), findsOneWidget);
    });

    testWidgets('counts unread messages on the navigation bar', (tester) async {
      messaging.conversations = [
        withDefne(unreadCount: 2),
        withElif(unreadCount: 1),
      ];
      await pumpApp(tester);

      expect(
        tester.widget<AppBottomNav>(find.byType(AppBottomNav)).unreadMessages,
        3,
      );
      expect(find.bySemanticsLabel('Mesajlar, 3'), findsOneWidget);
    });

    testWidgets('explains an empty list', (tester) async {
      await openInbox(tester);

      expect(find.text('Henüz mesajın yok'), findsOneWidget);
    });

    testWidgets('filters by name', (tester) async {
      messaging.conversations = [withDefne(), withElif()];
      await openInbox(tester);

      await tester.enterText(find.byType(TextField), 'ELİF'.toLowerCase());
      await tester.pump();
      expect(find.text('defne.kaya'), findsNothing);
      expect(find.text('elif.lens'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'kimse');
      await tester.pump();
      expect(find.text('Eşleşen sohbet bulunamadı'), findsOneWidget);
    });

    testWidgets('offers to try again when it cannot load', (tester) async {
      messaging.error = const MessagingFailure(MessagingFailureCode.network);
      await openInbox(tester);
      expect(find.text('Mesajlar yüklenemedi.'), findsOneWidget);

      messaging
        ..error = null
        ..conversations = [withDefne()];
      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();
      expect(find.text('defne.kaya'), findsOneWidget);
    });

    testWidgets('moves a conversation up when a message arrives', (
      tester,
    ) async {
      messaging.conversations = [withDefne(), withElif()];
      await openInbox(tester);

      final fresh = testMessage(
        'e2',
        'Geldim!',
        conversationId: 'c2',
        senderId: elif.id,
      );
      socket.push(
        ConversationChanged(
          Conversation(
            id: 'c2',
            peer: elif,
            unreadCount: 1,
            lastMessage: fresh,
          ),
          fresh,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Geldim!'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('elif.lens')).dy,
        lessThan(tester.getTopLeft(find.text('defne.kaya')).dy),
      );
      expect(find.bySemanticsLabel('Mesajlar, 1'), findsOneWidget);
    });

    testWidgets('loads again after the socket reconnects', (tester) async {
      messaging.conversations = [withDefne()];
      await openInbox(tester);
      socket.push(const MessagingConnected());
      await tester.pumpAndSettle();

      messaging.conversations = [withDefne(), withElif()];
      socket.push(const MessagingConnected());
      await tester.pumpAndSettle();

      expect(find.text('elif.lens'), findsOneWidget);
    });
  });

  group('chat', () {
    testWidgets('shows the thread and marks it read', (tester) async {
      messaging.conversations = [withDefne(unreadCount: 2)];
      messaging.threads['c1'] = [
        testMessage('m2', 'Kahve molası?', createdAt: recent),
        testMessage(
          'm1',
          'Selam Defne',
          senderId: testUser.id,
          createdAt: recent.subtract(const Duration(days: 1, minutes: 2)),
        ),
      ];
      await openChat(tester);

      expect(find.text('Kahve molası?'), findsOneWidget);
      expect(find.text('Selam Defne'), findsOneWidget);
      expect(find.text('BUGÜN'), findsOneWidget);
      expect(find.text('DÜN'), findsOneWidget);
      // The older message is above the newer one.
      expect(
        tester.getTopLeft(find.text('Selam Defne')).dy,
        lessThan(tester.getTopLeft(find.text('Kahve molası?')).dy),
      );
      expect(messaging.read, ['c1']);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp('2 okunmamış mesaj')), findsNothing);
    });

    testWidgets('sends a message', (tester) async {
      messaging.conversations = [withDefne()];
      messaging.threads['c1'] = [testMessage('m1', 'Kahve molası?')];
      await openChat(tester);

      await tester.enterText(find.byType(TextField), '  Geliyorum  ');
      await tester.tap(find.byTooltip('Gönder'));
      await tester.pumpAndSettle();

      expect(messaging.sent, [(conversationId: 'c1', text: 'Geliyorum')]);
      expect(find.text('Geliyorum'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        isEmpty,
      );

      // Nothing but spaces is not a message.
      await tester.enterText(find.byType(TextField), '   ');
      await tester.tap(find.byTooltip('Gönder'));
      await tester.pumpAndSettle();
      expect(messaging.sent, hasLength(1));
    });

    testWidgets('keeps the text when sending fails', (tester) async {
      messaging.conversations = [withDefne()];
      messaging.sendError = const MessagingFailure(
        MessagingFailureCode.network,
      );
      await openChat(tester);

      await tester.enterText(find.byType(TextField), 'Geliyorum');
      await tester.tap(find.byTooltip('Gönder'));
      await tester.pumpAndSettle();

      expect(
        find.text('Bağlantı kurulamadı. İnternetini kontrol edip tekrar dene.'),
        findsOneWidget,
      );
      expect(find.text('Geliyorum'), findsOneWidget);
    });

    testWidgets('shows a message the moment it arrives', (tester) async {
      messaging.conversations = [withDefne()];
      messaging.threads['c1'] = [testMessage('m1', 'Kahve molası?')];
      await openChat(tester);
      messaging.read.clear();

      final fresh = testMessage('m2', 'Moda’dayım');
      socket.push(
        ConversationChanged(
          withDefne(unreadCount: 1, lastMessage: fresh),
          fresh,
        ),
      );
      // The same event twice does not double the message.
      socket.push(
        ConversationChanged(
          withDefne(unreadCount: 1, lastMessage: fresh),
          fresh,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Moda’dayım'), findsOneWidget);
      // Seen as it arrives, so it does not count as unread.
      expect(messaging.read, contains('c1'));
    });

    testWidgets('leaves messages of other conversations out', (tester) async {
      messaging.conversations = [withDefne()];
      await openChat(tester);

      final other = testMessage('e9', 'Başka sohbet', conversationId: 'c2');
      socket.push(
        ConversationChanged(
          Conversation(id: 'c2', peer: elif, lastMessage: other),
          other,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Başka sohbet'), findsNothing);
    });

    testWidgets('loads older messages when scrolled back', (tester) async {
      messaging.conversations = [withDefne()];
      messaging.pageSize = 20;
      messaging.threads['c1'] = [
        for (var i = 40; i >= 1; i--)
          testMessage(
            'm$i',
            'Mesaj $i',
            createdAt: recent.subtract(Duration(minutes: 41 - i)),
          ),
      ];
      await openChat(tester);
      expect(find.text('Mesaj 40'), findsOneWidget);

      await tester.dragUntilVisible(
        find.text('Mesaj 1'),
        find.byType(ListView),
        const Offset(0, 400),
        maxIteration: 60,
      );
      await tester.pumpAndSettle();
      expect(find.text('Mesaj 1'), findsOneWidget);
    });

    testWidgets('explains why writing has to wait for acceptance', (
      tester,
    ) async {
      messaging.conversations = [
        withDefne(canSend: false, awaitingAcceptance: true),
      ];
      await openChat(tester);

      expect(find.byType(TextField), findsNothing);
      expect(
        find.text(
          'defne.kaya mesajını kabul edince yazmaya devam edebilirsin.',
        ),
        findsOneWidget,
      );

      // Accepted on the other side: the field comes back.
      socket.push(ConversationChanged(withDefne()));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('closes the field after the single message to a stranger', (
      tester,
    ) async {
      messaging.conversations = [withDefne()];
      await openChat(tester);
      messaging.byUser['user-2'] = withDefne(
        canSend: false,
        awaitingAcceptance: true,
      );

      await tester.enterText(find.byType(TextField), 'Merhaba');
      await tester.tap(find.byTooltip('Gönder'));
      await tester.pumpAndSettle();

      expect(find.text('Merhaba'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('deletes the conversation for the user only', (tester) async {
      messaging.conversations = [withDefne()];
      await openChat(tester);

      await tester.tap(find.byTooltip('Sohbet seçenekleri'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sohbeti sil'));
      await tester.pumpAndSettle();
      expect(find.text('Sohbet silinsin mi?'), findsOneWidget);
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();
      expect(messaging.cleared, isEmpty);

      await tester.tap(find.byTooltip('Sohbet seçenekleri'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sohbeti sil'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Sohbeti sil'));
      await tester.pumpAndSettle();

      expect(messaging.cleared, ['c1']);
      expect(find.byType(InboxScreen), findsOneWidget);
      expect(find.text('defne.kaya'), findsNothing);
      expect(find.text('Sohbet silindi.'), findsOneWidget);
    });

    testWidgets('blocks the other person and stops writing', (tester) async {
      messaging.conversations = [withDefne()];
      await openChat(tester);
      messaging.byUser['user-2'] = withDefne(canSend: false);

      await tester.tap(find.byTooltip('Sohbet seçenekleri'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Engelle'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Engelle'));
      await tester.pumpAndSettle();

      expect(network.blocked, ['user-2']);
      // The thread stays; only the field goes.
      expect(find.byType(ChatScreen), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(
        find.text('Bu sohbete şu anda mesaj gönderemezsin.'),
        findsOneWidget,
      );
    });

    testWidgets('opens the other person’s profile from the menu', (
      tester,
    ) async {
      messaging.conversations = [withDefne()];
      await openChat(tester);

      await tester.tap(find.byTooltip('Sohbet seçenekleri'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Profili gör'));
      await tester.pumpAndSettle();

      expect(find.byType(UserProfileScreen), findsOneWidget);
    });

    testWidgets('shows a shared post and opens it', (tester) async {
      final shared = testPost(
        'p1',
        text: 'Moda sahilinde gün batımı',
        authorId: 'user-3',
        authorUsername: 'elif.lens',
      );
      posts.byUser['elif.lens'] = [shared];
      messaging.conversations = [withDefne()];
      messaging.threads['c1'] = [
        ChatMessage(
          id: 'm2',
          conversationId: 'c1',
          senderId: 'user-2',
          type: ChatMessageType.post,
          post: shared,
          createdAt: recent,
        ),
        ChatMessage(
          id: 'm1',
          conversationId: 'c1',
          senderId: 'user-2',
          type: ChatMessageType.post,
          createdAt: recent.subtract(const Duration(minutes: 1)),
        ),
      ];
      await openChat(tester);

      expect(find.text('Moda sahilinde gün batımı'), findsOneWidget);
      expect(find.text('elif.lens'), findsOneWidget);
      // A post that is gone leaves a note behind.
      expect(find.text('Bu gönderi artık görüntülenemiyor.'), findsOneWidget);

      await tester.tap(find.text('Moda sahilinde gün batımı'));
      await tester.pumpAndSettle();
      expect(find.byType(PostScreen), findsOneWidget);
    });

    testWidgets('needs a conversation to open', (tester) async {
      await pumpApp(tester);
      unawaited(router(tester).push(AppRoutes.chat('c1')));
      await tester.pumpAndSettle();

      expect(find.byType(ChatScreen), findsNothing);
      expect(find.byType(InboxScreen), findsOneWidget);
    });
  });

  group('request box', () {
    const stranger = NetworkUser(id: 'user-9', username: 'mert.aksoy');
    Conversation request() => Conversation(
      id: 'r1',
      peer: stranger,
      isRequest: true,
      unreadCount: 1,
      lastMessage: testMessage(
        'r-m1',
        'Selam, tanışabilir miyiz?',
        conversationId: 'r1',
        senderId: 'user-9',
        createdAt: recent,
      ),
    );

    Future<void> openRequest(WidgetTester tester) async {
      messaging.requestBox = [request()];
      messaging.threads['r1'] = [request().lastMessage!];
      await openInbox(tester);
      await tester.tap(find.text('Mesaj istekleri'));
      await tester.pumpAndSettle();
      expect(find.byType(RequestsScreen), findsOneWidget);
      await tester.tap(find.text('mert.aksoy'));
      await tester.pumpAndSettle();
      expect(find.byType(ChatScreen), findsOneWidget);
    }

    testWidgets('is offered from the message list only when it has requests', (
      tester,
    ) async {
      await openInbox(tester);
      expect(find.text('Mesaj istekleri'), findsNothing);

      // A stranger writes: the entry appears, the list stays as it was.
      socket.push(ConversationChanged(request(), request().lastMessage));
      await tester.pumpAndSettle();
      expect(find.text('Mesaj istekleri'), findsOneWidget);
      expect(find.text('1 istek'), findsOneWidget);
      expect(find.text('mert.aksoy'), findsNothing);
      // Requests do not count as unread messages.
      expect(find.bySemanticsLabel(RegExp('^Mesajlar.*1')), findsNothing);
    });

    testWidgets('shows the message with the choices instead of a field', (
      tester,
    ) async {
      await openRequest(tester);

      expect(find.text('Selam, tanışabilir miyiz?'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Kabul et'), findsOneWidget);
      expect(find.text('Sil'), findsOneWidget);
      expect(find.text('Engelle'), findsOneWidget);
    });

    testWidgets('accepting opens the conversation for writing', (tester) async {
      await openRequest(tester);
      messaging.byUser['user-9'] = const Conversation(id: 'r1', peer: stranger);

      await tester.tap(find.text('Kabul et'));
      await tester.pumpAndSettle();

      expect(messaging.accepted, ['r1']);
      expect(find.text('İstek kabul edildi.'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Kabul et'), findsNothing);

      // Back in the box nothing waits any more.
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Bekleyen istek yok'), findsOneWidget);
    });

    testWidgets('deleting takes the request away', (tester) async {
      await openRequest(tester);

      await tester.tap(find.text('Sil'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sohbeti sil'));
      await tester.pumpAndSettle();

      expect(messaging.cleared, ['r1']);
      expect(find.byType(RequestsScreen), findsOneWidget);
      expect(find.text('mert.aksoy'), findsNothing);
    });

    testWidgets('blocks the sender from the request', (tester) async {
      await openRequest(tester);

      await tester.tap(find.text('Engelle'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Engelle'));
      await tester.pumpAndSettle();

      expect(network.blocked, ['user-9']);
    });
  });

  group('photos and videos', () {
    // The picture of a photo message in the open thread.
    final photoBubble = find.descendant(
      of: find.byType(ChatScreen),
      matching: find.byType(Ink),
    );

    ChatMessage photoFrom(String senderId, {bool viewOnce = false}) {
      return ChatMessage(
        id: 'p1',
        conversationId: 'c1',
        senderId: senderId,
        type: ChatMessageType.photo,
        viewOnce: viewOnce,
        media: viewOnce
            ? null
            : const PostMediaAsset(
                id: 'a1',
                url: 'https://media.test/a1.jpg',
                width: 30,
                height: 40,
              ),
        createdAt: recent,
      );
    }

    Future<void> openAttach(WidgetTester tester) async {
      messaging.conversations = [withDefne()];
      await openChat(tester);
      await tester.tap(find.byTooltip('Fotoğraf ya da video gönder'));
      await tester.pumpAndSettle();
    }

    testWidgets('sends a photo from the gallery', (tester) async {
      await openAttach(tester);
      await tester.tap(find.text('Fotoğraf seç'));
      await tester.pumpAndSettle();

      expect(picker.sources, [PhotoSource.gallery]);
      expect(posts.uploads, hasLength(1));
      expect(messaging.sentMedia, [
        (conversationId: 'c1', mediaId: 'media-1', viewOnce: false),
      ]);
      expect(photoBubble, findsOneWidget);
    });

    testWidgets('sends a video once it has been processed', (tester) async {
      await openAttach(tester);
      await tester.tap(find.text('Video seç'));
      await tester.pumpAndSettle();

      expect(posts.videoUploads, hasLength(1));
      expect(posts.awaitedVideos, hasLength(1));
      expect(messaging.sentMedia.single.viewOnce, isFalse);
    });

    testWidgets('sends a view-once photo without showing it', (tester) async {
      await openAttach(tester);
      await tester.tap(find.text('Tek gösterimlik gönder'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fotoğraf çek'));
      await tester.pumpAndSettle();

      expect(picker.sources, [PhotoSource.camera]);
      expect(messaging.sentMedia.single.viewOnce, isTrue);
      expect(find.text('Tek gösterimlik fotoğraf'), findsOneWidget);
      expect(find.text('Gönderildi'), findsOneWidget);
    });

    testWidgets('sends nothing when the user backs out', (tester) async {
      picker.result = null;
      await openAttach(tester);
      await tester.tap(find.text('Fotoğraf seç'));
      await tester.pumpAndSettle();

      expect(posts.uploads, isEmpty);
      expect(messaging.sentMedia, isEmpty);
    });

    testWidgets('says so when the upload fails', (tester) async {
      posts.uploadError = const PostFailure(PostFailureCode.network);
      await openAttach(tester);
      await tester.tap(find.text('Fotoğraf seç'));
      await tester.pumpAndSettle();

      expect(find.text('Medya gönderilemedi. Tekrar dene.'), findsOneWidget);
      expect(messaging.sentMedia, isEmpty);
    });

    testWidgets('opens a received photo over the whole screen', (tester) async {
      messaging.conversations = [withDefne()];
      messaging.threads['c1'] = [photoFrom('user-2')];
      await openChat(tester);

      await tester.tap(photoBubble);
      await tester.pumpAndSettle();
      expect(find.byType(MediaViewer), findsOneWidget);

      await tester.tap(find.byTooltip('Kapat'));
      await tester.pumpAndSettle();
      expect(find.byType(MediaViewer), findsNothing);
    });

    testWidgets('opens a view-once photo a single time', (tester) async {
      messaging.conversations = [withDefne()];
      messaging.threads['c1'] = [photoFrom('user-2', viewOnce: true)];
      messaging.onceBytes = tinyPng;
      await openChat(tester);
      expect(find.text('Görmek için dokun'), findsOneWidget);

      await tester.tap(find.text('Tek gösterimlik fotoğraf'));
      await tester.pumpAndSettle();
      expect(messaging.openedOnce, ['p1']);
      expect(find.byType(MediaViewer), findsOneWidget);

      await tester.tap(find.byTooltip('Kapat'));
      await tester.pumpAndSettle();
      expect(find.text('Açıldı'), findsOneWidget);

      // It cannot be asked for again.
      await tester.tap(find.text('Tek gösterimlik fotoğraf'));
      await tester.pumpAndSettle();
      expect(messaging.openedOnce, ['p1']);
    });

    testWidgets('explains a view-once photo that was opened elsewhere', (
      tester,
    ) async {
      messaging.conversations = [withDefne()];
      messaging.threads['c1'] = [photoFrom('user-2', viewOnce: true)];
      messaging.openOnceError = const MessagingFailure(
        MessagingFailureCode.alreadyOpened,
      );
      await openChat(tester);

      await tester.tap(find.text('Tek gösterimlik fotoğraf'));
      await tester.pumpAndSettle();

      expect(find.text('Bu mesaj daha önce açıldı.'), findsOneWidget);
      expect(find.text('Açıldı'), findsOneWidget);
      expect(find.byType(MediaViewer), findsNothing);
    });

    testWidgets('shows the sender when their view-once photo was opened', (
      tester,
    ) async {
      final mine = photoFrom(testUser.id, viewOnce: true);
      messaging.conversations = [withDefne()];
      messaging.threads['c1'] = [mine];
      await openChat(tester);
      expect(find.text('Gönderildi'), findsOneWidget);

      // The sender cannot open their own.
      await tester.tap(find.text('Tek gösterimlik fotoğraf'));
      await tester.pumpAndSettle();
      expect(messaging.openedOnce, isEmpty);

      socket.push(ConversationChanged(withDefne(), mine.asOpened()));
      await tester.pumpAndSettle();
      expect(find.text('Açıldı'), findsOneWidget);
    });

    testWidgets('names media in the message list', (tester) async {
      messaging.conversations = [
        withDefne(lastMessage: photoFrom(testUser.id)),
      ];
      await openInbox(tester);
      expect(find.text('Sen: Fotoğraf'), findsOneWidget);
    });
  });

  group('presence', () {
    testWidgets('lists the connections who are online and marks their row', (
      tester,
    ) async {
      messaging.conversations = [withDefne(), withElif()];
      messaging.presenceNow = const Presence(online: [_defne]);
      await openInbox(tester);

      expect(find.text('Aktif Networkler'), findsOneWidget);
      // In the strip and in the list.
      expect(find.text('defne.kaya'), findsNWidgets(2));
      // The strip's heading and defne's row carry the mark; elif's does not.
      expect(find.byType(OnlineDot), findsNWidgets(2));
    });

    testWidgets('has no strip when nobody is online', (tester) async {
      messaging.conversations = [withDefne()];
      await openInbox(tester);
      expect(find.text('Aktif Networkler'), findsNothing);
      expect(find.byType(OnlineDot), findsNothing);
    });

    testWidgets('follows people coming and going', (tester) async {
      messaging.conversations = [withDefne()];
      await openInbox(tester);

      messaging.presenceNow = const Presence(online: [_defne]);
      socket.push(const PresenceChanged('user-2', online: true));
      await tester.pumpAndSettle();
      expect(find.text('Aktif Networkler'), findsOneWidget);

      socket.push(const PresenceChanged('user-2', online: false));
      await tester.pumpAndSettle();
      expect(find.text('Aktif Networkler'), findsNothing);
    });

    testWidgets('opens the conversation from the strip', (tester) async {
      messaging.presenceNow = const Presence(online: [_defne]);
      await openInbox(tester);

      await tester.tap(find.text('defne.kaya'));
      await tester.pumpAndSettle();

      expect(messaging.opened, ['user-2']);
      expect(find.byType(ChatScreen), findsOneWidget);
      expect(find.text('Çevrimiçi'), findsOneWidget);
    });

    testWidgets('says nothing in a chat with someone who is away', (
      tester,
    ) async {
      messaging.conversations = [withDefne()];
      await openChat(tester);
      expect(find.text('Çevrimiçi'), findsNothing);
    });

    testWidgets('can be turned off, which also hides everyone else', (
      tester,
    ) async {
      messaging.conversations = [withDefne()];
      messaging.presenceNow = const Presence(online: [_defne]);
      await openInbox(tester);

      await tester.tap(find.byTooltip('Mesaj ayarları'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isTrue,
      );
      await tester.tap(find.text('Çevrimiçi durumumu göster'));
      await tester.pumpAndSettle();

      expect(messaging.presenceChanges, [false]);
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isFalse,
      );
      expect(find.text('Aktif Networkler'), findsNothing);
    });

    testWidgets('says so when the setting cannot be saved', (tester) async {
      messaging.presenceError = const MessagingFailure(
        MessagingFailureCode.network,
      );
      await openInbox(tester);
      await tester.tap(find.byTooltip('Mesaj ayarları'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Çevrimiçi durumumu göster'));
      await tester.pumpAndSettle();

      expect(find.text('Ayar kaydedilemedi. Tekrar dene.'), findsOneWidget);
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isTrue,
      );
    });
  });

  group('from a profile', () {
    testWidgets('starts a conversation', (tester) async {
      await pumpApp(tester);
      unawaited(router(tester).push(AppRoutes.userProfile('defne.kaya')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Mesaj Gönder'));
      await tester.pumpAndSettle();

      expect(messaging.opened, ['user-2']);
      expect(find.byType(ChatScreen), findsOneWidget);
      expect(find.text('Sohbeti başlat'), findsOneWidget);
    });

    testWidgets('says so when the conversation cannot be opened', (
      tester,
    ) async {
      messaging.error = const MessagingFailure(MessagingFailureCode.notFound);
      await pumpApp(tester);
      unawaited(router(tester).push(AppRoutes.userProfile('defne.kaya')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Mesaj Gönder'));
      await tester.pumpAndSettle();

      expect(find.byType(ChatScreen), findsNothing);
      expect(find.text('Bu sohbet artık yok.'), findsOneWidget);
    });
  });

  group('socket frames', () {
    test('report presence', () {
      final event = parseMessagingEvent(
        '{"type":"presence","userId":"user-2","online":true}',
      );
      expect(event, isA<PresenceChanged>());
      expect((event! as PresenceChanged).userId, 'user-2');
      expect((event as PresenceChanged).online, isTrue);
      expect(parseMessagingEvent('{"type":"presence","userId":7}'), isNull);
    });

    test('report the unread notifications', () {
      final event = parseMessagingEvent(
        '{"type":"notification","unreadCount":3}',
      );
      expect((event! as NotificationsChanged).unreadCount, 3);
      expect(parseMessagingEvent('{"type":"notification"}'), isNull);
    });

    test('become events', () {
      expect(
        parseMessagingEvent('{"type":"ready"}'),
        isA<MessagingConnected>(),
      );

      final event = parseMessagingEvent('''
        {"type":"conversation",
         "conversation":{"id":"c1","state":"active","unreadCount":1,
           "canSend":true,"awaitingAcceptance":false,
           "peer":{"id":"user-2","username":"defne.kaya",
             "displayName":null,"avatarUrl":null},
           "lastMessage":null},
         "message":{"id":"m1","conversationId":"c1","senderId":"user-2",
           "type":"text","text":"Selam","post":null,
           "createdAt":"2026-12-05T09:06:00.000Z"}}''');
      expect(event, isA<ConversationChanged>());
      final changed = event! as ConversationChanged;
      expect(changed.conversation.unreadCount, 1);
      expect(changed.message?.text, 'Selam');
    });

    test('are ignored when they make no sense', () {
      expect(parseMessagingEvent('not json'), isNull);
      expect(parseMessagingEvent('[1,2]'), isNull);
      expect(parseMessagingEvent('{"type":"something-new"}'), isNull);
      expect(parseMessagingEvent('{"type":"conversation"}'), isNull);
    });

    test('come from the API host', () {
      expect(
        ApiMessagingSocket.socketUrl('http://localhost:3100').toString(),
        'ws://localhost:3100/ws',
      );
      expect(
        ApiMessagingSocket.socketUrl('https://api.mecraa.com').toString(),
        'wss://api.mecraa.com/ws',
      );
    });
  });

  group('times', () {
    final l10n = AppLocalizationsTr();
    final now = DateTime(2026, 12, 5, 15, 30);

    test('in the message list get shorter with age', () {
      expect(
        formatInboxTime(l10n, DateTime(2026, 12, 5, 9, 6), now: now),
        '09:06',
      );
      expect(
        formatInboxTime(l10n, DateTime(2026, 12, 4, 23, 59), now: now),
        'Dün',
      );
      expect(formatInboxTime(l10n, DateTime(2026, 11, 30, 9), now: now), 'Pzt');
      expect(
        formatInboxTime(l10n, DateTime(2026, 11, 22, 9), now: now),
        '22 Kas',
      );
    });

    test('head the days of a thread', () {
      expect(
        formatChatDay(l10n, DateTime(2026, 12, 5, 0, 1), now: now),
        'BUGÜN',
      );
      expect(formatChatDay(l10n, DateTime(2026, 12, 4, 9), now: now), 'Dün');
      expect(
        formatChatDay(l10n, DateTime(2026, 11, 22, 9), now: now),
        '22 Kasım 2026',
      );
      expect(
        isSameChatDay(DateTime(2026, 12, 5, 0, 1), DateTime(2026, 12, 5, 23)),
        isTrue,
      );
      expect(
        isSameChatDay(DateTime(2026, 12, 4, 23, 59), DateTime(2026, 12, 5)),
        isFalse,
      );
    });
  });
}

/// The part of the router the tests use.
extension type GoRouterLike(dynamic _router) {
  Future<Object?> push(String location) =>
      (_router.push(location) as Future<Object?>);
}
