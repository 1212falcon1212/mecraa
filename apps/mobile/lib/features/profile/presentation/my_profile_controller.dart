import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/session_controller.dart';
import '../data/profile_repository.dart';
import '../domain/profile.dart';

/// The signed-in user's profile, fetched from the API. The profile fields
/// kept in the session are refreshed along the way, so the rest of the app
/// sees changes made on another device.
final myProfileProvider = FutureProvider.autoDispose<MyProfile>((ref) async {
  final profile = await ref.watch(profileRepositoryProvider).fetchMine();
  await ref.read(sessionControllerProvider.notifier).setProfile(profile.user);
  return profile;
}, retry: (retryCount, error) => null);
