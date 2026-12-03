import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('tr')];

  /// No description provided for @appTitle.
  ///
  /// In tr, this message translates to:
  /// **'Mecraa'**
  String get appTitle;

  /// No description provided for @healthTitle.
  ///
  /// In tr, this message translates to:
  /// **'Sistem durumu'**
  String get healthTitle;

  /// No description provided for @healthChecking.
  ///
  /// In tr, this message translates to:
  /// **'Sunucu kontrol ediliyor…'**
  String get healthChecking;

  /// No description provided for @healthOk.
  ///
  /// In tr, this message translates to:
  /// **'Sunucu çalışıyor'**
  String get healthOk;

  /// No description provided for @healthDatabaseUp.
  ///
  /// In tr, this message translates to:
  /// **'Veritabanı bağlantısı: çalışıyor'**
  String get healthDatabaseUp;

  /// No description provided for @healthDatabaseDown.
  ///
  /// In tr, this message translates to:
  /// **'Veritabanı bağlantısı: kapalı'**
  String get healthDatabaseDown;

  /// No description provided for @healthUnavailable.
  ///
  /// In tr, this message translates to:
  /// **'Sunucu hizmet veremiyor'**
  String get healthUnavailable;

  /// No description provided for @healthUnreachable.
  ///
  /// In tr, this message translates to:
  /// **'Sunucuya ulaşılamadı'**
  String get healthUnreachable;

  /// No description provided for @healthApiAddress.
  ///
  /// In tr, this message translates to:
  /// **'API adresi: {url}'**
  String healthApiAddress(String url);

  /// No description provided for @healthRetry.
  ///
  /// In tr, this message translates to:
  /// **'Yeniden dene'**
  String get healthRetry;

  /// No description provided for @healthOpenThemePreview.
  ///
  /// In tr, this message translates to:
  /// **'Tema önizlemesi'**
  String get healthOpenThemePreview;

  /// No description provided for @themePreviewTitle.
  ///
  /// In tr, this message translates to:
  /// **'Tema önizlemesi'**
  String get themePreviewTitle;

  /// No description provided for @themePreviewColors.
  ///
  /// In tr, this message translates to:
  /// **'Renkler'**
  String get themePreviewColors;

  /// No description provided for @themePreviewAccents.
  ///
  /// In tr, this message translates to:
  /// **'Dekoratif vurgular'**
  String get themePreviewAccents;

  /// No description provided for @themePreviewTypography.
  ///
  /// In tr, this message translates to:
  /// **'Yazı stilleri'**
  String get themePreviewTypography;

  /// No description provided for @themePreviewSpacing.
  ///
  /// In tr, this message translates to:
  /// **'Boşluklar'**
  String get themePreviewSpacing;

  /// No description provided for @themePreviewRadius.
  ///
  /// In tr, this message translates to:
  /// **'Köşe yarıçapları'**
  String get themePreviewRadius;

  /// No description provided for @themePreviewControls.
  ///
  /// In tr, this message translates to:
  /// **'Temel denetimler'**
  String get themePreviewControls;

  /// No description provided for @themePreviewSampleText.
  ///
  /// In tr, this message translates to:
  /// **'Kadıköy\'de bugün neler oluyor?'**
  String get themePreviewSampleText;

  /// No description provided for @themePreviewSampleCounter.
  ///
  /// In tr, this message translates to:
  /// **'1.248 beğeni · 18 dk'**
  String get themePreviewSampleCounter;

  /// No description provided for @themePreviewPrimaryAction.
  ///
  /// In tr, this message translates to:
  /// **'Paylaş'**
  String get themePreviewPrimaryAction;

  /// No description provided for @themePreviewSecondaryAction.
  ///
  /// In tr, this message translates to:
  /// **'Kaydet'**
  String get themePreviewSecondaryAction;

  /// No description provided for @themePreviewTextAction.
  ///
  /// In tr, this message translates to:
  /// **'Vazgeç'**
  String get themePreviewTextAction;

  /// No description provided for @themePreviewInputHint.
  ///
  /// In tr, this message translates to:
  /// **'Bir şeyler yaz…'**
  String get themePreviewInputHint;

  /// No description provided for @themePreviewCardBody.
  ///
  /// In tr, this message translates to:
  /// **'Kartlar gölgeyle değil, ton katmanı ve ince çizgiyle ayrılır.'**
  String get themePreviewCardBody;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'tr':
      return AppLocalizationsTr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
