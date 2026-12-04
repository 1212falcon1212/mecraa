import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/formatting/chat_time.dart';
import '../../../core/formatting/count_format.dart';
import '../../../core/media/media_image.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/azurea_tokens.dart';
import '../../../core/widgets/app_bottom_nav.dart';
import '../../../core/widgets/card_avatar.dart';
import '../../../core/widgets/sheet_header.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/session_controller.dart';
import '../../feed/presentation/widgets/main_nav.dart';
import '../../profile/presentation/widgets/profile_sections.dart';
import '../domain/conversation.dart';
import 'messaging_controllers.dart';
import 'messaging_messages.dart';

/// The message list: every conversation with something in it, latest
/// first.
class InboxScreen extends ConsumerStatefulWidget {
  const InboxScreen({super.key});

  @override
  ConsumerState<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends ConsumerState<InboxScreen> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(Conversation conversation) {
    if (_query.isEmpty) return true;
    final peer = conversation.peer;
    return peer.username.toLowerCase().contains(_query) ||
        (peer.displayName?.toLowerCase().contains(_query) ?? false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final user = ref.watch(sessionControllerProvider).value;
    final state = ref.watch(inboxProvider);
    final inbox = state.value;
    final requestCount = ref.watch(requestsProvider).value?.length ?? 0;

    Future<void> refresh() => ref.read(inboxProvider.notifier).reload();

    final Widget body;
    if (inbox == null) {
      body = state.hasError && !state.isLoading
          ? SheetMessage(
              icon: Icons.cloud_off_outlined,
              title: l10n.messagesLoadError,
              action: TextButton(
                onPressed: () => ref.invalidate(inboxProvider),
                child: Text(l10n.locationRetry),
              ),
            )
          : const Center(child: CircularProgressIndicator());
    } else {
      final shown = inbox.where(_matches).toList();
      body = RefreshIndicator(
        onRefresh: refresh,
        child: shown.isEmpty
            // Scrollable, so that an empty list can still be pulled.
            ? LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: SizedBox(
                    height: constraints.maxHeight,
                    child: inbox.isEmpty
                        ? SheetMessage(
                            icon: Icons.forum_outlined,
                            title: l10n.messagesEmptyTitle,
                            body: l10n.messagesEmptyBody,
                          )
                        : SheetMessage(
                            icon: Icons.forum_outlined,
                            title: l10n.messagesNoMatchTitle,
                            body: l10n.messagesNoMatchBody,
                          ),
                  ),
                ),
              )
            : ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: AppBottomNav.rise),
                itemCount: shown.length,
                separatorBuilder: (context, index) =>
                    Divider(height: 1, color: theme.azurea.hairline),
                itemBuilder: (context, index) {
                  final conversation = shown[index];
                  return ConversationTile(
                    key: ValueKey(conversation.id),
                    conversation: conversation,
                    mine: conversation.lastMessage?.senderId == user?.id,
                    onTap: () => context.push(
                      AppRoutes.chat(conversation.id),
                      extra: conversation,
                    ),
                  );
                },
              ),
      );
    }

    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        titleSpacing: AppSpacing.pageMargin,
        title: ProfileAppBarTitle(
          username: l10n.messagesTitle,
          district: user?.district,
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.pageMargin,
              AppSpacing.sm,
              AppSpacing.pageMargin,
              AppSpacing.md,
            ),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: l10n.messagesSearchHint,
                prefixIcon: const Icon(Icons.search),
              ),
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
            ),
          ),
          if (requestCount > 0)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.pageMargin,
              ),
              leading: const Icon(Icons.mark_email_unread_outlined),
              title: Text(l10n.messagesRequests),
              trailing: Text(
                l10n.messagesRequestsCount(requestCount),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              onTap: () => context.push(AppRoutes.messageRequests),
            ),
          if (requestCount > 0)
            Divider(height: 1, color: theme.azurea.hairline),
          Expanded(child: body),
        ],
      ),
      bottomNavigationBar: const MainNav(current: AppNavDestination.messages),
    );
  }
}

/// A row of the message list or of the request box.
class ConversationTile extends ConsumerWidget {
  const ConversationTile({
    super.key,
    required this.conversation,
    required this.mine,
    required this.onTap,
  });

  final Conversation conversation;

  /// Whether the signed-in user wrote the last message.
  final bool mine;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final peer = conversation.peer;
    final last = conversation.lastMessage;
    final unread = conversation.unreadCount;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.pageMargin,
          vertical: AppSpacing.md,
        ),
        child: Row(
          spacing: AppSpacing.md,
          children: [
            CardAvatar(
              name: peer.username,
              image: switch (peer.avatarUrl) {
                final url? => ref.watch(mediaImageResolverProvider)(url),
                null => null,
              },
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.xs,
                children: [
                  Row(
                    spacing: AppSpacing.sm,
                    children: [
                      Expanded(
                        child: Text(
                          peer.username,
                          style: text.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (last != null)
                        Text(
                          formatInboxTime(l10n, last.createdAt),
                          style: theme.azurea.mono,
                        ),
                    ],
                  ),
                  Row(
                    spacing: AppSpacing.sm,
                    children: [
                      Expanded(
                        child: Text(
                          last == null
                              ? ''
                              : messagePreview(l10n, last, mine: mine),
                          style: text.bodyMedium?.copyWith(
                            color: unread > 0
                                ? scheme.onSurface
                                : scheme.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (unread > 0)
                        Semantics(
                          label: l10n.messagesUnread(unread),
                          child: ExcludeSemantics(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: AppSpacing.xs / 2,
                              ),
                              decoration: ShapeDecoration(
                                color: scheme.primary,
                                shape: const StadiumBorder(),
                              ),
                              child: Text(
                                formatCount(unread),
                                style: text.labelSmall?.copyWith(
                                  color: scheme.onPrimary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
