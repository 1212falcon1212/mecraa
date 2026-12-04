import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/media/media_image.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../../../../core/widgets/services_sheet.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../auth/presentation/session_controller.dart';
import '../../../location/presentation/location_messages.dart';
import '../../../messaging/presentation/messaging_controllers.dart';

/// The app's bottom navigation, wired to the routes of its destinations.
class MainNav extends ConsumerWidget {
  const MainNav({super.key, required this.current});

  final AppNavDestination current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final user = ref.watch(sessionControllerProvider).value;
    final district = user?.district;

    void soon(String message) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }

    return AppBottomNav(
      current: current,
      unreadMessages: ref.watch(unreadMessagesProvider),
      profileName: user?.username ?? '',
      profileAvatar: switch (user?.avatarUrl) {
        final url? => ref.watch(mediaImageResolverProvider)(url),
        null => null,
      },
      onSelect: (destination) {
        if (destination == current) return;
        switch (destination) {
          case AppNavDestination.home:
            context.go(AppRoutes.home);
          case AppNavDestination.cityWall:
            context.go(AppRoutes.cityWall);
          case AppNavDestination.profile:
            context.go(AppRoutes.myProfile);
          case AppNavDestination.messages:
            context.go(AppRoutes.messages);
        }
      },
      onMecraaPressed: () async {
        final service = await showMecraaServicesSheet(
          context,
          districtLabel: district == null ? '' : districtLabel(l10n, district),
        );
        if (service == null || !context.mounted) return;
        soon(l10n.serviceSoon(service.label(l10n)));
      },
    );
  }
}
