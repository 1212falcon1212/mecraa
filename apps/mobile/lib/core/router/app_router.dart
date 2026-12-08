import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/domain/auth_models.dart';
import '../../features/auth/presentation/code_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/phone_screen.dart';
import '../../features/auth/presentation/session_controller.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/component_gallery/presentation/component_gallery_screen.dart';
import '../../features/feed/presentation/city_wall_screen.dart';
import '../../features/feed/presentation/home_screen.dart';
import '../../features/health/presentation/health_screen.dart';
import '../../features/location/presentation/district_picker_screen.dart';
import '../../features/location/presentation/location_screen.dart';
import '../../features/messaging/domain/conversation.dart';
import '../../features/messaging/presentation/chat_screen.dart';
import '../../features/messaging/presentation/inbox_screen.dart';
import '../../features/messaging/presentation/requests_screen.dart';
import '../../features/network/presentation/connections_screen.dart';
import '../../features/posts/domain/post.dart';
import '../../features/posts/presentation/create_post_screen.dart';
import '../../features/posts/presentation/place_screen.dart';
import '../../features/posts/presentation/post_screen.dart';
import '../../features/profile/presentation/edit_profile_screen.dart';
import '../../features/profile/presentation/my_profile_screen.dart';
import '../../features/profile/domain/profile.dart';
import '../../features/profile/presentation/profile_setup_screen.dart';
import '../../features/profile/presentation/user_profile_screen.dart';
import '../../features/search/presentation/search_screen.dart';
import '../../features/stories/domain/story.dart';
import '../../features/stories/presentation/create_story_screen.dart';
import '../../features/stories/presentation/story_viewer_screen.dart';
import '../../features/theme_preview/presentation/theme_preview_screen.dart';

abstract final class AppRoutes {
  /// Where a signed-in user with a complete profile lands.
  static const String home = '/';

  /// Kent Duvarı as a full screen vertical feed.
  static const String cityWall = '/wall';

  /// The message list.
  static const String messages = '/messages';

  /// Threads waiting for the user's acceptance.
  static const String messageRequests = '/messages/requests';

  /// One conversation; `extra` carries the [Conversation].
  static String chat(String id) => '/messages/${Uri.encodeComponent(id)}';

  /// The signed-in user's own profile.
  static const String myProfile = '/me';
  static const String profileSetup = '/profile/setup';
  static const String profileEdit = '/profile/edit';

  /// Another user's profile.
  static String userProfile(String username) =>
      '/u/${Uri.encodeComponent(username)}';

  /// The connections of the user with this id.
  static String connections(String userId) =>
      '/network/${Uri.encodeComponent(userId)}';

  /// Composer; pops with the created post.
  static const String postCreate = '/posts/new';

  static String post(String id) => '/p/${Uri.encodeComponent(id)}';

  /// The posts shared at one place.
  static String place(String id) => '/places/${Uri.encodeComponent(id)}';

  /// People, places and posts of the district.
  static const String search = '/search';

  /// The story viewer; `extra` carries the [StoryViewerArgs].
  static const String stories = '/stories';

  /// Story composer; pops with the shared story.
  static const String storyCreate = '/stories/new';

  /// Developer screen (API health, theme and component previews).
  static const String health = '/dev';
  static const String splash = '/splash';
  static const String login = '/login';
  static const String loginRegister = '/login/register';
  static const String loginReset = '/login/reset';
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
    initialLocation: AppRoutes.home,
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

      // Then what registration asks for: a username, which the rest of the
      // app shows and links to, an e-mail address and a password.
      final hasProfile = session.value?.isComplete ?? false;
      final onSetup = location == AppRoutes.profileSetup;
      if (!hasProfile) {
        return onSetup ? null : AppRoutes.profileSetup;
      }
      if (onSignIn || onLocation || onSetup || location == AppRoutes.splash) {
        return AppRoutes.home;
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
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.loginRegister,
        builder: (context, state) => const PhoneScreen(),
      ),
      GoRoute(
        path: AppRoutes.loginReset,
        builder: (context, state) =>
            const PhoneScreen(purpose: OtpPurpose.reset),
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
        path: AppRoutes.profileSetup,
        builder: (context, state) => const ProfileSetupScreen(),
      ),
      // The destinations of the bottom navigation swap without a transition.
      GoRoute(
        path: AppRoutes.home,
        pageBuilder: (context, state) =>
            NoTransitionPage(key: state.pageKey, child: const HomeScreen()),
      ),
      GoRoute(
        path: AppRoutes.cityWall,
        pageBuilder: (context, state) =>
            NoTransitionPage(key: state.pageKey, child: const CityWallScreen()),
      ),
      GoRoute(
        path: AppRoutes.myProfile,
        pageBuilder: (context, state) => NoTransitionPage(
          key: state.pageKey,
          child: const MyProfileScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.messages,
        pageBuilder: (context, state) =>
            NoTransitionPage(key: state.pageKey, child: const InboxScreen()),
      ),
      GoRoute(
        path: AppRoutes.messageRequests,
        builder: (context, state) => const RequestsScreen(),
      ),
      GoRoute(
        path: '/messages/:id',
        // A chat opens from a conversation the app already holds.
        redirect: (context, state) =>
            state.extra is Conversation ? null : AppRoutes.messages,
        builder: (context, state) =>
            ChatScreen(conversation: state.extra! as Conversation),
      ),
      GoRoute(
        path: AppRoutes.profileEdit,
        builder: (context, state) => const EditProfileScreen(),
      ),
      GoRoute(
        path: '/u/:username',
        builder: (context, state) {
          final username = UsernameRules.normalize(
            state.pathParameters['username']!,
          );
          // One's own name opens the own profile, which can be edited.
          final own = ref.read(sessionControllerProvider).value?.username;
          return username == own
              ? const MyProfileScreen()
              : UserProfileScreen(username: username);
        },
      ),
      GoRoute(
        path: '/network/:userId',
        builder: (context, state) =>
            ConnectionsScreen(userId: state.pathParameters['userId']!),
      ),
      GoRoute(
        path: AppRoutes.postCreate,
        pageBuilder: (context, state) => MaterialPage<Post>(
          key: state.pageKey,
          fullscreenDialog: true,
          child: const CreatePostScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.storyCreate,
        pageBuilder: (context, state) => MaterialPage<Story>(
          key: state.pageKey,
          fullscreenDialog: true,
          child: const CreateStoryScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.stories,
        // The viewer opens from stories the app already holds.
        redirect: (context, state) =>
            state.extra is StoryViewerArgs ? null : AppRoutes.home,
        pageBuilder: (context, state) => MaterialPage<void>(
          key: state.pageKey,
          fullscreenDialog: true,
          child: StoryViewerScreen(args: state.extra! as StoryViewerArgs),
        ),
      ),
      GoRoute(
        path: '/p/:id',
        builder: (context, state) =>
            PostScreen(postId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/places/:id',
        builder: (context, state) =>
            PlaceScreen(placeId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: AppRoutes.search,
        builder: (context, state) => const SearchScreen(),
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
