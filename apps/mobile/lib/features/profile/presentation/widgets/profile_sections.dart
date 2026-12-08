import 'package:flutter/material.dart';

import '../../../../core/formatting/count_format.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/card_avatar.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../location/domain/district.dart';
import '../../../location/presentation/location_messages.dart';
import '../../domain/profile.dart';

/// App bar title of a profile: the username with the district underneath.
class ProfileAppBarTitle extends StatelessWidget {
  const ProfileAppBarTitle({super.key, required this.username, this.district});

  final String username;
  final District? district;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(username, style: theme.textTheme.titleLarge),
        if (district case final district?)
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.xs,
            children: [
              Icon(
                Icons.location_on_outlined,
                size: theme.textTheme.labelSmall?.fontSize,
                color: scheme.primary,
              ),
              // Gives way on a narrow bar instead of pushing past it.
              Flexible(
                child: Text(
                  districtLabel(l10n, district),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.primary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// Avatar and counters, with an optional action underneath the counters.
class ProfileHero extends StatelessWidget {
  const ProfileHero({
    super.key,
    required this.name,
    required this.stats,
    this.avatar,
    this.action,
    this.onNetworkTap,
  });

  /// Used for the initial shown when there is no [avatar].
  final String name;
  final ImageProvider? avatar;

  /// Null while the profile is loading.
  final ProfileStats? stats;
  final Widget? action;

  /// Opens the list of connections; null when the viewer may not see it.
  final VoidCallback? onNetworkTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageMargin,
        AppSpacing.lg,
        AppSpacing.pageMargin,
        AppSpacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.lg,
        children: [
          CardAvatar(
            name: name,
            image: avatar,
            size: CardAvatarSize.profile,
            ring: CardAvatarRing.seen,
            semanticLabel: l10n.avatarOf(name),
          ),
          Expanded(
            child: SizedBox(
              height: CardAvatarSize.profile.height,
              child: Column(
                mainAxisAlignment: action == null
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSpacing.sm,
                    children: [
                      ProfileStat(
                        value: stats?.engagementScore,
                        label: l10n.profileStatScore,
                        valueColor: scheme.primary,
                      ),
                      ProfileStat(
                        value: stats?.postCount,
                        label: l10n.profileStatPosts,
                      ),
                      ProfileStat(
                        value: stats?.networkCount,
                        label: l10n.profileStatNetwork,
                        onTap: onNetworkTap,
                      ),
                    ],
                  ),
                  ?action,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ProfileStat extends StatelessWidget {
  const ProfileStat({
    super.key,
    required this.value,
    required this.label,
    this.valueColor,
    this.onTap,
  });

  /// Null while loading.
  final int? value;
  final String label;
  final Color? valueColor;

  /// Makes the counter a button, for one that opens a list.
  final VoidCallback? onTap;

  static const String _placeholder = '–';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final value = this.value;
    final text = value == null ? _placeholder : formatCount(value);

    return Expanded(
      child: Semantics(
        label: '$label: $text',
        button: onTap != null,
        onTap: onTap,
        child: ExcludeSemantics(
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppSpacing.sm),
            child: Column(
              children: [
                Text(
                  text,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: valueColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Display name and bio under the hero; nothing when both are missing.
class ProfileBio extends StatelessWidget {
  const ProfileBio({super.key, this.displayName, this.bio});

  final String? displayName;
  final String? bio;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (displayName == null && bio == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageMargin,
        0,
        AppSpacing.pageMargin,
        AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.xs,
        children: [
          if (displayName case final displayName?)
            Text(displayName, style: theme.textTheme.titleMedium),
          if (bio case final bio?)
            Text(
              bio,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}

/// Title and explanation shown in a tab that has nothing to list.
typedef ProfileEmptyMessage = ({String title, String body});

/// Posts, videos and tagged tabs. The posts tab shows [posts]; videos and
/// tagged posts do not exist yet, so those tabs show an empty state whose
/// wording differs between one's own and other profiles.
class ProfileTabs extends StatefulWidget {
  const ProfileTabs({
    super.key,
    required this.posts,
    required this.videos,
    required this.tagged,
  });

  /// Content of the posts tab, e.g. the user's post grid.
  final Widget posts;
  final ProfileEmptyMessage videos;
  final ProfileEmptyMessage tagged;

  @override
  State<ProfileTabs> createState() => _ProfileTabsState();
}

class _ProfileTabsState extends State<ProfileTabs>
    with SingleTickerProviderStateMixin {
  static const _icons = [
    Icons.grid_on,
    Icons.play_circle_outline,
    Icons.person_pin_outlined,
  ];

  late final _controller = TabController(length: _icons.length, vsync: this);

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final labels = [
      l10n.profileTabPosts,
      l10n.profileTabVideos,
      l10n.profileTabTagged,
    ];
    final messages = [null, widget.videos, widget.tagged];
    final index = _controller.index;
    final message = messages[index];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TabBar(
          controller: _controller,
          tabs: [
            for (final (i, icon) in _icons.indexed)
              Tab(icon: Icon(icon, semanticLabel: labels[i])),
          ],
        ),
        if (message == null)
          widget.posts
        else
          ProfileEmptyState(
            icon: _icons[index],
            title: message.title,
            body: message.body,
          ),
      ],
    );
  }
}

class ProfileEmptyState extends StatelessWidget {
  const ProfileEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.section,
        vertical: AppSpacing.section * 2,
      ),
      child: Column(
        spacing: AppSpacing.sm,
        children: [
          Icon(icon, size: AppSpacing.section, color: scheme.onSurfaceVariant),
          Text(
            title,
            style: theme.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          Text(
            body,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class ProfileLoadErrorBanner extends StatelessWidget {
  const ProfileLoadErrorBanner({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Semantics(
      liveRegion: true,
      child: ColoredBox(
        color: scheme.errorContainer,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pageMargin,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            spacing: AppSpacing.sm,
            children: [
              Expanded(
                child: Text(
                  message,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onErrorContainer,
                  ),
                ),
              ),
              TextButton(onPressed: onRetry, child: Text(l10n.locationRetry)),
            ],
          ),
        ),
      ),
    );
  }
}
