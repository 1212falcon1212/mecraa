// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get appTitle => 'Mecraa';

  @override
  String get healthTitle => 'Sistem durumu';

  @override
  String get healthChecking => 'Sunucu kontrol ediliyor…';

  @override
  String get healthOk => 'Sunucu çalışıyor';

  @override
  String get healthDatabaseUp => 'Veritabanı bağlantısı: çalışıyor';

  @override
  String get healthDatabaseDown => 'Veritabanı bağlantısı: kapalı';

  @override
  String get healthUnavailable => 'Sunucu hizmet veremiyor';

  @override
  String get healthUnreachable => 'Sunucuya ulaşılamadı';

  @override
  String healthApiAddress(String url) {
    return 'API adresi: $url';
  }

  @override
  String get healthRetry => 'Yeniden dene';
}
