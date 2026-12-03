import 'package:intl/intl.dart';

/// Formats engagement counters with locale grouping, e.g. 1482 -> "1.482".
String formatCount(int value, {String locale = 'tr'}) {
  return NumberFormat.decimalPattern(locale).format(value);
}

/// Formats a media duration as m:ss, e.g. 24 seconds -> "0:24".
String formatMediaDuration(Duration duration) {
  final minutes = duration.inMinutes;
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}
