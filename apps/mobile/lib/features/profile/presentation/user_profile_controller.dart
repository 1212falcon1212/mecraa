import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/profile_repository.dart';
import '../domain/profile.dart';

/// Another user's public profile, by username.
final userProfileProvider = FutureProvider.autoDispose
    .family<PublicProfile, String>((ref, username) {
      return ref.watch(profileRepositoryProvider).fetchByUsername(username);
    }, retry: (retryCount, error) => null);
