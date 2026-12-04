import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mecraa/app.dart';
import 'package:mecraa/core/router/app_router.dart';

/// Moves from the home screen to the signed-in user's own profile, for
/// tests whose subject starts there. Does nothing anywhere else.
Future<void> showMyProfileIfHome(WidgetTester tester) async {
  final app = find.byType(MecraaApp);
  if (app.evaluate().isEmpty) return;
  final router = ProviderScope.containerOf(tester.element(app))
      .read(appRouterProvider);
  if (router.state.matchedLocation != AppRoutes.home) return;
  router.go(AppRoutes.myProfile);
  await tester.pumpAndSettle();
}
