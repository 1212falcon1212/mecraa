import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/formatting/time_ago.dart';
import '../../../core/media/media_image.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/azurea_tokens.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../core/widgets/card_avatar.dart';
import '../../../core/widgets/sheet_header.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/session_controller.dart';
import '../../posts/domain/post.dart';
import '../../posts/domain/post_failure.dart';
import '../../posts/presentation/post_messages.dart';
import '../data/engagement_repository.dart';
import '../domain/comment.dart';
import 'post_store.dart';

/// Opens the comments of [post]: the list, and a field to add one unless
/// the author turned comments off.
Future<void> showCommentsSheet(BuildContext context, Post post) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => Padding(
      // Keeps the field above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: listSheetHeightFactor,
        child: CommentsSheet(post: post),
      ),
    ),
  );
}

class CommentsSheet extends ConsumerStatefulWidget {
  const CommentsSheet({super.key, required this.post});

  final Post post;

  @override
  ConsumerState<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends ConsumerState<CommentsSheet> {
  final _field = TextEditingController();
  final List<Comment> _comments = [];
  String? _nextCursor;
  bool _loading = true;
  bool _loadFailed = false;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _field.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Post get _post => ref.read(postStoreProvider)[widget.post.id] ?? widget.post;

  void _countChanged(int delta) {
    final post = _post;
    ref
        .read(postStoreProvider.notifier)
        .put(post.copyWith(commentCount: post.commentCount + delta));
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final page = await ref
          .read(engagementRepositoryProvider)
          .comments(widget.post.id, cursor: _nextCursor);
      if (!mounted) return;
      setState(() {
        _comments.addAll(page.items);
        _nextCursor = page.nextCursor;
        _loading = false;
      });
    } on PostFailure {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  Future<void> _send() async {
    final text = _field.text.trim();
    if (text.isEmpty || _sending) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final comment = await ref
          .read(engagementRepositoryProvider)
          .addComment(widget.post.id, text);
      if (!mounted) return;
      _countChanged(1);
      _field.clear();
      setState(() {
        // New comments belong at the end, which may not be loaded yet.
        if (_nextCursor == null) _comments.add(comment);
        _sending = false;
      });
    } on PostFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = postFailureMessage(l10n, failure);
      });
    }
  }

  Future<void> _remove(Comment comment) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(engagementRepositoryProvider)
          .removeComment(widget.post.id, comment.id);
      if (!mounted) return;
      _countChanged(-1);
      setState(() => _comments.remove(comment));
    } on PostFailure catch (failure) {
      if (!mounted) return;
      setState(() => _error = postFailureMessage(l10n, failure));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final me = ref.watch(sessionControllerProvider).value?.id;
    final image = ref.watch(mediaImageResolverProvider);

    final Widget list;
    if (_comments.isEmpty && _loading) {
      list = const Center(child: CircularProgressIndicator());
    } else if (_comments.isEmpty && _loadFailed) {
      list = SheetMessage(
        icon: Icons.cloud_off_outlined,
        title: l10n.commentsLoadError,
        action: TextButton(onPressed: _load, child: Text(l10n.locationRetry)),
      );
    } else if (_comments.isEmpty) {
      list = widget.post.commentsEnabled
          ? SheetMessage(
              icon: Icons.chat_bubble_outline,
              title: l10n.commentsEmptyTitle,
              body: l10n.commentsEmptyBody,
            )
          : SheetMessage(
              icon: Icons.comments_disabled_outlined,
              title: l10n.commentsDisabled,
            );
    } else {
      list = ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        children: [
          for (final comment in _comments)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.pageMargin,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.md,
                children: [
                  CardAvatar(
                    name: comment.authorUsername,
                    size: CardAvatarSize.nav,
                    image: switch (comment.authorAvatarUrl) {
                      final url? => image(url),
                      null => null,
                    },
                    semanticLabel: l10n.avatarOf(comment.authorUsername),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          spacing: AppSpacing.sm,
                          children: [
                            Flexible(
                              child: Text(
                                comment.authorUsername,
                                style: theme.textTheme.titleSmall,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              formatTimeAgo(l10n, comment.createdAt),
                              style: theme.azurea.mono,
                            ),
                          ],
                        ),
                        Text(comment.text, style: theme.textTheme.bodyMedium),
                      ],
                    ),
                  ),
                  // One's own comments, and any comment on one's own post.
                  if (comment.authorId == me || widget.post.authorId == me)
                    AppIconButton(
                      icon: Icons.delete_outline,
                      label: l10n.commentDelete,
                      color: scheme.onSurfaceVariant,
                      onPressed: () => _remove(comment),
                    ),
                ],
              ),
            ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_nextCursor != null || _loadFailed)
            TextButton(
              onPressed: _load,
              child: Text(
                _loadFailed ? l10n.locationRetry : l10n.commentsLoadMore,
              ),
            ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(title: l10n.commentsTitle),
        Divider(height: 1, color: theme.azurea.hairline),
        Expanded(child: list),
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.pageMargin,
              ),
              child: Text(
                error,
                style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
              ),
            ),
          ),
        if (widget.post.commentsEnabled)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.pageMargin,
              AppSpacing.sm,
              AppSpacing.sm,
              AppSpacing.md,
            ),
            child: Row(
              spacing: AppSpacing.sm,
              children: [
                Expanded(
                  child: TextField(
                    controller: _field,
                    enabled: !_sending,
                    maxLength: CommentLimits.maxLength,
                    minLines: 1,
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: l10n.commentsHint,
                      counterText: '',
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _field.text.trim().isEmpty || _sending
                      ? null
                      : _send,
                  child: Text(l10n.commentsSend),
                ),
              ],
            ),
          )
        else if (_comments.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Text(
              l10n.commentsDisabled,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }
}
