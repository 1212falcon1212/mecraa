import '../../../l10n/app_localizations.dart';
import '../domain/conversation.dart';

String messagingFailureMessage(
  AppLocalizations l10n,
  MessagingFailure failure,
) {
  return switch (failure.code) {
    MessagingFailureCode.notAllowed => l10n.chatErrorNotAllowed,
    MessagingFailureCode.requestPending => l10n.chatErrorRequestPending,
    MessagingFailureCode.alreadyOpened => l10n.chatErrorAlreadyOpened,
    MessagingFailureCode.notFound => l10n.chatErrorNotFound,
    MessagingFailureCode.network => l10n.chatErrorNetwork,
    MessagingFailureCode.unknown => l10n.chatErrorUnknown,
  };
}

/// One line that stands for [message] in the message list.
String messagePreview(
  AppLocalizations l10n,
  ChatMessage message, {
  required bool mine,
}) {
  final text = switch (message.type) {
    ChatMessageType.post => l10n.messagesPreviewPost,
    ChatMessageType.photo => l10n.messagesPreviewPhoto,
    ChatMessageType.video => l10n.messagesPreviewVideo,
    ChatMessageType.story => l10n.messagesPreviewStory(message.text ?? ''),
    ChatMessageType.text => message.text ?? '',
  };
  return mine ? l10n.messagesPreviewMine(text) : text;
}
