import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/formatting/count_format.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../core/widgets/card_avatar.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/domain/auth_models.dart';
import '../../auth/presentation/session_controller.dart';
import '../../location/presentation/location_messages.dart';
import '../domain/profile.dart';
import 'my_profile_controller.dart';

/// The signed-in user's own profile.
class MyProfileScreen extends ConsumerStatefulWidget {
  const MyProfileScreen({super.key});

  @override
  ConsumerState<MyProfileScreen> createState() => _MyProfileScreenState();
}

enum _ProfileTab { posts, videos, tagged }

class _MyProfileScreenState extends ConsumerState<MyProfileScreen>
    with SingleTickerProviderStateMixin {
  late final _tabs = TabController(
    length: _ProfileTab.values.length,
    vsync: this,
  );

  @override
  void initState() {
    super.initState();
    _tabs.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _openMenu() async {
    final l10n = AppLocalizations.of(context);
    final action = await showModalBottomSheet<VoidCallback>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(l10n.profileEdit),
              onTap: () => Navigator.of(context).pop(_editProfile),
            ),
            // Developer tools never ship in release builds.
            if (kDebugMode)
              ListTile(
                leading: const Icon(Icons.developer_mode_outlined),
                title: Text(l10n.profileMenuDeveloper),
                onTap: () => Navigator.of(context).pop(_openDeveloperScreen),
              ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: Text(l10n.authLogout),
              onTap: () => Navigator.of(context).pop(_signOut),
            ),
          ],
        ),
      ),
    );
    action?.call();
  }

  void _editProfile() => context.push(AppRoutes.profileEdit);

  void _openDeveloperScreen() => context.push(AppRoutes.health);

  void _signOut() => ref.read(sessionControllerProvider.notifier).signOut();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final profile = ref.watch(myProfileProvider);
    // The session holds the user; the API adds the counters and refreshes
    // the session's profile fields when it answers.
    final user = ref.watch(sessionControllerProvider).value;
    if (user == null) return const SizedBox.shrink();
    final district = user.district;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppSpacing.pageMargin,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(user.username ?? '', style: theme.textTheme.titleLarge),
            if (district != null)
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: AppSpacing.xs,
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: theme.textTheme.labelSmall?.fontSize,
                    color: scheme.primary,
                  ),
                  Text(
                    districtLabel(l10n, district),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.primary,
                    ),
                  ),
                ],
              ),
          ],
        ),
        actions: [
          AppIconButton(
            icon: Icons.menu,
            label: l10n.profileMenu,
            onPressed: _openMenu,
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            try {
              ref.invalidate(myProfileProvider);
              await ref.read(myProfileProvider.future);
            } on Object {
              // The error state below explains it.
            }
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              if (profile.hasError && !profile.isLoading)
                _LoadError(onRetry: () => ref.invalidate(myProfileProvider)),
              _Hero(
                user: user,
                stats: profile.value?.stats,
                onEdit: _editProfile,
              ),
              _Bio(user: user),
              TabBar(
                controller: _tabs,
                tabs: [
                  Tab(
                    icon: Icon(
                      Icons.grid_on,
                      semanticLabel: l10n.profileTabPosts,
                    ),
                  ),
                  Tab(
                    icon: Icon(
                      Icons.play_circle_outline,
                      semanticLabel: l10n.profileTabVideos,
                    ),
                  ),
                  Tab(
                    icon: Icon(
                      Icons.person_pin_outlined,
                      semanticLabel: l10n.profileTabTagged,
                    ),
                  ),
                ],
              ),
              switch (_ProfileTab.values[_tabs.index]) {
                _ProfileTab.posts => _EmptyTab(
                  icon: Icons.grid_on,
                  title: l10n.profilePostsEmptyTitle,
                  body: l10n.profilePostsEmptyBody,
                ),
                _ProfileTab.videos => _EmptyTab(
                  icon: Icons.play_circle_outline,
                  title: l10n.profileVideosEmptyTitle,
                  body: l10n.profileVideosEmptyBody,
                ),
                _ProfileTab.tagged => _EmptyTab(
                  icon: Icons.person_pin_outlined,
                  title: l10n.profileTaggedEmptyTitle,
                  body: l10n.profileTaggedEmptyBody,
                ),
              },
            ],
          ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.user, required this.stats, required this.onEdit});

  final AuthUser user;

  /// Null while the profile is loading.
  final ProfileStats? stats;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final name = user.displayName ?? user.username ?? '';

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
            size: CardAvatarSize.profile,
            ring: CardAvatarRing.seen,
            semanticLabel: l10n.avatarOf(name),
          ),
          Expanded(
            child: SizedBox(
              height: CardAvatarSize.profile.height,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSpacing.sm,
                    children: [
                      _Stat(
                        value: stats?.engagementScore,
                        label: l10n.profileStatScore,
                        valueColor: scheme.primary,
                      ),
                      _Stat(
                        value: stats?.postCount,
                        label: l10n.profileStatPosts,
                      ),
                      _Stat(
                        value: stats?.networkCount,
                        label: l10n.profileStatNetwork,
                      ),
                    ],
                  ),
                  FilledButton(
                    onPressed: onEdit,
                    child: Text(l10n.profileEdit),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, this.valueColor});

  /// Null while loading.
  final int? value;
  final String label;
  final Color? valueColor;

  static const String _placeholder = '–';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final value = this.value;
    final text = value == null ? _placeholder : formatCount(value);

    return Expanded(
      child: Semantics(
        label: '$label: $text',
        child: ExcludeSemantics(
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
    );
  }
}

class _Bio extends StatelessWidget {
  const _Bio({required this.user});

  final AuthUser user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final displayName = user.displayName;
    final bio = user.bio;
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
          if (displayName != null)
            Text(displayName, style: theme.textTheme.titleMedium),
          if (bio != null)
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

class _EmptyTab extends StatelessWidget {
  const _EmptyTab({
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

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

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
                  l10n.profileLoadError,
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
