import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/media/media_image.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/azurea_tokens.dart';
import '../../../core/widgets/card_avatar.dart';
import '../../../core/widgets/sheet_header.dart';
import '../../../l10n/app_localizations.dart';
import '../../network/presentation/network_controllers.dart';
import '../../posts/domain/post.dart';
import '../../posts/domain/post_failure.dart';
import '../../posts/presentation/post_messages.dart';
import '../data/engagement_repository.dart';
import 'post_store.dart';

/// Lets the user pick connections to send [post] to.
Future<void> showShareSheet(BuildContext context, Post post) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => FractionallySizedBox(
      heightFactor: listSheetHeightFactor,
      child: ShareSheet(post: post),
    ),
  );
}

class ShareSheet extends ConsumerStatefulWidget {
  const ShareSheet({super.key, required this.post});

  final Post post;

  @override
  ConsumerState<ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends ConsumerState<ShareSheet> {
  final Set<String> _selected = {};
  bool _sending = false;
  bool _sent = false;
  String? _error;

  Future<void> _send() async {
    if (_selected.isEmpty || _sending) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final post = await ref
          .read(engagementRepositoryProvider)
          .share(widget.post.id, _selected.toList());
      if (!mounted) return;
      ref.read(postStoreProvider.notifier).put(post);
      setState(() {
        _sending = false;
        _sent = true;
      });
    } on PostFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = postFailureMessage(l10n, failure);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final connections = ref.watch(connectionsProvider);
    final image = ref.watch(mediaImageResolverProvider);
    final people = connections.value;

    final Widget body;
    if (_sent) {
      body = SheetMessage(icon: Icons.check_circle, title: l10n.shareSent);
    } else if (people == null) {
      body = connections.hasError
          ? SheetMessage(
              icon: Icons.cloud_off_outlined,
              title: l10n.shareLoadError,
              action: TextButton(
                onPressed: () => ref.invalidate(connectionsProvider),
                child: Text(l10n.locationRetry),
              ),
            )
          : const Center(child: CircularProgressIndicator());
    } else if (people.isEmpty) {
      body = SheetMessage(
        icon: Icons.group_outlined,
        title: l10n.shareEmptyTitle,
        body: l10n.shareEmptyBody,
      );
    } else {
      body = ListView(
        children: [
          for (final person in people)
            CheckboxListTile(
              value: _selected.contains(person.id),
              enabled: !_sending,
              onChanged: (checked) => setState(() {
                checked ?? false
                    ? _selected.add(person.id)
                    : _selected.remove(person.id);
              }),
              secondary: CardAvatar(
                name: person.username,
                size: CardAvatarSize.nav,
                image: switch (person.avatarUrl) {
                  final url? => image(url),
                  null => null,
                },
                semanticLabel: l10n.avatarOf(person.username),
              ),
              title: Text(person.username),
              subtitle: switch (person.displayName) {
                final name? => Text(name),
                null => null,
              },
            ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(title: l10n.shareTitle, subtitle: l10n.shareSubtitle),
        Divider(height: 1, color: theme.azurea.hairline),
        Expanded(child: body),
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
        if (!_sent && (people?.isNotEmpty ?? false))
          Padding(
            padding: const EdgeInsets.all(AppSpacing.pageMargin),
            child: FilledButton(
              onPressed: _selected.isEmpty || _sending ? null : _send,
              child: Text(l10n.shareSend),
            ),
          ),
      ],
    );
  }
}
