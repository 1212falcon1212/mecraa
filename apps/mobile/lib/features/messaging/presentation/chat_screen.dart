import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/formatting/chat_time.dart';
import '../../../core/media/media_image.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/azurea_tokens.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../core/widgets/card_avatar.dart';
import '../../../core/widgets/sheet_header.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/session_controller.dart';
import '../../network/presentation/block_action.dart';
import '../../posts/domain/post.dart';
import '../data/messaging_repository.dart';
import '../domain/conversation.dart';
import 'messaging_controllers.dart';
import 'messaging_messages.dart';

enum _ChatMenu { profile, delete, block }

/// One conversation: its messages and the field to write the next one.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.conversation});

  /// The thread as it was when the screen opened.
  final Conversation conversation;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _input = TextEditingController();
  bool _sending = false;

  /// How close to the oldest loaded message the next page is asked for.
  static const double _loadMoreDistance = 400;

  String get _id => widget.conversation.id;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  /// Asks the server how the thread stands now.
  Future<void> _refreshStanding() async {
    try {
      final fresh = await ref
          .read(messagingRepositoryProvider)
          .open(widget.conversation.peer.id);
      if (mounted) {
        ref.read(threadProvider(_id).notifier).setConversation(fresh);
      }
    } on MessagingFailure {
      // The thread keeps the state it had.
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sending = true);
    try {
      await ref.read(threadProvider(_id).notifier).send(text);
      _input.clear();
    } on MessagingFailure catch (failure) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(messagingFailureMessage(l10n, failure))),
        );
    }
    // Whether more may be written can change with every message.
    await _refreshStanding();
    if (mounted) setState(() => _sending = false);
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.chatDeleteTitle),
        content: Text(l10n.chatDeleteBody(widget.conversation.peer.username)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.connectionCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.chatDelete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(messagingRepositoryProvider).clear(_id);
    } on MessagingFailure catch (failure) {
      messenger.showSnackBar(
        SnackBar(content: Text(messagingFailureMessage(l10n, failure))),
      );
      return;
    }
    if (!mounted) return;
    ref.read(inboxProvider.notifier).remove(_id);
    messenger.showSnackBar(SnackBar(content: Text(l10n.chatDeleted)));
    router.pop();
  }

  Future<void> _block() async {
    final peer = widget.conversation.peer;
    final done = await setUserBlocked(
      context,
      ref,
      userId: peer.id,
      username: peer.username,
      block: true,
    );
    if (done && mounted) await _refreshStanding();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final provider = threadProvider(_id);
    final state = ref.watch(provider);
    final thread = state.value;
    final listed = ref
        .watch(inboxProvider)
        .value
        ?.where((item) => item.id == _id)
        .firstOrNull;
    final conversation = thread?.conversation ?? listed ?? widget.conversation;
    final peer = conversation.peer;
    final me = ref.watch(sessionControllerProvider).value?.id;
    void openProfile() => context.push(AppRoutes.userProfile(peer.username));

    final Widget body;
    if (thread == null) {
      body = state.hasError && !state.isLoading
          ? SheetMessage(
              icon: Icons.cloud_off_outlined,
              title: l10n.chatLoadError,
              action: TextButton(
                onPressed: () => ref.invalidate(provider),
                child: Text(l10n.locationRetry),
              ),
            )
          : const Center(child: CircularProgressIndicator());
    } else if (thread.messages.isEmpty) {
      body = SheetMessage(
        icon: Icons.forum_outlined,
        title: l10n.chatEmptyTitle,
        body: l10n.chatEmptyBody(peer.username),
      );
    } else {
      final messages = thread.messages;
      body = NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          // Reversed: the end of the scroll range is the oldest message.
          if (notification.metrics.extentAfter < _loadMoreDistance &&
              thread.hasMore &&
              !thread.loadingMore) {
            ref.read(provider.notifier).loadMore();
          }
          return false;
        },
        child: ListView.builder(
          reverse: true,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pageMargin,
            vertical: AppSpacing.md,
          ),
          itemCount: messages.length + (thread.loadingMore ? 1 : 0),
          itemBuilder: (context, index) {
            if (index == messages.length) {
              return const Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final message = messages[index];
            final older = index + 1 < messages.length
                ? messages[index + 1]
                : null;
            final startsDay =
                older == null ||
                !isSameChatDay(older.createdAt, message.createdAt);
            return Column(
              key: ValueKey(message.id),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // The heading of a day shows once its first message is
                // certain, which it is not while older ones may follow.
                if (startsDay && (older != null || !thread.hasMore))
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.md,
                    ),
                    child: Text(
                      formatChatDay(l10n, message.createdAt).toUpperCase(),
                      style: theme.azurea.mono,
                      textAlign: TextAlign.center,
                    ),
                  ),
                _Bubble(message: message, mine: message.senderId == me),
              ],
            );
          },
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: InkWell(
          onTap: openProfile,
          child: Row(
            spacing: AppSpacing.md,
            children: [
              CardAvatar(
                name: peer.username,
                size: CardAvatarSize.nav,
                image: switch (peer.avatarUrl) {
                  final url? => ref.watch(mediaImageResolverProvider)(url),
                  null => null,
                },
              ),
              Expanded(
                child: Text(
                  peer.username,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        actions: [
          PopupMenuButton<_ChatMenu>(
            tooltip: l10n.chatOptions,
            onSelected: (choice) => switch (choice) {
              _ChatMenu.profile => openProfile(),
              _ChatMenu.delete => _delete(),
              _ChatMenu.block => _block(),
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: _ChatMenu.profile,
                child: Text(l10n.chatViewProfile),
              ),
              PopupMenuItem(
                value: _ChatMenu.delete,
                child: Text(l10n.chatDelete),
              ),
              PopupMenuItem(
                value: _ChatMenu.block,
                child: Text(l10n.blockUser),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: body),
            Divider(height: 1, color: theme.azurea.hairline),
            if (conversation.canSend)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.pageMargin,
                  AppSpacing.sm,
                  AppSpacing.sm,
                  AppSpacing.sm,
                ),
                child: Row(
                  spacing: AppSpacing.sm,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _input,
                        minLines: 1,
                        maxLines: 5,
                        maxLength: _maxLength,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          hintText: l10n.chatInputHint,
                          counterText: '',
                        ),
                      ),
                    ),
                    AppIconButton(
                      icon: Icons.send,
                      label: l10n.chatSend,
                      color: theme.colorScheme.primary,
                      onPressed: _sending ? null : _send,
                    ),
                  ],
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Text(
                  conversation.awaitingAcceptance
                      ? l10n.chatAwaitingAcceptance(peer.username)
                      : l10n.chatCannotSend,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// The API's limit for one message.
  static const int _maxLength = 2000;
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.mine});

  final ChatMessage message;
  final bool mine;

  /// The share of the width a bubble may take.
  static const double _widthFactor = 0.78;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (background, foreground) = mine
        ? (scheme.primary, scheme.onPrimary)
        : (scheme.surfaceContainerHigh, scheme.onSurface);
    const corner = Radius.circular(AppRadius.lg);
    const tail = Radius.circular(AppRadius.sm / 2);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: mine
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        spacing: AppSpacing.xs / 2,
        children: [
          FractionallySizedBox(
            widthFactor: _widthFactor,
            alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
            child: Align(
              alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
              child: switch (message.type) {
                ChatMessageType.post => _SharedPost(post: message.post),
                ChatMessageType.text => DecoratedBox(
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.only(
                      topLeft: corner,
                      topRight: corner,
                      bottomLeft: mine ? corner : tail,
                      bottomRight: mine ? tail : corner,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    child: Text(
                      message.text ?? '',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: foreground,
                      ),
                    ),
                  ),
                ),
              },
            ),
          ),
          Text(
            formatMessageTime(l10n, message.createdAt),
            style: theme.azurea.mono,
          ),
        ],
      ),
    );
  }
}

