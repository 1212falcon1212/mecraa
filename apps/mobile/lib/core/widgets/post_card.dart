import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../formatting/count_format.dart';
import '../theme/app_spacing.dart';
import '../theme/azurea_tokens.dart';
import 'app_icon_button.dart';
import 'card_avatar.dart';
import 'connection_button.dart';
import 'post_media.dart';
import 'pressable_scale.dart';

/// Feed post: header, optional media, action bar, caption and meta.
///
/// Presentation only. All data comes in through parameters and every
/// interaction is reported through a callback.
class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.authorName,
    this.authorAvatar,
    this.authorHasUnseenStory = false,
    this.placeName,
    this.media,
    this.caption,
    required this.likeCount,
    required this.commentCount,
    this.isLiked = false,
    required this.timeLabel,
    this.connectionStatus,
    this.onAuthorTap,
    this.onPlaceTap,
    this.onConnectionPressed,
    this.onOptions,
    this.onLike,
    this.onComment,
    this.onShare,
    this.onViewComments,
    this.onPlayPause,
    this.onToggleMute,
  });

  final String authorName;
  final ImageProvider? authorAvatar;
  final bool authorHasUnseenStory;
  final String? placeName;

  /// Null for text-only posts.
  final PostMedia? media;
  final String? caption;
  final int likeCount;
  final int commentCount;
  final bool isLiked;

  /// Already formatted, compact timestamp such as "2 SA".
  final String timeLabel;

  /// Null hides the connection button (e.g. on the viewer's own posts).
  final NetworkConnectionStatus? connectionStatus;

  final VoidCallback? onAuthorTap;

  /// Opens the place the post was shared at.
  final VoidCallback? onPlaceTap;
  final VoidCallback? onConnectionPressed;
  final VoidCallback? onOptions;
  final VoidCallback? onLike;
  final VoidCallback? onComment;
  final VoidCallback? onShare;
  final VoidCallback? onViewComments;
  final VoidCallback? onPlayPause;
  final VoidCallback? onToggleMute;

  static final RegExp _hashtag = RegExp(r'#[\p{L}\p{N}_]+', unicode: true);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final l10n = AppLocalizations.of(context);
    const pagePadding = EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin);

    return ColoredBox(
      color: scheme.surfaceContainerLowest,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.md,
          children: [
            Padding(
              padding: pagePadding,
              child: Row(
                spacing: AppSpacing.md,
                children: [
                  CardAvatar(
                    name: authorName,
                    image: authorAvatar,
                    ring: authorHasUnseenStory
                        ? CardAvatarRing.unseen
                        : CardAvatarRing.none,
                    onTap: onAuthorTap,
                    semanticLabel: l10n.avatarOf(authorName),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          authorName,
                          style: text.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (placeName case final place?)
                          Semantics(
                            button: onPlaceTap != null,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: onPlaceTap,
                              child: Row(
                                spacing: AppSpacing.xs,
                                children: [
                                  Icon(
                                    Icons.location_on,
                                    size: text.bodySmall?.fontSize,
                                    color: scheme.primary,
                                  ),
                                  Flexible(
                                    child: Text(
                                      place,
                                      style: text.bodySmall?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (connectionStatus case final status?)
                    ConnectionButton(
                      status: status,
                      onPressed: onConnectionPressed,
                    ),
                  AppIconButton(
                    icon: Icons.more_horiz,
                    label: l10n.postOptions,
                    color: scheme.onSurfaceVariant,
                    onPressed: onOptions,
                  ),
                ],
              ),
            ),
            if (media case final media?)
              Padding(
                padding: pagePadding,
                child: PostMediaView(
                  media: media,
                  onPlayPause: onPlayPause,
                  onToggleMute: onToggleMute,
                ),
              ),
            Padding(
              padding: pagePadding,
              child: Row(
                spacing: AppSpacing.sm,
                children: [
                  _CountAction(
                    icon: isLiked ? Icons.favorite : Icons.favorite_border,
                    color: isLiked ? scheme.primary : scheme.onSurface,
                    count: likeCount,
                    label: isLiked ? l10n.postUnlike : l10n.postLike,
                    onPressed: onLike,
                  ),
                  _CountAction(
                    icon: Icons.chat_bubble_outline,
                    color: scheme.onSurface,
                    count: commentCount,
                    label: l10n.postComment,
                    onPressed: onComment,
                  ),
                  AppIconButton(
                    icon: Icons.send_outlined,
                    label: l10n.postShare,
                    onPressed: onShare,
                  ),
                ],
              ),
            ),
            Padding(
              padding: pagePadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.xs,
                children: [
                  if (caption case final caption? when caption.isNotEmpty)
                    Text.rich(
                      TextSpan(
                        style: text.bodyMedium,
                        children: [
                          TextSpan(
                            text: '$authorName ',
                            style: text.titleSmall,
                          ),
                          ..._captionSpans(caption, scheme.primary),
                        ],
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (commentCount > 0)
                          GestureDetector(
                            onTap: onViewComments,
                            behavior: HitTestBehavior.opaque,
                            child: Text(
                              l10n.postViewAllComments(commentCount),
                              style: text.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          )
                        else
                          const SizedBox.shrink(),
                        Text(timeLabel, style: theme.azurea.mono),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static List<InlineSpan> _captionSpans(String caption, Color hashtagColor) {
    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final match in _hashtag.allMatches(caption)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: caption.substring(cursor, match.start)));
      }
      spans.add(
        TextSpan(
          text: match.group(0),
          style: TextStyle(
            color: hashtagColor,
            fontWeight: FontWeight.w500,
            fontVariations: const [FontVariation.weight(500)],
          ),
        ),
      );
      cursor = match.end;
    }
    if (cursor < caption.length) {
      spans.add(TextSpan(text: caption.substring(cursor)));
    }
    return spans;
  }
}

class _CountAction extends StatelessWidget {
  const _CountAction({
    required this.icon,
    required this.color,
    required this.count,
    required this.label,
    this.onPressed,
  });

  final IconData icon;
  final Color color;
  final int count;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formatted = formatCount(
      count,
      locale: Localizations.localeOf(context).languageCode,
    );

    return PressableScale(
      enabled: onPressed != null,
      child: Semantics(
        button: true,
        label: label,
        value: formatted,
        child: InkWell(
          onTap: onPressed,
          customBorder: const StadiumBorder(),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppIconButton.size),
            child: Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: AppSpacing.xs,
                children: [
                  Icon(icon, color: color),
                  ExcludeSemantics(
                    child: Text(
                      formatted,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
