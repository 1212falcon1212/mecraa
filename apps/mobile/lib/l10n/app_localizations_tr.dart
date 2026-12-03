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

  @override
  String get healthOpenThemePreview => 'Tema önizlemesi';

  @override
  String get themePreviewTitle => 'Tema önizlemesi';

  @override
  String get themePreviewColors => 'Renkler';

  @override
  String get themePreviewAccents => 'Dekoratif vurgular';

  @override
  String get themePreviewTypography => 'Yazı stilleri';

  @override
  String get themePreviewSpacing => 'Boşluklar';

  @override
  String get themePreviewRadius => 'Köşe yarıçapları';

  @override
  String get themePreviewControls => 'Temel denetimler';

  @override
  String get themePreviewSampleText => 'Kadıköy\'de bugün neler oluyor?';

  @override
  String get themePreviewSampleCounter => '1.248 beğeni · 18 dk';

  @override
  String get themePreviewPrimaryAction => 'Paylaş';

  @override
  String get themePreviewSecondaryAction => 'Kaydet';

  @override
  String get themePreviewTextAction => 'Vazgeç';

  @override
  String get themePreviewInputHint => 'Bir şeyler yaz…';

  @override
  String get themePreviewCardBody =>
      'Kartlar gölgeyle değil, ton katmanı ve ince çizgiyle ayrılır.';
}
