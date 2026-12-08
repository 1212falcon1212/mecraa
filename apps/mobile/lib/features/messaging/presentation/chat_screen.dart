import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/formatting/chat_time.dart';
import '../../../core/media/media_image.dart';
import '../../../core/media/photo_messages.dart';
import '../../../core/media/photo_picker.dart';
import '../../../core/media/video_picker.dart';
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
import '../../posts/data/post_repository.dart';
import '../../posts/domain/post.dart';
import '../../posts/domain/post_failure.dart';
import '../../stories/data/story_repository.dart';
import '../../stories/domain/story.dart';
import '../../stories/presentation/story_viewer_screen.dart';
import '../data/messaging_repository.dart';
import '../domain/conversation.dart';
import 'media_viewer.dart';
import 'messaging_controllers.dart';
import 'messaging_messages.dart';

enum _ChatMenu { profile, delete, block }

enum _AttachKind { photo, video, camera }

typedef _Attachment = ({_AttachKind kind, bool viewOnce});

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

  /// View-once messages being fetched right now.
  final Set<String> _opening = {};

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

  /// Asks what to send and whether the recipient may open it only once.
  Future<_Attachment?> _askAttachment() {
    final l10n = AppLocalizations.of(context);
    var viewOnce = false;
    return showModalBottomSheet<_Attachment>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) {
          Widget choice(_AttachKind kind, IconData icon, String label) {
            return ListTile(
              leading: Icon(icon),
              title: Text(label),
              onTap: () =>
                  Navigator.of(context).pop((kind: kind, viewOnce: viewOnce)),
            );
          }

          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  value: viewOnce,
                  title: Text(l10n.chatViewOnce),
                  subtitle: Text(l10n.chatViewOnceHint),
                  onChanged: (value) => setSheetState(() => viewOnce = value),
                ),
                const Divider(height: 1),
                choice(
                  _AttachKind.photo,
                  Icons.photo_library_outlined,
                  l10n.chatAttachPhoto,
                ),
                choice(
                  _AttachKind.video,
                  Icons.video_library_outlined,
                  l10n.chatAttachVideo,
                ),
                choice(
                  _AttachKind.camera,
                  Icons.photo_camera_outlined,
                  l10n.chatAttachCamera,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Lets the user pick a photo or video, uploads it and sends it.
  Future<void> _attach() async {
    if (_sending) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final attachment = await _askAttachment();
    if (attachment == null || !mounted) return;
    void explain(String message) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));

    setState(() => _sending = true);
    try {
      final posts = ref.read(postRepositoryProvider);
      String? mediaId;
      if (attachment.kind == _AttachKind.video) {
        final video = await ref
            .read(videoPickerProvider)
            .pick(PhotoSource.gallery);
        if (video != null) {
          mediaId = await posts.uploadVideo(video);
          await posts.waitForVideo(mediaId);
        }
      } else {
        final photo = await ref
            .read(photoPickerProvider)
            .pick(
              attachment.kind == _AttachKind.camera
                  ? PhotoSource.camera
                  : PhotoSource.gallery,
            );
        if (photo != null) mediaId = await posts.uploadPhoto(photo);
      }
      if (mediaId != null && mounted) {
        await ref
            .read(threadProvider(_id).notifier)
            .sendMedia(mediaId, viewOnce: attachment.viewOnce);
      }
    } on MessagingFailure catch (failure) {
      explain(messagingFailureMessage(l10n, failure));
    } on PhotoPickFailure catch (failure) {
      explain(photoPickFailureMessage(l10n, failure));
    } on PostFailure {
      explain(l10n.chatMediaError);
    }
    await _refreshStanding();
    if (mounted) setState(() => _sending = false);
  }

  /// Fetches a view-once message, which the server allows a single time,
  /// and shows it until the user closes it.
  Future<void> _openOnce(ChatMessage message) async {
    if (!_opening.add(message.id)) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final thread = ref.read(threadProvider(_id).notifier);
    try {
      final bytes = await ref
          .read(messagingRepositoryProvider)
          .openOnce(_id, message.id);
      if (!mounted) return;
      thread.markOpened(message.id);
      if (message.type == ChatMessageType.video) {
        final file = File(
          '${Directory.systemTemp.path}/mecraa-once-${message.id}.mp4',
        );
        await file.writeAsBytes(bytes, flush: true);
        try {
          if (mounted) await showMediaViewer(context, ViewedVideo(file.uri));
        } finally {
          if (file.existsSync()) await file.delete();
        }
      } else {
        await showMediaViewer(context, ViewedPhoto(MemoryImage(bytes)));
      }
    } on MessagingFailure catch (failure) {
      if (failure.code == MessagingFailureCode.alreadyOpened && mounted) {
        thread.markOpened(message.id);
      }
      messenger.showSnackBar(
        SnackBar(content: Text(messagingFailureMessage(l10n, failure))),
      );
    } finally {
      _opening.remove(message.id);
    }
  }

  /// Moves a request to the message list.
  Future<void> _accept() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(messagingRepositoryProvider).accept(_id);
    } on MessagingFailure catch (failure) {
      messenger.showSnackBar(
        SnackBar(content: Text(messagingFailureMessage(l10n, failure))),
      );
      return;
    }
    if (!mounted) return;
    ref.read(requestsProvider.notifier).remove(_id);
    unawaited(ref.read(inboxProvider.notifier).reload());
    messenger.showSnackBar(SnackBar(content: Text(l10n.chatAccepted)));
    await _refreshStanding();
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
    ref.read(requestsProvider.notifier).remove(_id);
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
    // Keeps the request box alive while one of its threads is open.
    ref.watch(requestsProvider);
    final conversation = thread?.conversation ?? listed ?? widget.conversation;
    final peer = conversation.peer;
    final me = ref.watch(sessionControllerProvider).value?.id;
    final online =
        ref.watch(presenceProvider).value?.isOnline(peer.id) ?? false;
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
                _Bubble(
                  message: message,
                  mine: message.senderId == me,
                  onOpenOnce: () => _openOnce(message),
                ),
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      peer.username,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (online)
                      Text(
                        l10n.presenceOnline,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                  ],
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
            if (_sending) const LinearProgressIndicator(),
            Divider(height: 1, color: theme.azurea.hairline),
            if (conversation.isRequest)
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  spacing: AppSpacing.md,
                  children: [
                    Text(
                      l10n.chatRequestNotice(peer.username),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    Row(
                      spacing: AppSpacing.sm,
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _block,
                            child: Text(l10n.blockUser),
                          ),
                        ),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _delete,
                            child: Text(l10n.chatRequestDelete),
                          ),
                        ),
                        Expanded(
                          child: FilledButton(
                            onPressed: _accept,
                            child: Text(l10n.chatAccept),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              )
            else if (conversation.canSend)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.sm,
                  AppSpacing.sm,
                  AppSpacing.sm,
                  AppSpacing.sm,
                ),
                child: Row(
                  spacing: AppSpacing.sm,
                  children: [
                    AppIconButton(
                      icon: Icons.add_photo_alternate_outlined,
                      label: l10n.chatAttach,
                      onPressed: _sending ? null : _attach,
                    ),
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
  const _Bubble({
    required this.message,
    required this.mine,
    required this.onOpenOnce,
  });

  final ChatMessage message;
  final bool mine;

  /// Opens a view-once message the user received.
  final VoidCallback onOpenOnce;

  /// The share of the width a bubble may take.
  static const double _widthFactor = 0.78;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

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
                ChatMessageType.photo || ChatMessageType.video
                    when message.viewOnce =>
                  _ViewOnce(message: message, mine: mine, onOpen: onOpenOnce),
                ChatMessageType.photo ||
                ChatMessageType.video => _MediaMessage(message: message),
                ChatMessageType.story => _StoryReply(
                  message: message,
                  mine: mine,
                ),
                ChatMessageType.text => _TextBubble(
                  text: message.text ?? '',
                  mine: mine,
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

/// The words of a message on its coloured ground.
class _TextBubble extends StatelessWidget {
  const _TextBubble({required this.text, required this.mine});

  final String text;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (background, foreground) = mine
        ? (scheme.primary, scheme.onPrimary)
        : (scheme.surfaceContainerHigh, scheme.onSurface);
    const corner = Radius.circular(AppRadius.lg);
    const tail = Radius.circular(AppRadius.sm / 2);

    return DecoratedBox(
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
          text,
          style: theme.textTheme.bodyMedium?.copyWith(color: foreground),
        ),
      ),
    );
  }
}

