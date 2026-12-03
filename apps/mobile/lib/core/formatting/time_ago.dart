import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';

/// Compact age of something posted at [time], as shown on post cards:
/// "ŞİMDİ", "5 DK", "2 SA", "3 G", then the date.
String formatTimeAgo(AppLocalizations l10n, DateTime time, {DateTime? now}) {
  final elapsed = (now ?? DateTime.now()).difference(time);
  if (elapsed.inMinutes < 1) return l10n.timeAgoNow;
  if (elapsed.inHours < 1) return l10n.timeAgoMinutes(elapsed.inMinutes);
  if (elapsed.inDays < 1) return l10n.timeAgoHours(elapsed.inHours);
  if (elapsed.inDays < 7) return l10n.timeAgoDays(elapsed.inDays);
  return DateFormat.yMMMd(l10n.localeName).format(time.toLocal());
}
