import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/formatting/time_ago.dart';
import '../../../../core/media/media_image.dart';
import '../../../../core/media/video_playback.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/widgets/post_card.dart';
import '../../../../core/widgets/post_media.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../engagement/presentation/comments_sheet.dart';
import '../../../engagement/presentation/post_store.dart';
import '../../../engagement/presentation/share_sheet.dart';
import '../../../posts/domain/post.dart';

/// A post as it appears in a feed and on its own screen, with working like,
/// comment and share buttons and an inline video player.
class FeedPostCard extends ConsumerStatefulWidget {
  const FeedPostCard({super.key, required this.post});

  final Post post;

  @override
  ConsumerState<FeedPostCard> createState() => _FeedPostCardState();
}

class _FeedPostCardState extends ConsumerState<FeedPostCard> {
  VideoPlayback? _playback;

  @override
  void dispose() {
    _playback?.dispose();
    super.dispose();
  }

  VideoPlayback _playbackFor(PostMediaAsset video) {
    return _playback ??= VideoPlayback(
      ref.read(videoControllerFactoryProvider),
      video.url,
    )..addListener(_onPlayback);
  }

  void _onPlayback() {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    if (_playback?.failed ?? false) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.postVideoError)));
    }
    setState(() {});
  }

  Future<void> _toggleLike(Post post) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final saved = await ref.read(postStoreProvider.notifier).toggleLike(post);
    if (!saved) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.likeError)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final post = ref.watchPost(widget.post);
    final image = ref.watch(mediaImageResolverProvider);
    final asset = post.media.firstOrNull;
    final playback = asset != null && asset.isVideo
        ? _playbackFor(asset)
        : null;
    void openComments() => showCommentsSheet(context, post);

    return PostCard(
      authorName: post.authorUsername,
      authorAvatar: switch (post.authorAvatarUrl) {
        final url? => image(url),
        null => null,
      },
      onAuthorTap: () =>
          context.push(AppRoutes.userProfile(post.authorUsername)),
      placeName: post.place?.name,
      onPlaceTap: switch (post.place) {
        final place? => () => context.push(AppRoutes.place(place.id)),
        null => null,
      },
      media: switch (asset) {
        null => null,
        _ when playback != null => PostVideo(
          cover: switch (asset.posterUrl) {
            final url? => image(url),
            null => null,
          },
          duration: asset.duration ?? Duration.zero,
          progress: playback.progress,
          isPlaying: playback.isPlaying,
          isMuted: playback.isMuted,
          isLoading: playback.isLoading,
          surface: switch (playback.controller) {
            final controller? => VideoSurface(controller: controller),
            null => null,
          },
          description: l10n.postVideoDescription(post.authorUsername),
        ),
        _ => PostPhoto(
          image: image(asset.url),
          description: l10n.postPhotoDescription(post.authorUsername),
        ),
      },
      caption: post.text,
      likeCount: post.likeCount,
      commentCount: post.commentCount,
      isLiked: post.likedByMe,
      timeLabel: formatTimeAgo(l10n, post.createdAt),
      onLike: () => _toggleLike(post),
      onComment: openComments,
      onViewComments: openComments,
      // Posts for connections only are not passed on.
      onShare: post.canBeShared ? () => showShareSheet(context, post) : null,
      onPlayPause: playback?.toggle,
      onToggleMute: playback?.toggleMute,
    );
  }
}