/// A post someone passed on; opens the post when tapped.
class _SharedPost extends ConsumerWidget {
  const _SharedPost({required this.post});

  /// Null when the post is gone or hidden from the reader.
  final Post? post;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final post = this.post;
    final shape = RoundedRectangleBorder(
      borderRadius: AppRadius.lgAll,
      side: BorderSide(color: theme.azurea.hairline),
    );

    if (post == null) {
      return DecoratedBox(
        decoration: ShapeDecoration(shape: shape),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Text(
            l10n.chatSharedPostGone,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    final image = ref.watch(mediaImageResolverProvider);
    final asset = post.media.firstOrNull;
    final cover = switch (asset) {
      null => null,
      _ when asset.isVideo => asset.posterUrl,
      _ => asset.url,
    };
    final caption = post.text;

    return Semantics(
      button: true,
      label: l10n.chatSharedPost,
      child: Material(
        color: scheme.surfaceContainerLowest,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(AppRoutes.post(post.id)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.xs,
                  children: [
                    Text(
                      l10n.chatSharedPost,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.primary,
                      ),
                    ),
                    Text(
                      post.authorUsername,
                      style: theme.textTheme.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (cover != null)
                AspectRatio(
                  aspectRatio: 1,
                  child: Image(image: image(cover), fit: BoxFit.cover),
                ),
              if (caption != null && caption.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(
                    caption,
                    style: theme.textTheme.bodyMedium,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
