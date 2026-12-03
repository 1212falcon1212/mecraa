import 'package:flutter/material.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/azurea_tokens.dart';
import '../../../core/widgets/app_bottom_nav.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../core/widgets/card_avatar.dart';
import '../../../core/widgets/connection_button.dart';
import '../../../core/widgets/post_card.dart';
import '../../../core/widgets/post_media.dart';
import '../../../core/widgets/services_sheet.dart';
import '../../../l10n/app_localizations.dart';

/// Developer-facing screen showing every shared component in each of its
/// states. Usernames are sample handles, not UI copy, so they stay literal.
class ComponentGalleryScreen extends StatefulWidget {
  const ComponentGalleryScreen({super.key});

  @override
  State<ComponentGalleryScreen> createState() => _ComponentGalleryScreenState();
}

class _ComponentGalleryScreenState extends State<ComponentGalleryScreen> {
  static const _defne = 'defne.kaya';
  static const _can = 'can.brew';
  static const _elif = 'elif.lens';
  static const _me = 'sahin';

  AppNavDestination _destination = AppNavDestination.home;
  NetworkConnectionStatus _connection = NetworkConnectionStatus.none;
  final Set<int> _liked = {1};
  bool _muted = true;
  bool _playing = false;

  void _cycleConnection() {
    const order = NetworkConnectionStatus.values;
    setState(() {
      _connection = order[(_connection.index + 1) % order.length];
    });
  }

  void _toggleLike(int post) {
    setState(
      () => _liked.contains(post) ? _liked.remove(post) : _liked.add(post),
    );
  }

  Future<void> _openServices() async {
    final l10n = AppLocalizations.of(context);
    final service = await showMecraaServicesSheet(
      context,
      districtLabel: l10n.gallerySampleDistrict,
    );
    if (service == null || !mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(service.label(l10n))));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      extendBody: true,
      appBar: AppBar(title: Text(l10n.galleryTitle)),
      bottomNavigationBar: AppBottomNav(
        current: _destination,
        onSelect: (destination) => setState(() => _destination = destination),
        onMecraaPressed: _openServices,
        unreadMessages: 3,
        profileName: _me,
      ),
      body: ListView(
        padding: const EdgeInsets.only(
          top: AppSpacing.xl,
          bottom: AppSpacing.section * 4,
        ),
        children: [
          _Section(
            title: l10n.galleryAvatars,
            child: Wrap(
              spacing: AppSpacing.lg,
              runSpacing: AppSpacing.lg,
              crossAxisAlignment: WrapCrossAlignment.end,
              children: [
                CardAvatar(
                  name: _me,
                  size: CardAvatarSize.story,
                  ring: CardAvatarRing.seen,
                  showAddBadge: true,
                  semanticLabel: l10n.avatarAddStory,
                  onTap: () {},
                ),
                CardAvatar(
                  name: _defne,
                  size: CardAvatarSize.story,
                  ring: CardAvatarRing.unseen,
                  onTap: () {},
                ),
                const CardAvatar(
                  name: _elif,
                  size: CardAvatarSize.story,
                  ring: CardAvatarRing.seen,
                ),
                const CardAvatar(name: _can, ring: CardAvatarRing.unseen),
                const CardAvatar(name: _elif),
                const CardAvatar(
                  name: _me,
                  size: CardAvatarSize.nav,
                  ring: CardAvatarRing.seen,
                ),
              ],
            ),
          ),
          _Section(
            title: l10n.galleryIconButtons,
            child: Row(
              spacing: AppSpacing.sm,
              children: [
                AppIconButton(
                  icon: Icons.add_box_outlined,
                  label: l10n.gallerySampleCreate,
                  onPressed: () {},
                ),
                AppIconButton(
                  icon: Icons.favorite_border,
                  label: l10n.gallerySampleNotifications,
                  showDot: true,
                  onPressed: () {},
                ),
                AppIconButton(
                  icon: Icons.search,
                  label: l10n.gallerySampleSearch,
                  onPressed: () {},
                ),
                AppIconButton(icon: Icons.more_horiz, label: l10n.postOptions),
              ],
            ),
          ),
          _Section(
            title: l10n.galleryConnection,
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final status in NetworkConnectionStatus.values)
                  ConnectionButton(status: status, onPressed: () {}),
              ],
            ),
          ),
          _Section(
            title: l10n.galleryServices,
            child: Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonal(
                onPressed: _openServices,
                child: Text(l10n.galleryOpenServices),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.pageMargin,
              0,
              AppSpacing.pageMargin,
              AppSpacing.lg,
            ),
            child: Text(
              l10n.galleryPosts,
              style: theme.textTheme.headlineMedium,
            ),
          ),
          PostCard(
            authorName: _can,
            authorHasUnseenStory: true,
            placeName: l10n.gallerySamplePlaceOne,
            media: const PostPhoto(),
            caption: l10n.gallerySampleCaptionPhoto,
            likeCount: 864 + (_liked.contains(0) ? 1 : 0),
            commentCount: 19,
            isLiked: _liked.contains(0),
            timeLabel: l10n.gallerySampleTimeHours(4),
            connectionStatus: _connection,
            onConnectionPressed: _cycleConnection,
            onLike: () => _toggleLike(0),
            onComment: () {},
            onShare: () {},
            onOptions: () {},
          ),
          const Divider(),
          PostCard(
            authorName: _defne,
            placeName: l10n.gallerySamplePlaceTwo,
            media: PostVideo(
              duration: const Duration(seconds: 24),
              progress: 1 / 3,
              isMuted: _muted,
              isPlaying: _playing,
            ),
            caption: l10n.gallerySampleCaptionVideo,
            likeCount: 1481 + (_liked.contains(1) ? 1 : 0),
            commentCount: 38,
            isLiked: _liked.contains(1),
            timeLabel: l10n.gallerySampleTimeHours(2),
            connectionStatus: NetworkConnectionStatus.connected,
            onConnectionPressed: () {},
            onLike: () => _toggleLike(1),
            onComment: () {},
            onShare: () {},
            onOptions: () {},
            onPlayPause: () => setState(() => _playing = !_playing),
            onToggleMute: () => setState(() => _muted = !_muted),
          ),
          const Divider(),
          PostCard(
            authorName: _elif,
            caption: l10n.gallerySampleCaptionText,
            likeCount: 12 + (_liked.contains(2) ? 1 : 0),
            commentCount: 0,
            isLiked: _liked.contains(2),
            timeLabel: l10n.gallerySampleTimeHours(6),
            onLike: () => _toggleLike(2),
            onComment: () {},
            onShare: () {},
            onOptions: () {},
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.pageMargin),
            child: Text(_destination.name, style: theme.azurea.mono),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageMargin,
        0,
        AppSpacing.pageMargin,
        AppSpacing.section,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.lg,
        children: [
          Text(title, style: Theme.of(context).textTheme.headlineMedium),
          child,
        ],
      ),
    );
  }
}