/// An answer to a story: a small picture of the story, which opens it
/// while it is still running, and what was said.
class _StoryReply extends ConsumerWidget {
  const _StoryReply({required this.message, required this.mine});

  final ChatMessage message;
  final bool mine;

  static const double _thumbWidth = 48;
  static const double _thumbHeight = 72;

  Future<void> _open(BuildContext context, WidgetRef ref, Story story) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    try {
      // Asked again, since the story may have ended since the message came.
      final fresh = await ref.read(storyRepositoryProvider).fetch(story.id);
      router.push(
        AppRoutes.stories,
        extra: StoryViewerArgs(
          groups: [
            StoryGroup(stories: [fresh]),
          ],
        ),
      );
    } on PostFailure {
      messenger.showSnackBar(SnackBar(content: Text(l10n.storyGone)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final story = message.story;
    final text = message.text ?? '';
    final cover = story?.media.imageUrl;
    final resolve = ref.watch(mediaImageResolverProvider);
    final label = mine ? l10n.chatStoryReplyMine : l10n.chatStoryReplyTheirs;

    final preview = Material(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.lgAll,
        side: BorderSide(color: theme.azurea.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: story == null ? null : () => _open(context, ref, story),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.sm,
            children: [
              if (cover != null && cover.isNotEmpty)
                ClipRRect(
                  borderRadius: AppRadius.smAll,
                  child: Image(
                    image: resolve(cover),
                    width: _thumbWidth,
                    height: _thumbHeight,
                    fit: BoxFit.cover,
                  ),
                ),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpacing.xs,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.primary,
                      ),
                    ),
                    if (story == null)
                      Text(
                        l10n.storyGone,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: mine
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.xs,
      children: [
        Semantics(
          button: story != null,
          label: story == null ? null : l10n.chatStoryOpen,
          child: preview,
        ),
        if (text == storyHeart)
          Text(text, style: theme.textTheme.displaySmall)
        else
          _TextBubble(text: text, mine: mine),
      ],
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

/// A photo or video in the thread; opens over the whole screen.
class _MediaMessage extends ConsumerWidget {
  const _MediaMessage({required this.message});

  final ChatMessage message;

  /// The widest and the tallest a picture is shown in a bubble.
  static const double _maxAspect = 4 / 3;
  static const double _minAspect = 3 / 4;
  static const double _playSize = 48;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final asset = message.media;
    final isVideo = message.type == ChatMessageType.video;
    final label = isVideo
        ? l10n.messagesPreviewVideo
        : l10n.messagesPreviewPhoto;
    final cover = isVideo ? asset?.posterUrl : asset?.url;
    if (asset == null || cover == null) {
      return Text(
        l10n.chatMediaOpenError,
        style: theme.textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      );
    }
    final image = ref.watch(mediaImageResolverProvider)(cover);
    final aspect = asset.height == 0
        ? 1.0
        : (asset.width / asset.height).clamp(_minAspect, _maxAspect);

    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: scheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.lgAll,
          side: BorderSide(color: theme.azurea.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showMediaViewer(
            context,
            isVideo ? ViewedVideo(Uri.parse(asset.url)) : ViewedPhoto(image),
          ),
          child: AspectRatio(
            aspectRatio: aspect,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Ink.image(image: image, fit: BoxFit.cover),
                if (isVideo)
                  Center(
                    child: Icon(
                      Icons.play_circle_fill,
                      size: _playSize,
                      color: scheme.surface,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A photo or video that can be opened a single time. It never shows the
/// picture itself: the recipient taps to open it, the sender sees whether
/// it has been opened.
class _ViewOnce extends StatelessWidget {
  const _ViewOnce({
    required this.message,
    required this.mine,
    required this.onOpen,
  });

  final ChatMessage message;
  final bool mine;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final canOpen = !mine && !message.opened;
    final title = message.type == ChatMessageType.video
        ? l10n.chatViewOnceVideo
        : l10n.chatViewOncePhoto;
    final status = message.opened
        ? l10n.chatViewOnceOpened
        : mine
        ? l10n.chatViewOnceSent
        : l10n.chatViewOnceOpen;
    final color = canOpen ? scheme.primary : scheme.onSurfaceVariant;

    return Semantics(
      button: canOpen,
      child: Material(
        color: scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.lgAll,
          side: BorderSide(color: theme.azurea.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: canOpen ? onOpen : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: AppSpacing.sm,
              children: [
                Icon(
                  message.opened
                      ? Icons.visibility_off_outlined
                      : Icons.timelapse,
                  color: color,
                ),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(title, style: theme.textTheme.titleSmall),
                      Text(
                        status,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: color,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
