import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../posts/domain/post_failure.dart';
import '../data/story_repository.dart';
import '../domain/story.dart';

/// The home rail. Seen marks and deletions are applied here at once, so
/// the rings follow what the user just watched.
class StoryRailController extends AsyncNotifier<StoryRail> {
  @override
  Future<StoryRail> build() => ref.watch(storyRepositoryProvider).rail();

  /// Puts a story the user just shared at the end of their own.
  void add(Story story) {
    final rail = state.value;
    if (rail == null) {
      ref.invalidateSelf();
      return;
    }
    state = AsyncData(
      StoryRail(mine: [...rail.mine, story], groups: rail.groups),
    );
  }

  /// Marks a story of someone else as watched.
  Future<void> markSeen(Story story) async {
    if (story.seenByMe) return;
    final rail = state.value;
    if (rail != null) {
      state = AsyncData(
        StoryRail(
          mine: rail.mine,
          groups: [
            for (final group in rail.groups)
              StoryGroup(
                connected: group.connected,
                stories: [
                  for (final item in group.stories)
                    item.id == story.id ? item.seen() : item,
                ],
              ),
          ],
        ),
      );
    }
    try {
      await ref.read(storyRepositoryProvider).markSeen(story.id);
    } on PostFailure {
      // The ring is a convenience; the next refresh tells the truth.
    }
  }

  /// Swaps in a changed copy of one of the user's own stories.
  void replace(Story story) {
    final rail = state.value;
    if (rail == null) return;
    state = AsyncData(
      StoryRail(
        mine: [
          for (final item in rail.mine) item.id == story.id ? story : item,
        ],
        groups: rail.groups,
      ),
    );
  }

  /// Deletes one of the user's own stories. Throws [PostFailure].
  Future<void> remove(Story story) async {
    await ref.read(storyRepositoryProvider).delete(story.id);
    if (!ref.mounted) return;
    final rail = state.value;
    if (rail == null) return;
    state = AsyncData(
      StoryRail(
        mine: [
          for (final item in rail.mine)
            if (item.id != story.id) item,
        ],
        groups: rail.groups,
      ),
    );
  }
}

final storyRailProvider = AsyncNotifierProvider<StoryRailController, StoryRail>(
  StoryRailController.new,
);

/// The running stories of one person that the signed-in user may see.
final userStoriesProvider = FutureProvider.autoDispose
    .family<List<Story>, String>((ref, username) {
      return ref.watch(storyRepositoryProvider).byUser(username);
    });

/// The signed-in user's story archive.
final storyArchiveProvider = FutureProvider.autoDispose<StoryArchive>((ref) {
  return ref.watch(storyRepositoryProvider).archive();
});
