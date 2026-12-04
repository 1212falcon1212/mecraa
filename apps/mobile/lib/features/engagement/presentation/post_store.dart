import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../posts/domain/post.dart';
import '../data/engagement_repository.dart';

/// Posts as they have changed in this session, by id.
///
/// A post is shown in several places at once (both feeds, the full screen
/// wall, its own screen). Whatever liked or commented on it puts the new
/// version here, and every place shows that instead of the copy it loaded.
class PostStore extends Notifier<Map<String, Post>> {
  @override
  Map<String, Post> build() => const {};

  void put(Post post) => state = {...state, post.id: post};

  /// Drops local versions of posts that were just loaded again.
  void forget(Iterable<String> ids) {
    final stale = ids.where(state.containsKey).toSet();
    if (stale.isEmpty) return;
    state = {
      for (final entry in state.entries)
        if (!stale.contains(entry.key)) entry.key: entry.value,
    };
  }

  /// Likes or unlikes [post] at once and settles with the API's answer.
  /// Returns false, with the like put back, when the API refused.
  Future<bool> toggleLike(Post post) async {
    final liked = !post.likedByMe;
    put(
      post.copyWith(
        likedByMe: liked,
        likeCount: post.likeCount + (liked ? 1 : -1),
      ),
    );
    try {
      final saved = await ref
          .read(engagementRepositoryProvider)
          .setLiked(post.id, liked: liked);
      if (ref.mounted) put(saved);
      return true;
    } on Object {
      if (ref.mounted) put(post);
      return false;
    }
  }
}

final postStoreProvider = NotifierProvider<PostStore, Map<String, Post>>(
  PostStore.new,
);

/// The newest known version of [post].
extension LivePost on WidgetRef {
  Post watchPost(Post post) =>
      watch(postStoreProvider.select((posts) => posts[post.id])) ?? post;
}
