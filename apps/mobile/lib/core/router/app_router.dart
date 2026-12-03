import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/component_gallery/presentation/component_gallery_screen.dart';
import '../../features/health/presentation/health_screen.dart';
import '../../features/theme_preview/presentation/theme_preview_screen.dart';

abstract final class AppRoutes {
  static const String health = '/';
  static const String themePreview = '/theme-preview';
  static const String componentGallery = '/component-gallery';
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: AppRoutes.health,
    routes: [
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
  ref.onDispose(router.dispose);
  return router;
});
