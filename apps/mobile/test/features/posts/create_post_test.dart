import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mecraa/app.dart';
import 'package:mecraa/core/media/media_image.dart';
import 'package:mecraa/features/auth/data/auth_repository.dart';
import 'package:mecraa/features/auth/data/session_store.dart';
import 'package:mecraa/features/health/data/health_repository.dart';
import 'package:mecraa/features/location/data/district_repository.dart';
import 'package:mecraa/features/location/data/location_service.dart';
import 'package:mecraa/core/media/photo_picker.dart';
import 'package:mecraa/core/media/video_picker.dart';
import 'package:mecraa/features/posts/data/post_repository.dart';
import 'package:mecraa/features/posts/domain/post.dart';
import 'package:mecraa/features/posts/domain/post_failure.dart';
import 'package:mecraa/features/posts/presentation/create_post_screen.dart';
import 'package:mecraa/features/profile/data/profile_repository.dart';
import 'package:mecraa/features/profile/domain/profile.dart';
import 'package:mecraa/features/profile/presentation/my_profile_screen.dart';

import '../../support/fakes.dart';
import '../../support/navigation.dart';

void main() {
  late InMemorySessionStore store;
  late FakeProfileRepository profiles;
  late FakePostRepository posts;
  late FakePhotoPicker picker;
  late FakeVideoPicker videos;

  /// Starts on the profile and opens the composer from its "+" button.
  Future<void> openComposer(WidgetTester tester) async {
    // A phone-sized surface, so the form scrolls like it does on a device.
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
          profileRepositoryProvider.overrideWithValue(profiles),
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
    await showMyProfileIfHome(tester);
    await tester.tap(find.byTooltip('Yeni gönderi'));
    await tester.pumpAndSettle();
    expect(find.byType(CreatePostScreen), findsOneWidget);
  }

  Finder shareAction() => find.widgetWithText(TextButton, 'Paylaş');

  bool shareEnabled(WidgetTester tester) =>
      tester.widget<TextButton>(shareAction()).onPressed != null;

  Future<void> pickFromGallery(WidgetTester tester) async {
    await tester.tap(find.text('Fotoğraf seç'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Galeriden seç'));
    await tester.pumpAndSettle();
  }

  Future<void> switchToText(WidgetTester tester) async {
    await tester.tap(find.text('Metin'));
    await tester.pumpAndSettle();
  }

  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find
          .descendant(
            of: find.byType(CreatePostScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
  }

  setUp(() {
    store = InMemorySessionStore(testSession);
    profiles = FakeProfileRepository(store);
    posts = FakePostRepository();
    picker = FakePhotoPicker();
    videos = FakeVideoPicker();
  });

  testWidgets('shares a photo with a caption and shows it on the profile', (
    tester,
  ) async {
    await openComposer(tester);
    expect(shareEnabled(tester), isFalse);

    await pickFromGallery(tester);
    expect(picker.sources, [PhotoSource.gallery]);
    expect(find.bySemanticsLabel('Seçilen fotoğraf'), findsOneWidget);
    expect(shareEnabled(tester), isTrue);

    await tester.enterText(
      find.widgetWithText(TextField, 'Açıklama'),
      ' Pazar sabahı #kahvekeyfi ',
    );
    await tester.pump();
    expect(find.text('26/2200'), findsOneWidget);

    posts.beforeCreate = () async {
      profiles.stats = const ProfileStats(
        engagementScore: 0,
        postCount: 1,
        networkCount: 0,
      );
    };
    await tester.tap(shareAction());
    await tester.pumpAndSettle();

    expect(posts.uploads.single.name, 'photo.png');
    final (:draft, :mediaId) = posts.created.single;
    expect(mediaId, 'media-1');
    expect(draft.type, PostType.photo);
    expect(draft.text, ' Pazar sabahı #kahvekeyfi ');
    expect(draft.place, isNull);
    expect(draft.visibility, PostVisibility.public);
    expect(draft.commentsEnabled, isTrue);

    expect(find.byType(MyProfileScreen), findsOneWidget);
    expect(find.text('Gönderin paylaşıldı.'), findsOneWidget);
    expect(find.bySemanticsLabel('Fotoğraf gönderisi'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Gönderi: 1')), findsOneWidget);
  });

  testWidgets('shares a text post without uploading anything', (tester) async {
    await openComposer(tester);
    await switchToText(tester);
    expect(shareEnabled(tester), isFalse);

    final field = find.widgetWithText(TextField, 'Metin gönderisi');
    await tester.enterText(field, '   ');
    await tester.pump();
    expect(shareEnabled(tester), isFalse);

    await tester.enterText(field, 'Merhaba Kadıköy');
    await tester.pump();
    expect(find.text('15/280'), findsOneWidget);

    await tester.tap(shareAction());
    await tester.pumpAndSettle();

    expect(posts.uploads, isEmpty);
    final (:draft, :mediaId) = posts.created.single;
    expect(mediaId, isNull);
    expect(draft.type, PostType.text);
    expect(draft.text, 'Merhaba Kadıköy');
    expect(find.byType(MyProfileScreen), findsOneWidget);
    expect(
      find.bySemanticsLabel('Metin gönderisi: Merhaba Kadıköy'),
      findsOneWidget,
    );
  });

  testWidgets('does not accept text past the limit', (tester) async {
    await openComposer(tester);
    await switchToText(tester);
    final field = find.widgetWithText(TextField, 'Metin gönderisi');

    await tester.enterText(field, 'ş' * 280);
    await tester.pump();
    expect(find.text('280/280'), findsOneWidget);

    await tester.enterText(field, 'ş' * 281);
    await tester.pump();
    expect(find.text('280/280'), findsOneWidget);
    expect(tester.widget<TextField>(field).controller!.text.length, 280);
  });

  testWidgets('keeps a photo that was picked when switching to text and back', (
    tester,
  ) async {
    await openComposer(tester);
    await pickFromGallery(tester);

    await switchToText(tester);
    expect(shareEnabled(tester), isFalse);
    await tester.tap(find.text('Fotoğraf'));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Seçilen fotoğraf'), findsOneWidget);
    expect(shareEnabled(tester), isTrue);
  });

  group('video posts', () {
    Future<void> pickVideo(WidgetTester tester) async {
      await tester.tap(find.text('Video'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Video seç'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Galeriden seç'));
      await tester.pumpAndSettle();
    }

    testWidgets('are uploaded, processed and then shared', (tester) async {
      await openComposer(tester);
      await tester.tap(find.text('Video'));
      await tester.pumpAndSettle();
      expect(find.text('En fazla 60 saniye ve 100 MB.'), findsOneWidget);
      expect(shareEnabled(tester), isFalse);

      await tester.tap(find.text('Video seç'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Galeriden seç'));
      await tester.pumpAndSettle();
      expect(videos.sources, [PhotoSource.gallery]);
      expect(find.text('clip.mov • 5.0 MB'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'İlk video');
      await tester.pumpAndSettle();
      await tester.tap(shareAction());
      await tester.pumpAndSettle();

      expect(posts.videoUploads.single.name, 'clip.mov');
      // The post waits for the API to finish processing the video.
      expect(posts.awaitedVideos, ['video-1']);
      final created = posts.created.single;
      expect(created.mediaId, 'video-1');
      expect(created.draft.type, PostType.video);
      expect(created.draft.text, 'İlk video');
      expect(find.byType(CreatePostScreen), findsNothing);
      expect(find.text('Gönderin paylaşıldı.'), findsOneWidget);
    });

    testWidgets('say so when the video could not be processed', (tester) async {
      posts.videoError = const PostFailure(PostFailureCode.videoFailed);
      await openComposer(tester);
      await pickVideo(tester);

      await tester.tap(shareAction());
      await tester.pumpAndSettle();

      expect(
        find.text('Video işlenemedi. Başka bir video dene.'),
        findsOneWidget,
      );
      expect(posts.created, isEmpty);
      expect(find.byType(CreatePostScreen), findsOneWidget);

      // Trying again sends the video again instead of the failed upload.
      posts.videoError = null;
      await tester.tap(shareAction());
      await tester.pumpAndSettle();
      expect(posts.videoUploads, hasLength(2));
      expect(posts.created.single.mediaId, 'video-2');
    });

    testWidgets('refuse a file over the size limit', (tester) async {
      videos.error = const PhotoPickFailure(PhotoPickFailureCode.tooLarge);
      await openComposer(tester);
      await pickVideo(tester);

      expect(
        find.text('Video çok büyük. En çok 100 MB olabilir.'),
        findsOneWidget,
      );
      expect(shareEnabled(tester), isFalse);
    });

    testWidgets('can be removed again', (tester) async {
      await openComposer(tester);
      await pickVideo(tester);

      await tester.tap(find.byTooltip('Videoyu kaldır'));
      await tester.pumpAndSettle();

      expect(find.text('Video seç'), findsOneWidget);
      expect(shareEnabled(tester), isFalse);
    });
  });

  testWidgets('replaces and removes the picked photo', (tester) async {
    await openComposer(tester);
    await pickFromGallery(tester);

    await tester.tap(find.text('Fotoğrafı değiştir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fotoğraf çek'));
    await tester.pumpAndSettle();
    expect(picker.sources, [PhotoSource.gallery, PhotoSource.camera]);

    await tester.tap(find.text('Fotoğrafı kaldır'));
    await tester.pumpAndSettle();
    expect(find.text('Fotoğraf seç'), findsOneWidget);
    expect(shareEnabled(tester), isFalse);
  });

  testWidgets('explains when photo access is denied', (tester) async {
    picker.error = const PhotoPickFailure(PhotoPickFailureCode.denied);
    await openComposer(tester);

    await pickFromGallery(tester);

    expect(find.textContaining('erişim izni yok'), findsOneWidget);
    expect(shareEnabled(tester), isFalse);
  });

  testWidgets('backing out of the picker changes nothing', (tester) async {
    picker.result = null;
    await openComposer(tester);

    await pickFromGallery(tester);

    expect(find.text('Fotoğraf seç'), findsOneWidget);
  });

  group('place', () {
    Future<void> openSheet(WidgetTester tester) async {
      await scrollTo(tester, find.text('Mekan veya işletme ekle'));
      await tester.tap(find.text('Mekan veya işletme ekle'));
      await tester.pumpAndSettle();
    }

    testWidgets('tags a place of the district', (tester) async {
      await openComposer(tester);
      await switchToText(tester);
      await tester.enterText(find.byType(TextField), 'Kahve molası');

      await openSheet(tester);
      expect(find.text('Kadıköy, İstanbul içindeki mekanlar'), findsOneWidget);
      expect(find.text('Montag Coffee'), findsOneWidget);
      expect(find.text('Moda Sahil Parkı'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Mekan adı'),
        'moda',
      );
      // Searching waits for a pause in typing.
      await tester.pump(const Duration(milliseconds: 100));
      expect(posts.placeQueries, ['']);
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      expect(posts.placeQueries, ['', 'moda']);
      expect(find.text('Montag Coffee'), findsNothing);

      await tester.tap(find.text('Moda Sahil Parkı'));
      await tester.pumpAndSettle();
      expect(find.text('Moda Sahil Parkı'), findsOneWidget);
      expect(find.text('Mekan veya işletme ekle'), findsNothing);

      await tester.tap(shareAction());
      await tester.pumpAndSettle();
      final place = posts.created.single.draft.place;
      expect(place, isA<ExistingPlace>());
      expect((place! as ExistingPlace).place.id, modaSahil.id);
    });

    testWidgets('adds a new place by name', (tester) async {
      await openComposer(tester);
      await switchToText(tester);
      await tester.enterText(find.byType(TextField), 'Yeni yer');
      await openSheet(tester);

      final search = find.widgetWithText(TextField, 'Mekan adı');
      await tester.enterText(search, 'a');
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      expect(find.textContaining('mekanını ekle'), findsNothing);

      await tester.enterText(search, '  Yeni   Kafe ');
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      expect(find.text('Eşleşen mekan yok.'), findsOneWidget);
      await tester.tap(find.text('“Yeni Kafe” mekanını ekle'));
      await tester.pumpAndSettle();

      await tester.tap(shareAction());
      await tester.pumpAndSettle();
      final place = posts.created.single.draft.place;
      expect(place, isA<NewPlace>());
      expect(place!.name, 'Yeni Kafe');
    });

    testWidgets('does not offer to add a place that is already listed', (
      tester,
    ) async {
      await openComposer(tester);
      await openSheet(tester);

      await tester.enterText(
        find.widgetWithText(TextField, 'Mekan adı'),
        'montag coffee',
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 300));

      expect(find.text('Montag Coffee'), findsOneWidget);
      expect(find.textContaining('mekanını ekle'), findsNothing);
    });

    testWidgets('removes the chosen place', (tester) async {
      await openComposer(tester);
      await openSheet(tester);
      await tester.tap(find.text('Montag Coffee'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Mekanı kaldır'));
      await tester.pumpAndSettle();

      expect(find.text('Mekan veya işletme ekle'), findsOneWidget);
    });

    testWidgets('explains an empty district and a failed search', (
      tester,
    ) async {
      posts.places = const [];
      await openComposer(tester);
      await openSheet(tester);
      expect(find.textContaining('henüz mekan eklenmemiş'), findsOneWidget);

      posts.placesError = const PostFailure(PostFailureCode.network);
      await tester.enterText(find.widgetWithText(TextField, 'Mekan adı'), 'x');
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      expect(find.text('Mekanlar yüklenemedi.'), findsOneWidget);

      posts.placesError = null;
      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();
      expect(find.text('Mekanlar yüklenemedi.'), findsNothing);
    });
  });

  testWidgets('sends the chosen visibility and comment setting', (
    tester,
  ) async {
    await openComposer(tester);
    await switchToText(tester);
    await tester.enterText(find.byType(TextField), 'Yalnızca bağlantılara');
    await scrollTo(tester, find.text('Yorumlara izin ver'));
    expect(
      find.text(
        "Bu gönderi Kadıköy, İstanbul Kent Duvarı'nda herkesle paylaşılır.",
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Networklerim görebilir'));
    await tester.pumpAndSettle();
    expect(
      find.text('Bu gönderiyi yalnızca Network bağlantıların görür.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Yorumlara izin ver'));
    await tester.pumpAndSettle();

    await tester.tap(shareAction());
    await tester.pumpAndSettle();

    final draft = posts.created.single.draft;
    expect(draft.visibility, PostVisibility.network);
    expect(draft.commentsEnabled, isFalse);
    expect(
      find.bySemanticsLabel(RegExp('Yalnızca networklerin görebilir')),
      findsOneWidget,
    );
  });

  testWidgets('leaves out what the design shows from later phases', (
    tester,
  ) async {
    await openComposer(tester);

    expect(find.textContaining('İzmir'), findsNothing);
    expect(find.text('Networkleri Etiketle'), findsNothing);
  });

  group('leaving', () {
    testWidgets('closes at once when nothing was entered', (tester) async {
      await openComposer(tester);

      await tester.tap(find.byTooltip('Kapat'));
      await tester.pumpAndSettle();

      expect(find.byType(MyProfileScreen), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('asks before dropping a draft', (tester) async {
      await openComposer(tester);
      await switchToText(tester);
      await tester.enterText(find.byType(TextField), 'Yarım kalan');
      await tester.pump();

      await tester.tap(find.byTooltip('Kapat'));
      await tester.pumpAndSettle();
      expect(find.text('Gönderi silinsin mi?'), findsOneWidget);
      await tester.tap(find.text('Düzenlemeye devam et'));
      await tester.pumpAndSettle();
      expect(find.text('Yarım kalan'), findsOneWidget);

      await tester.tap(find.byTooltip('Kapat'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sil'));
      await tester.pumpAndSettle();

      expect(find.byType(MyProfileScreen), findsOneWidget);
      expect(posts.created, isEmpty);
      expect(find.text('Gönderin paylaşıldı.'), findsNothing);
    });

    testWidgets('the system back gesture asks too', (tester) async {
      await openComposer(tester);
      await pickFromGallery(tester);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('Gönderi silinsin mi?'), findsOneWidget);
    });
  });

  group('failures', () {
    testWidgets('keeps the draft and does not upload the photo twice', (
      tester,
    ) async {
      posts.createError = const PostFailure(PostFailureCode.network);
      await openComposer(tester);
      await pickFromGallery(tester);

      await tester.tap(shareAction());
      await tester.pumpAndSettle();
      expect(find.byType(CreatePostScreen), findsOneWidget);
      expect(find.textContaining('Sunucuya ulaşılamadı'), findsOneWidget);
      expect(posts.uploads, hasLength(1));

      posts.createError = null;
      await tester.tap(shareAction());
      await tester.pumpAndSettle();

      expect(posts.uploads, hasLength(1));
      expect(posts.created.map((call) => call.mediaId), ['media-1', 'media-1']);
      expect(find.byType(MyProfileScreen), findsOneWidget);
    });

    testWidgets('uploads again when the API no longer accepts the photo', (
      tester,
    ) async {
      posts.createError = const PostFailure(PostFailureCode.photoRejected);
      await openComposer(tester);
      await pickFromGallery(tester);
      await tester.tap(shareAction());
      await tester.pumpAndSettle();

      posts.createError = null;
      await tester.tap(shareAction());
      await tester.pumpAndSettle();

      expect(posts.uploads, hasLength(2));
      expect(posts.created.last.mediaId, 'media-2');
    });

    testWidgets('explains a rejected photo', (tester) async {
      posts.uploadError = const PostFailure(PostFailureCode.photoTooLarge);
      await openComposer(tester);
      await pickFromGallery(tester);

      await tester.tap(shareAction());
      await tester.pumpAndSettle();

      expect(find.textContaining('En çok 10 MB'), findsOneWidget);
      expect(posts.created, isEmpty);
    });

    testWidgets('drops a place the API no longer has', (tester) async {
      posts.createError = const PostFailure(PostFailureCode.placeUnavailable);
      await openComposer(tester);
      await switchToText(tester);
      await tester.enterText(find.byType(TextField), 'Mekanlı');
      await scrollTo(tester, find.text('Mekan veya işletme ekle'));
      await tester.tap(find.text('Mekan veya işletme ekle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Montag Coffee'));
      await tester.pumpAndSettle();

      await tester.tap(shareAction());
      await tester.pumpAndSettle();

      expect(find.text('Mekan veya işletme ekle'), findsOneWidget);
      expect(find.textContaining('artık kullanılamıyor'), findsOneWidget);
    });

    testWidgets('locks the form while sharing', (tester) async {
      final gate = Completer<void>();
      posts.beforeCreate = () => gate.future;
      await openComposer(tester);
      await switchToText(tester);
      await tester.enterText(find.byType(TextField), 'Bekleyen');
      await tester.pump();

      await tester.tap(shareAction());
      await tester.pump();

      expect(shareEnabled(tester), isFalse);
      await tester.tap(find.byTooltip('Kapat'));
      await tester.pump();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(CreatePostScreen), findsOneWidget);

      gate.complete();
      await tester.pumpAndSettle();
      expect(posts.created, hasLength(1));
      expect(find.byType(MyProfileScreen), findsOneWidget);
    });
  });
}
