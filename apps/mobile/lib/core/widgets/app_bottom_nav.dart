import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../formatting/count_format.dart';
import '../theme/app_motion.dart';
import '../theme/app_spacing.dart';
import '../theme/azurea_tokens.dart';
import 'card_avatar.dart';
import 'mecraa_mark.dart';
import 'pressable_scale.dart';

enum AppNavDestination { home, cityWall, messages, profile }

/// Bottom navigation with four destinations around a raised Mecraa button
/// that opens the services sheet.
///
/// The Mecraa button rises above the bar, so the widget is taller than the
/// visible bar; use it with `Scaffold(extendBody: true)`.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    required this.current,
    required this.onSelect,
    required this.onMecraaPressed,
    this.unreadMessages = 0,
    this.profileName = '',
    this.profileAvatar,
    this.logo,
  });

  /// Null when the current screen is not one of the four destinations.
  final AppNavDestination? current;
  final ValueChanged<AppNavDestination> onSelect;
  final VoidCallback onMecraaPressed;
  final int unreadMessages;
  final String profileName;
  final ImageProvider? profileAvatar;
  final ImageProvider? logo;

  static const double _itemSize = 44;
  static const double _mecraaSize = 64;

  /// How far the Mecraa button rises above the bar.
  static const double rise = AppSpacing.xl;
  static const double _badgeMinSize = 16;
  static const int _badgeCap = 99;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = theme.azurea;
    final l10n = AppLocalizations.of(context);

    Widget item(AppNavDestination destination, Widget child, String label) {
      final selected = destination == current;
      return PressableScale(
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          child: InkResponse(
            onTap: () => onSelect(destination),
            radius: _itemSize / 2,
            child: AnimatedContainer(
              duration: AppMotion.stateChange,
              curve: AppMotion.stateChangeCurve,
              width: _itemSize,
              height: _itemSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected
                    ? scheme.primary.withValues(alpha: 0.12)
                    : scheme.primary.withValues(alpha: 0),
              ),
              child: ExcludeSemantics(child: child),
            ),
          ),
        ),
      );
    }

    Icon icon(AppNavDestination destination, IconData filled, IconData line) {
      final selected = destination == current;
      return Icon(
        selected ? filled : line,
        color: selected ? scheme.primary : scheme.onSurfaceVariant,
      );
    }

    return Stack(
      children: [
        Positioned.fill(
          top: rise,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLowest,
              border: Border(top: BorderSide(color: tokens.hairline)),
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xl,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                item(
                  AppNavDestination.home,
                  icon(AppNavDestination.home, Icons.home, Icons.home_outlined),
                  l10n.navHome,
                ),
                item(
                  AppNavDestination.cityWall,
                  icon(
                    AppNavDestination.cityWall,
                    Icons.smart_display,
                    Icons.smart_display_outlined,
                  ),
                  l10n.navCityWall,
                ),
                PressableScale(
                  child: Semantics(
                    button: true,
                    label: l10n.navMecraa,
                    child: GestureDetector(
                      onTap: onMecraaPressed,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: tokens.turquoiseAccent.withValues(
                              alpha: 0.2,
                            ),
                            width: 2,
                          ),
                        ),
                        child: MecraaMark(size: _mecraaSize, logo: logo),
                      ),
                    ),
                  ),
                ),
                item(
                  AppNavDestination.messages,
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      icon(
                        AppNavDestination.messages,
                        Icons.send,
                        Icons.send_outlined,
                      ),
                      if (unreadMessages > 0)
                        Positioned(
                          top: -AppSpacing.sm,
                          right: -AppSpacing.sm,
                          child: Container(
                            constraints: const BoxConstraints(
                              minWidth: _badgeMinSize,
                              minHeight: _badgeMinSize,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.xs,
                            ),
                            alignment: Alignment.center,
                            decoration: ShapeDecoration(
                              color: scheme.secondary,
                              shape: const StadiumBorder(),
                            ),
                            child: Text(
                              unreadMessages > _badgeCap
                                  ? '$_badgeCap+'
                                  : formatCount(unreadMessages),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSecondary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  unreadMessages > 0
                      ? '${l10n.navMessages}, ${formatCount(unreadMessages)}'
                      : l10n.navMessages,
                ),
                item(
                  AppNavDestination.profile,
                  CardAvatar(
                    name: profileName,
                    image: profileAvatar,
                    size: CardAvatarSize.nav,
                    ring: current == AppNavDestination.profile
                        ? CardAvatarRing.unseen
                        : CardAvatarRing.seen,
                  ),
                  l10n.navProfile,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
