import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/domain/auth_models.dart';
import '../../features/auth/presentation/code_screen.dart';
import '../../features/auth/presentation/phone_screen.dart';
import '../../features/auth/presentation/session_controller.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/component_gallery/presentation/component_gallery_screen.dart';
import '../../features/health/presentation/health_screen.dart';
import '../../features/location/presentation/district_picker_screen.dart';
import '../../features/location/presentation/location_screen.dart';
import '../../features/theme_preview/presentation/theme_preview_screen.dart';

abstract final class AppRoutes {
  static const String health = '/';
  static const String splash = '/splash';
  static const String login = '/login';
  static const String loginCode = '/login/code';
  static const String location = '/location';
  static const String locationPick = '/location/pick';
  static const String themePreview = '/theme-preview';
  static const String componentGallery = '/component-gallery';
}

final appRouterProvider = Provider<GoRouter>((ref) {
  // Re-runs the redirect whenever the session changes.
  final sessionChanges = ValueNotifier<int>(0);
  ref.listen(sessionControllerProvider, (_, _) => sessionChanges.value++);

  final router = GoRouter(
    initialLocation: AppRoutes.health,
    refreshListenable: sessionChanges,
    redirect: (context, state) {
      final session = ref.read(sessionControllerProvider);
      final location = state.matchedLocation;

      if (session.isLoading && !session.hasValue) {
        return location == AppRoutes.splash ? null : AppRoutes.splash;
      }

      final signedIn = session.value != null;
      final onSignIn = location.startsWith(AppRoutes.login);
      if (!signedIn) {
        return onSignIn ? null : AppRoutes.login;
      }

      // Everything past sign-in is district based, so the district comes
      // first.
      final hasDistrict = session.value?.district != null;
      final onLocation = location.startsWith(AppRoutes.location);
      if (!hasDistrict) {
        return onLocation ? null : AppRoutes.location;
      }
      if (onSignIn || onLocation || location == AppRoutes.splash) {
        return AppRoutes.health;
      }
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const PhoneScreen(),
      ),
      GoRoute(
        path: AppRoutes.loginCode,
        // The code screen only makes sense right after a code was requested.
        redirect: (context, state) =>
            state.extra is OtpChallenge ? null : AppRoutes.login,
        builder: (context, state) =>
            CodeScreen(challenge: state.extra! as OtpChallenge),
      ),
      GoRoute(
        path: AppRoutes.location,
        builder: (context, state) => const LocationScreen(),
      ),
      GoRoute(
        path: AppRoutes.locationPick,
        builder: (context, state) => const DistrictPickerScreen(),
      ),
      GoRoute(
        path: AppRoutes.health,
        builder: (context, state) => const HealthScreen(),
      ),
      GoRoute(
        path: AppRoutes.themePreview,
        builder: (context, state) => const ThemePreviewScreen(),
      ),
      GoRoute(
        path: AppRoutes.componentGallery,
        builder: (context, state) => const ComponentGalleryScreen(),
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    sessionChanges.dispose();
  });
  return router;
});
