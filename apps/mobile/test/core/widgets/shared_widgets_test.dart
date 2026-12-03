import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mecraa/core/formatting/count_format.dart';
import 'package:mecraa/core/theme/app_theme.dart';
import 'package:mecraa/core/widgets/app_bottom_nav.dart';
import 'package:mecraa/core/widgets/app_icon_button.dart';
import 'package:mecraa/core/widgets/card_avatar.dart';
import 'package:mecraa/core/widgets/connection_button.dart';
import 'package:mecraa/core/widgets/post_card.dart';
import 'package:mecraa/core/widgets/post_media.dart';
import 'package:mecraa/core/widgets/services_sheet.dart';
import 'package:mecraa/features/component_gallery/presentation/component_gallery_screen.dart';

import 'widget_harness.dart';

void main() {
  group('formatting', () {
    test('counts use Turkish grouping', () {
      expect(formatCount(864), '864');
      expect(formatCount(1482), '1.482');
      expect(formatCount(1250000), '1.250.000');
    });

    test('media durations are m:ss', () {
      expect(formatMediaDuration(const Duration(seconds: 24)), '0:24');
      expect(formatMediaDuration(const Duration(seconds: 125)), '2:05');
    });
  });

  group('CardAvatar', () {
    test('every size is a vertical card at 2:3 or 3:4', () {
      for (final size in CardAvatarSize.values) {
        final ratio = size.width / size.height;
        expect(ratio, lessThan(1), reason: '${size.name} must be portrait');
        expect(
          [2 / 3, 3 / 4].any((r) => (ratio - r).abs() < 0.001),
          isTrue,
          reason: '${size.name} is $ratio',
        );
      }
    });

    testWidgets('renders at the declared size in every ring state', (
      tester,
    ) async {
      for (final size in CardAvatarSize.values) {
        for (final ring in CardAvatarRing.values) {
          await tester.pumpWidget(
            harness(CardAvatar(name: 'defne.kaya', size: size, ring: ring)),
          );
          expect(
            tester.getSize(find.byType(CardAvatar)),
            Size(size.width, size.height),
          );
        }
      }
    });

    testWidgets('is never clipped to a circle', (tester) async {
      await tester.pumpWidget(harness(const CardAvatar(name: 'defne.kaya')));

      expect(find.byType(CircleAvatar), findsNothing);
      expect(find.byType(ClipOval), findsNothing);
    });

    testWidgets('shows the initial when there is no image', (tester) async {
      await tester.pumpWidget(harness(const CardAvatar(name: 'defne.kaya')));

      expect(find.text('D'), findsOneWidget);
    });

    testWidgets('shows the add badge and reports taps', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        harness(
          CardAvatar(
            name: 'sahin',
            size: CardAvatarSize.story,
            showAddBadge: true,
            onTap: () => taps++,
          ),
        ),
      );

      expect(find.byIcon(Icons.add), findsOneWidget);
      await tester.tap(find.byType(CardAvatar));
      expect(taps, 1);
    });
  });

  group('AppIconButton', () {
    testWidgets('reports taps and exposes its label', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        harness(
          AppIconButton(
            icon: Icons.search,
            label: 'Ara',
            onPressed: () => taps++,
          ),
        ),
      );

      expect(find.byTooltip('Ara'), findsOneWidget);
      await tester.tap(find.byType(AppIconButton));
      expect(taps, 1);
    });
  });

  group('ConnectionButton', () {
    const labels = {
      NetworkConnectionStatus.none: 'Network',
      NetworkConnectionStatus.requestSent: 'İstek gönderildi',
      NetworkConnectionStatus.requestReceived: 'Kabul et',
      NetworkConnectionStatus.connected: 'UnNetwork',
    };

    for (final MapEntry(key: status, value: label) in labels.entries) {
      testWidgets('${status.name} shows "$label" and reports taps', (
        tester,
      ) async {
        var taps = 0;
        await tester.pumpWidget(
          harness(ConnectionButton(status: status, onPressed: () => taps++)),
        );

        expect(find.text(label), findsOneWidget);
        await tester.tap(find.byType(ConnectionButton));
        expect(taps, 1);
      });
    }

    testWidgets('covers all four states of a two-sided connection', (
      tester,
    ) async {
      expect(NetworkConnectionStatus.values, hasLength(4));
      expect(labels.keys, containsAll(NetworkConnectionStatus.values));
    });
  });

  group('PostCard', () {
    Widget card({
      PostMedia? media,
      bool isLiked = false,
      int commentCount = 38,
      NetworkConnectionStatus? connectionStatus,
      VoidCallback? onLike,
      VoidCallback? onPlayPause,
    }) {
      return harness(
        SingleChildScrollView(
          child: PostCard(
            authorName: 'defne.kaya',
            placeName: 'Montag Coffee, Moda',
            media: media,
            caption: 'Sakin bir mola. #moda',
            likeCount: 1482,
            commentCount: commentCount,
            isLiked: isLiked,
            timeLabel: '2 SA',
            connectionStatus: connectionStatus,
            onLike: onLike,
            onPlayPause: onPlayPause,
          ),
        ),
      );
    }

    testWidgets('shows author, place, counters and timestamp', (tester) async {
      await tester.pumpWidget(card(media: const PostPhoto()));

      expect(find.text('defne.kaya'), findsOneWidget);
      expect(find.text('Montag Coffee, Moda'), findsOneWidget);
      expect(find.text('1.482'), findsOneWidget);
      expect(find.text('38'), findsOneWidget);
      expect(find.text('38 yorumun tümünü gör'), findsOneWidget);
      expect(find.text('2 SA'), findsOneWidget);
    });

    testWidgets('photo is 3:4 and video is 9:16', (tester) async {
      await tester.pumpWidget(card(media: const PostPhoto()));
      var ratio = tester.widget<AspectRatio>(find.byType(AspectRatio));
      expect(ratio.aspectRatio, 3 / 4);

      await tester.pumpWidget(
        card(media: const PostVideo(duration: Duration(seconds: 24))),
      );
      ratio = tester.widget<AspectRatio>(find.byType(AspectRatio));
      expect(ratio.aspectRatio, 9 / 16);
    });

    testWidgets('video shows duration and play control', (tester) async {
      var plays = 0;
      await tester.pumpWidget(
        card(
          media: const PostVideo(duration: Duration(seconds: 24)),
          onPlayPause: () => plays++,
        ),
      );

      expect(find.text('0:24'), findsOneWidget);
      expect(find.byIcon(Icons.volume_off_outlined), findsOneWidget);
      await tester.ensureVisible(find.byIcon(Icons.play_arrow));
      await tester.pump();
      await tester.tap(find.byIcon(Icons.play_arrow));
      expect(plays, 1);
    });

    testWidgets('text-only post has no media frame', (tester) async {
      await tester.pumpWidget(card());

      expect(find.byType(PostMediaView), findsNothing);
      expect(find.textContaining('Sakin bir mola.'), findsOneWidget);
    });

    testWidgets('like icon follows the liked state and reports taps', (
      tester,
    ) async {
      var likes = 0;
      await tester.pumpWidget(card(onLike: () => likes++));
      expect(find.byIcon(Icons.favorite_border), findsOneWidget);

      await tester.tap(find.byIcon(Icons.favorite_border));
      expect(likes, 1);

      await tester.pumpWidget(card(isLiked: true));
      expect(find.byIcon(Icons.favorite), findsOneWidget);
    });

    testWidgets('hides the comments link when there are none', (tester) async {
      await tester.pumpWidget(card(commentCount: 0));

      expect(find.textContaining('yorum'), findsNothing);
    });

    testWidgets('connection button appears only when a status is given', (
      tester,
    ) async {
      await tester.pumpWidget(card());
      expect(find.byType(ConnectionButton), findsNothing);

      await tester.pumpWidget(
        card(connectionStatus: NetworkConnectionStatus.none),
      );
      expect(find.text('Network'), findsOneWidget);
    });
  });

  group('AppBottomNav', () {
    Widget nav({
      AppNavDestination? current = AppNavDestination.home,
      ValueChanged<AppNavDestination>? onSelect,
      VoidCallback? onMecraa,
      int unread = 0,
    }) {
      return harness(
        Scaffold(
          bottomNavigationBar: AppBottomNav(
            current: current,
            onSelect: onSelect ?? (_) {},
            onMecraaPressed: onMecraa ?? () {},
            unreadMessages: unread,
            profileName: 'sahin',
          ),
        ),
        scaffold: false,
      );
    }

    testWidgets('marks the current destination', (tester) async {
      await tester.pumpWidget(nav());

      expect(find.byIcon(Icons.home), findsOneWidget);
      expect(find.byIcon(Icons.smart_display_outlined), findsOneWidget);
      expect(find.byIcon(Icons.send_outlined), findsOneWidget);
    });

    testWidgets('reports the tapped destination', (tester) async {
      final selected = <AppNavDestination>[];
      await tester.pumpWidget(nav(onSelect: selected.add));

      await tester.tap(find.byIcon(Icons.smart_display_outlined));
      await tester.tap(find.byIcon(Icons.send_outlined));
      await tester.tap(find.byType(CardAvatar));

      expect(selected, [
        AppNavDestination.cityWall,
        AppNavDestination.messages,
        AppNavDestination.profile,
      ]);
    });

    testWidgets('Mecraa button is tappable across its raised area', (
      tester,
    ) async {
      var presses = 0;
      await tester.pumpWidget(nav(onMecraa: () => presses++));

      final mark = tester.getRect(find.bySemanticsLabel('Mecraa Servisleri'));
      await tester.tapAt(mark.center);
      await tester.tapAt(mark.topCenter + const Offset(0, 6));

      expect(presses, 2);
    });

    testWidgets('shows the unread badge only when there are messages', (
      tester,
    ) async {
      await tester.pumpWidget(nav());
      expect(find.text('3'), findsNothing);

      await tester.pumpWidget(nav(unread: 3));
      expect(find.text('3'), findsOneWidget);

      await tester.pumpWidget(nav(unread: 250));
      expect(find.text('99+'), findsOneWidget);
    });

    testWidgets('profile destination uses the card avatar', (tester) async {
      await tester.pumpWidget(nav());

      final avatar = tester.widget<CardAvatar>(find.byType(CardAvatar));
      expect(avatar.size, CardAvatarSize.nav);
    });
  });

  group('MecraaServicesSheet', () {
    Widget sheet({ValueChanged<MecraaService>? onSelected}) {
      return harness(
        MecraaServicesSheet(
          districtLabel: 'Kadıköy, İstanbul',
          onSelected: onSelected ?? (_) {},
          onClose: () {},
        ),
      );
    }

    test('only food is available in the first release', () {
      expect(MecraaService.values, hasLength(11));
      expect(MecraaService.values.where((s) => s.isAvailable), [
        MecraaService.food,
      ]);
    });

    testWidgets('lists all services with the other ten marked coming soon', (
      tester,
    ) async {
      await tester.pumpWidget(sheet());

      for (final name in [
        'Yemek',
        'Esnaf',
        'Çiçek',
        'Emlak',
        'Otomotiv',
        'Kurye',
        'Randevu',
        'Konaklama',
        'Taksi',
        'Kariyer',
        'Al/Sat',
      ]) {
        expect(find.text(name), findsOneWidget);
      }
      expect(find.text('Yakında'), findsNWidgets(10));
      expect(find.text('Kadıköy, İstanbul'), findsOneWidget);
    });

    testWidgets('only the food tile can be opened', (tester) async {
      final opened = <MecraaService>[];
      await tester.pumpWidget(sheet(onSelected: opened.add));

      await tester.tap(find.text('Esnaf'));
      await tester.tap(find.text('Taksi'));
      expect(opened, isEmpty);

      await tester.tap(find.text('Yemek'));
      expect(opened, [MecraaService.food]);
    });

    testWidgets('opens from the bottom nav and returns the chosen service', (
      tester,
    ) async {
      MecraaService? result;
      await tester.pumpWidget(
        harness(
          Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showMecraaServicesSheet(
                  context,
                  districtLabel: 'Kadıköy, İstanbul',
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Mecraa Servisleri'), findsOneWidget);

      await tester.tap(find.text('Yemek'));
      await tester.pumpAndSettle();
      expect(result, MecraaService.food);
    });
  });

  group('component gallery', () {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      testWidgets('renders in the ${theme.brightness.name} theme', (
        tester,
      ) async {
        await tester.pumpWidget(
          harness(
            const ComponentGalleryScreen(),
            theme: theme,
            scaffold: false,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.scrollUntilVisible(
          find.text(AppNavDestination.home.name),
          500,
          scrollable: find.byType(Scrollable).first,
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('Mecraa button opens the services sheet', (tester) async {
      await tester.pumpWidget(
        harness(const ComponentGalleryScreen(), scaffold: false),
      );

      await tester.tap(find.bySemanticsLabel('Mecraa Servisleri'));
      await tester.pumpAndSettle();

      expect(find.text('Yakında'), findsNWidgets(10));
    });
  });
}
