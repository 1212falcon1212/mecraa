import 'package:flutter/material.dart';

import '../theme/app_radius.dart';
import '../theme/azurea_tokens.dart';
import 'pressable_scale.dart';

/// Avatar sizes from the design. Avatars are vertical cards, never circles.
enum CardAvatarSize {
  /// Bottom navigation, 3:4.
  nav(24, 32, AppRadius.sm),

  /// Post headers and list rows, 3:4.
  post(36, 48, AppRadius.md),

  /// Story rail, 2:3.
  story(64, 96, AppRadius.lg),

  /// Profile header, 2:3.
  profile(80, 120, AppRadius.lg);

  const CardAvatarSize(this.width, this.height, this.radius);

  final double width;
  final double height;
  final double radius;
}

enum CardAvatarRing {
  none,

  /// Unseen story: turquoise-to-azure gradient ring.
  unseen,

  /// Seen story or neutral frame: muted outline ring.
  seen,
}

/// The single avatar component of the app: a rounded vertical card.
class CardAvatar extends StatelessWidget {
  const CardAvatar({
    super.key,
    required this.name,
    this.image,
    this.size = CardAvatarSize.post,
    this.ring = CardAvatarRing.none,
    this.showAddBadge = false,
    this.onTap,
    this.semanticLabel,
  });

  /// Used for the initial shown when there is no image.
  final String name;
  final ImageProvider? image;
  final CardAvatarSize size;
  final CardAvatarRing ring;

  /// The "+" badge of the "add to your story" avatar.
  final bool showAddBadge;
  final VoidCallback? onTap;
  final String? semanticLabel;

  static const double _ringWidth = 2;
  static const double _seenRingOpacity = 0.6;
  static const double _badgeSize = 20;
  static const double _badgeInset = 6;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = theme.azurea;
    final hasRing = ring != CardAvatarRing.none;
    // Large avatars keep a gap between the ring and the picture.
    final hasGap =
        hasRing &&
        (size == CardAvatarSize.story || size == CardAvatarSize.profile);
    final ringInset = hasRing ? _ringWidth : 0.0;
    final gapInset = hasGap ? _ringWidth : 0.0;

    Widget content = ClipRRect(
      borderRadius: BorderRadius.circular(
        (size.radius - ringInset - gapInset).clamp(
          AppRadius.sm / 2,
          size.radius,
        ),
      ),
      child: image == null
          ? _Initial(name: name, size: size)
          : Image(
              image: image!,
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
              errorBuilder: (_, _, _) => _Initial(name: name, size: size),
            ),
    );

    if (hasGap) {
      content = DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(size.radius - ringInset),
        ),
        child: Padding(
          padding: const EdgeInsets.all(_ringWidth),
          child: content,
        ),
      );
    }

    Widget avatar = Container(
      width: size.width,
      height: size.height,
      padding: EdgeInsets.all(ringInset),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size.radius),
        gradient: ring == CardAvatarRing.unseen
            ? LinearGradient(
                begin: Alignment.bottomLeft,
                end: Alignment.topRight,
                colors: [tokens.turquoiseAccent, tokens.azureAccent],
              )
            : null,
        color: ring == CardAvatarRing.seen
            ? scheme.outlineVariant.withValues(alpha: _seenRingOpacity)
            : null,
      ),
      child: content,
    );

    if (showAddBadge) {
      avatar = Stack(
        clipBehavior: Clip.none,
        children: [
          avatar,
          Positioned(
            right: _badgeInset,
            bottom: _badgeInset,
            child: Container(
              width: _badgeSize,
              height: _badgeSize,
              decoration: BoxDecoration(
                color: scheme.primary,
                shape: BoxShape.circle,
                border: Border.all(
                  color: scheme.surfaceContainerLowest,
                  width: _ringWidth,
                ),
              ),
              child: Icon(
                Icons.add,
                size: theme.textTheme.bodySmall?.fontSize,
                color: scheme.onPrimary,
              ),
            ),
          ),
        ],
      );
    }

    avatar = Semantics(
      image: true,
      button: onTap != null,
      label: semanticLabel ?? name,
      child: ExcludeSemantics(child: avatar),
    );

    if (onTap == null) return avatar;
    return PressableScale(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: avatar,
      ),
    );
  }
}

class _Initial extends StatelessWidget {
  const _Initial({required this.name, required this.size});

  final String name;
  final CardAvatarSize size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = switch (size) {
      CardAvatarSize.nav => theme.textTheme.labelSmall,
      CardAvatarSize.post => theme.textTheme.titleSmall,
      CardAvatarSize.story => theme.textTheme.headlineMedium,
      CardAvatarSize.profile => theme.textTheme.headlineLarge,
    };
    final trimmed = name.trim();

    return ColoredBox(
      color: theme.colorScheme.surfaceContainerHigh,
      child: Center(
        child: Text(
          trimmed.isEmpty ? '' : trimmed.characters.first.toUpperCase(),
          style: style?.copyWith(color: theme.colorScheme.primary),
        ),
      ),
    );
  }
}
