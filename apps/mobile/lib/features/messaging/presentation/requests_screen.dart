import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/azurea_tokens.dart';
import '../../../core/widgets/sheet_header.dart';
import '../../../l10n/app_localizations.dart';
import 'inbox_screen.dart';
import 'messaging_controllers.dart';

/// The request box: messages from people the user is not connected to.
/// Opening one shows the thread, where it is accepted, deleted or blocked.
class RequestsScreen extends ConsumerWidget {
  const RequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final state = ref.watch(requestsProvider);
    final requests = state.value;

    final Widget body;
    if (requests == null) {
      body = state.hasError && !state.isLoading
          ? SheetMessage(
              icon: Icons.cloud_off_outlined,
              title: l10n.messagesLoadError,
              action: TextButton(
                onPressed: () => ref.invalidate(requestsProvider),
                child: Text(l10n.locationRetry),
              ),
            )
          : const Center(child: CircularProgressIndicator());
    } else if (requests.isEmpty) {
      body = SheetMessage(
        icon: Icons.mark_email_unread_outlined,
        title: l10n.requestsEmptyTitle,
        body: l10n.requestsEmptyBody,
      );
    } else {
      body = RefreshIndicator(
        onRefresh: () => ref.read(requestsProvider.notifier).reload(),
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: requests.length + 1,
          separatorBuilder: (context, index) =>
              Divider(height: 1, color: theme.azurea.hairline),
          itemBuilder: (context, index) {
            if (index == 0) {
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.pageMargin,
                  vertical: AppSpacing.md,
                ),
                child: Text(
                  l10n.requestsHint,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              );
            }
            final conversation = requests[index - 1];
            return ConversationTile(
              key: ValueKey(conversation.id),
              conversation: conversation,
              mine: false,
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
      appBar: AppBar(title: Text(l10n.messagesRequests)),
      body: body,
    );
  }
}
