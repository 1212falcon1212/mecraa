import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';

int _daysBetween(DateTime time, DateTime now) {
  final day = DateTime(time.year, time.month, time.day);
  final today = DateTime(now.year, now.month, now.day);
  return today.difference(day).inDays;
}

/// When a conversation last had a message, as shown in the message list:
/// the time today, "Dün", the weekday within a week, then the date.
String formatInboxTime(AppLocalizations l10n, DateTime time, {DateTime? now}) {
  final local = time.toLocal();
  final days = _daysBetween(local, now ?? DateTime.now());
  if (days <= 0) return DateFormat.Hm(l10n.localeName).format(local);
  if (days == 1) return l10n.chatYesterday;
  if (days < 7) return DateFormat.E(l10n.localeName).format(local);
  return DateFormat.MMMd(l10n.localeName).format(local);
}

/// The time of day a message was sent.
String formatMessageTime(AppLocalizations l10n, DateTime time) {
  return DateFormat.Hm(l10n.localeName).format(time.toLocal());
}

/// The heading above the messages of one day.
String formatChatDay(AppLocalizations l10n, DateTime time, {DateTime? now}) {
  final local = time.toLocal();
  final days = _daysBetween(local, now ?? DateTime.now());
  if (days <= 0) return l10n.chatToday;
  if (days == 1) return l10n.chatYesterday;
  return DateFormat.yMMMMd(l10n.localeName).format(local);
}

/// True when the two moments fall on the same calendar day.
bool isSameChatDay(DateTime a, DateTime b) {
  final first = a.toLocal();
  final second = b.toLocal();
  return first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;
}
